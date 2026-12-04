# Atualizacao exclusiva do frontend. Sem tokens ou escrita na biblioteca/base.
. (Join-Path $PSScriptRoot 'Hashing.ps1')
function Get-FrontendVersionParts([string]$Version){
    if($Version -notmatch '^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(-preview\.[1-9][0-9]*)?$'){throw 'Versao invalida.'}
    [pscustomobject]@{number=[version]($Version.Split('-')[0]);preview=$Version.Contains('-')}
}
function Test-FrontendNewer([string]$Installed,[string]$Available){
    $local=Get-FrontendVersionParts $Installed;$remote=Get-FrontendVersionParts $Available
    return (-not $remote.preview -and ($remote.number -gt $local.number -or ($remote.number -eq $local.number -and $local.preview)))
}
function Assert-FrontendAssetUrl([string]$Url,[string]$Version,[string]$Name){
    $expected='https://github.com/timtompel/TarginoRetroStation/releases/download/v'+$Version+'/'+$Name
    if($Url -cne $expected){throw 'Origem do pacote nao autorizada.'}
}
function Read-FrontendSignedManifest([string]$EnvelopePath,[string]$PublicKeyPath){
    if((Get-Item -LiteralPath $EnvelopePath).Length -gt 65536){throw 'Manifesto excede limite.'}
    $envelope=[IO.File]::ReadAllText($EnvelopePath)|ConvertFrom-Json
    if($envelope.algorithm -cne 'RSA-SHA256'){throw 'Assinatura nao suportada.'}
    $bytes=[Convert]::FromBase64String($envelope.payload)
    $rsa=New-Object Security.Cryptography.RSACryptoServiceProvider
    $rsa.PersistKeyInCsp=$false
    try{
        $rsa.FromXmlString([IO.File]::ReadAllText($PublicKeyPath))
        if($rsa.KeySize -lt 3072 -or -not $rsa.VerifyData($bytes,'SHA256',[Convert]::FromBase64String($envelope.signature))){throw 'Assinatura do manifesto invalida.'}
    }finally{$rsa.Dispose()}
    $m=[Text.Encoding]::UTF8.GetString($bytes)|ConvertFrom-Json
    $version=Get-FrontendVersionParts $m.version
    if($m.schemaVersion -ne 1 -or $m.product -cne 'TarginoRetroStation.Hydra' -or $m.channel -cne 'stable' -or $version.preview){throw 'Manifesto nao e uma versao estavel deste produto.'}
    if($m.fileName -cne ('TarginoRetroStation-'+$m.version+'-Setup.exe') -or $m.sha256 -notmatch '^[0-9A-Fa-f]{64}$' -or $m.size -lt 1024 -or $m.size -gt 512MB){throw 'Dados de pacote invalidos.'}
    if($m.notes -isnot [string] -or $m.notes.Length -gt 8000){throw 'Notas invalidas.'}
    Assert-FrontendAssetUrl $m.url $m.version $m.fileName
    return $m
}
function Assert-FrontendPackage([string]$Path,$Manifest){
    $file=Get-Item -LiteralPath $Path
    if($file.Length -ne $Manifest.size -or (Get-TarginoFileSHA256 $Path) -ine $Manifest.sha256){throw 'Pacote incompleto ou adulterado. Instalacao bloqueada.'}
}
function Test-FrontendAllowedUri([Uri]$Uri){
    return ($Uri.Scheme -eq 'https' -and $Uri.IsDefaultPort -and $Uri.Host -in @('api.github.com','github.com','release-assets.githubusercontent.com','objects.githubusercontent.com'))
}
function Receive-FrontendFile([string]$Url,[string]$Destination,[long]$Limit,[scriptblock]$Progress,[string]$CancelPath){
    if($CancelPath -and [IO.File]::Exists($CancelPath)){throw [OperationCanceledException]::new('Atualizacao cancelada pelo usuario.')}
    [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
    $response=$null;$input=$null;$output=$null
    try{
        # Redirecionamentos sao seguidos manualmente: cada destino e validado ANTES de a conexao ser feita.
        $current=[Uri]$Url
        for($hop=0;;$hop++){
            if($hop -gt 5){throw 'Redirecionamentos demais.'}
            if(-not (Test-FrontendAllowedUri $current)){throw 'Redirecionamento nao autorizado.'}
            $request=[Net.HttpWebRequest]::Create($current);$request.UserAgent='TarginoRetroStation-Updater';$request.Timeout=20000;$request.ReadWriteTimeout=30000
            $request.AllowAutoRedirect=$false
            $request.CachePolicy=New-Object Net.Cache.RequestCachePolicy([Net.Cache.RequestCacheLevel]::NoCacheNoStore)
            $response=$request.GetResponse()
            if([int]$response.StatusCode -in @(301,302,303,307,308)){
                $location=$response.Headers['Location'];$response.Dispose();$response=$null
                if(-not $location){throw 'Redirecionamento sem destino.'}
                $current=New-Object Uri($current,$location)
                continue
            }
            break
        }
        if($CancelPath -and [IO.File]::Exists($CancelPath)){throw [OperationCanceledException]::new('Atualizacao cancelada pelo usuario.')}
        if($response.ContentLength -gt $Limit){throw 'Download excede limite.'}
        $input=$response.GetResponseStream();$output=[IO.File]::Open($Destination,[IO.FileMode]::CreateNew)
        $buffer=New-Object byte[] 65536;$received=0L;$last=[DateTime]::MinValue;$started=[DateTime]::UtcNow
        while(($count=$input.Read($buffer,0,$buffer.Length)) -gt 0){
            if($CancelPath -and [IO.File]::Exists($CancelPath)){throw [OperationCanceledException]::new('Atualizacao cancelada pelo usuario.')}
            $received+=$count;if($received -gt $Limit -or ([DateTime]::UtcNow-$started).TotalMinutes -gt 15){throw 'Limite do download excedido.'}
            $output.Write($buffer,0,$count)
            if($Progress -and ([DateTime]::UtcNow-$last).TotalMilliseconds -gt 250){& $Progress $received $response.ContentLength;$last=[DateTime]::UtcNow}
        }
        if($Progress){& $Progress $received $response.ContentLength}
        if($CancelPath -and [IO.File]::Exists($CancelPath)){throw [OperationCanceledException]::new('Atualizacao cancelada pelo usuario.')}
    }finally{if($output){$output.Dispose()};if($input){$input.Dispose()};if($response){$response.Dispose()}}
}
function Get-FrontendStableRelease($Release){
    if($Release.draft -or $Release.prerelease){throw 'Release nao estavel.'}
    $version=[string]$Release.tag_name
    if(-not $version.StartsWith('v')){throw 'Tag invalida.'};$version=$version.Substring(1)
    if((Get-FrontendVersionParts $version).preview){throw 'Previa recusada.'}
    $assets=@($Release.assets|Where-Object {$_.name -ceq 'update.json'})
    if($assets.Count -ne 1){throw 'Release sem manifesto de atualizacao assinado.'}
    Assert-FrontendAssetUrl $assets[0].browser_download_url $version 'update.json'
    [pscustomobject]@{version=$version;manifestUrl=$assets[0].browser_download_url}
}

function Read-FrontendSignedHotfix([string]$EnvelopePath,[string]$PublicKeyPath,[string]$Installed){
    if((Get-Item -LiteralPath $EnvelopePath).Length -gt 65536){throw 'Manifesto de hotfix excede limite.'}
    $envelope=[IO.File]::ReadAllText($EnvelopePath)|ConvertFrom-Json
    if($envelope.algorithm -cne 'RSA-SHA256'){throw 'Assinatura nao suportada.'}
    $bytes=[Convert]::FromBase64String($envelope.payload)
    $rsa=New-Object Security.Cryptography.RSACryptoServiceProvider
    $rsa.PersistKeyInCsp=$false
    try{
        $rsa.FromXmlString([IO.File]::ReadAllText($PublicKeyPath))
        if($rsa.KeySize -lt 3072 -or -not $rsa.VerifyData($bytes,'SHA256',[Convert]::FromBase64String($envelope.signature))){throw 'Assinatura do hotfix invalida.'}
    }finally{$rsa.Dispose()}
    $m=[Text.Encoding]::UTF8.GetString($bytes)|ConvertFrom-Json
    $null=Get-FrontendVersionParts $m.baseVersion
    if($m.schemaVersion -ne 1 -or $m.product -cne 'TarginoRetroStation.Hydra' -or $m.channel -cne 'hotfix'){throw 'Manifesto de hotfix invalido.'}
    if($m.baseVersion -cne $Installed){throw 'Hotfix nao corresponde a versao instalada.'}
    if([int]$m.revision -lt 1){throw 'Revisao de hotfix invalida.'}
    $expectedName='hotfix-'+$m.baseVersion+'.zip'
    $expectedUrl='https://github.com/timtompel/TarginoRetroStation/releases/download/hotfix-v'+$m.baseVersion+'/'+$expectedName
    if($m.fileName -cne $expectedName -or $m.url -cne $expectedUrl){throw 'Origem de hotfix nao autorizada.'}
    if($m.sha256 -notmatch '^[0-9A-Fa-f]{64}$' -or $m.size -lt 128 -or $m.size -gt 20MB){throw 'Dados de pacote de hotfix invalidos.'}
    return $m
}
function Invoke-FrontendHotfixCheck([string]$Root,[string]$AppDir,[string]$Installed,[string]$Job,[string]$PublicKeyPath){
    $null=Get-FrontendVersionParts $Installed
    $hotfixUrl='https://github.com/timtompel/TarginoRetroStation/releases/download/hotfix-v'+$Installed+'/hotfix.json'
    $envPath=Join-Path $Job 'hotfix.json'
    if(Test-Path -LiteralPath $envPath){Remove-Item -LiteralPath $envPath -Force}
    Receive-FrontendFile $hotfixUrl $envPath 65536 $null ''
    $m=Read-FrontendSignedHotfix $envPath $PublicKeyPath $Installed
    $dataDir=Join-Path $AppDir 'Dados'
    $statePath=Join-Path $dataDir 'hotfix-state.json'
    $currentRev=0
    if(Test-Path -LiteralPath $statePath){
        $st=[IO.File]::ReadAllText($statePath)|ConvertFrom-Json
        if($st.baseVersion -ceq $Installed){$currentRev=[int]$st.revision}
    }
    if([int]$m.revision -le $currentRev){return $false}
    $zipPath=Join-Path $Job $m.fileName
    if(Test-Path -LiteralPath $zipPath){Remove-Item -LiteralPath $zipPath -Force}
    Receive-FrontendFile $m.url $zipPath 20MB $null ''
    Assert-FrontendPackage $zipPath $m
    $stage=Join-Path $Job 'hotfix-stage'
    if(Test-Path -LiteralPath $stage){Remove-Item -LiteralPath $stage -Recurse -Force}
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [IO.Compression.ZipFile]::ExtractToDirectory($zipPath,$stage)
    $allowedExt=@('.ps1','.html','.json','.txt','.ico','.png')
    $files=Get-ChildItem -LiteralPath $stage -Recurse -File
    if($files.Count -eq 0){throw 'Pacote de hotfix vazio.'}
    foreach($f in $files){
        if($f.Extension.ToLowerInvariant() -notin $allowedExt){throw ('Tipo nao permitido em hotfix: '+$f.Name)}
    }
    $bkpRoot=Join-Path $dataDir ('hotfix-backup-r'+$m.revision)
    foreach($f in $files){
        $rel=$f.FullName.Substring($stage.Length).TrimStart('\')
        if($rel -match '\.\.'){throw 'Caminho invalido no hotfix.'}
        $dest=Join-Path $AppDir $rel
        $destDir=[IO.Path]::GetDirectoryName($dest)
        if(-not [IO.Directory]::Exists($destDir)){[void][IO.Directory]::CreateDirectory($destDir)}
        if([IO.File]::Exists($dest)){
            $bkp=Join-Path $bkpRoot $rel
            $bkpDir=[IO.Path]::GetDirectoryName($bkp)
            if(-not [IO.Directory]::Exists($bkpDir)){[void][IO.Directory]::CreateDirectory($bkpDir)}
            [IO.File]::Copy($dest,$bkp,$true)
        }
        [IO.File]::Copy($f.FullName,$dest,$true)
    }
    if(-not [IO.Directory]::Exists($dataDir)){[void][IO.Directory]::CreateDirectory($dataDir)}
    $stateObj=@{baseVersion=$Installed;revision=[int]$m.revision;appliedAt=[datetime]::UtcNow.ToString('o')}
    [IO.File]::WriteAllText($statePath,($stateObj|ConvertTo-Json -Compress),$utf8NoBom)
    return $true
}