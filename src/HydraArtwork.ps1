param([string]$Root='D:\Games\hydra', [switch]$PrepareOnly)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
. (Join-Path $PSScriptRoot 'Hashing.ps1')
. (Join-Path $PSScriptRoot 'HydraArtworkMatching.ps1')
$metadataModule=Join-Path $PSScriptRoot 'HydraMetadata.ps1'
if([IO.File]::Exists($metadataModule)){. $metadataModule}
[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
$media=Join-Path $Root 'TarginoRetroStation\Midia'
$data=Join-Path $Root 'TarginoRetroStation\Dados'
foreach($dir in @($media,(Join-Path $media 'Sistemas'),(Join-Path $media 'Capas'),(Join-Path $media 'Originais'),(Join-Path $media 'Indices'))){[void][IO.Directory]::CreateDirectory($dir)}
$requests=Get-Content -LiteralPath (Join-Path $data 'hydra-midia-pedidos.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$indexPath=Join-Path $data 'hydra-midia-indice.json'
$state=@{}; $status=@{}
$script:downloads=0; $script:assetTransportVersion=5
$script:stateWriteClock=[Diagnostics.Stopwatch]::StartNew()
$script:progressWriteClock=[Diagnostics.Stopwatch]::StartNew()
function Asset-RetryDue($entry){
    return (Test-HydraArtworkRetryDue $entry)
}
$lock=New-Object Threading.Mutex($false,('Local\HydraMedia-'+$requests.RootKey))
if(-not $lock.WaitOne(0)){ $lock.Dispose(); exit }
if(Test-Path -LiteralPath $indexPath){
    $stream=[IO.File]::Open($indexPath,[IO.FileMode]::Open,[IO.FileAccess]::Read,([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete))
    try{$reader=New-Object IO.StreamReader($stream,[Text.Encoding]::UTF8,$true);try{$old=$reader.ReadToEnd() | ConvertFrom-Json}finally{$reader.Dispose()}}finally{$stream.Dispose()}
    foreach($p in $old.PSObject.Properties){$state[$p.Name]=$p.Value}
}
# Aliases extras do usuario: se o arquivo mudou desde a ultima execucao, os jogos sem capa
# (fallback) sao consultados de novo uma vez. Capas ja baixadas nao sao tocadas.
$aliasFile=Join-Path $data 'hydra-capas-aliases.json'
[void](Import-HydraArtworkUserAliases $aliasFile)
$aliasHash=if([IO.File]::Exists($aliasFile)){Get-TarginoFileSHA256 $aliasFile}else{''}
$previousAliases=$state['meta:aliases']
if(([string]$previousAliases.Hash) -cne $aliasHash){
    foreach($stateKey in @($state.Keys)){
        $stateEntry=$state[$stateKey]
        if($stateEntry -and $stateEntry.Status -eq 'fallback'){[void]$state.Remove($stateKey)}
    }
    $state['meta:aliases']=@{Status='meta';Hash=$aliasHash;Checked=[datetime]::UtcNow.ToString('o')}
}
function Save-State([switch]$Force) {
    if(-not $Force -and $script:stateWriteClock.ElapsedMilliseconds -lt 500){return}
    $tmp=$indexPath+'.tmp'
    [IO.File]::WriteAllText($tmp,(ConvertTo-Json $state -Depth 6),(New-Object Text.UTF8Encoding($false)))
    if([IO.File]::Exists($indexPath)){
        for($attempt=0;$attempt -lt 4;$attempt++){
            try{[IO.File]::Replace($tmp,$indexPath,($indexPath+'.bak'));break}
            catch{if($attempt -eq 3){throw};Start-Sleep -Milliseconds 40}
        }
    }else{[IO.File]::Move($tmp,$indexPath)}
    $script:stateWriteClock.Restart()
}
function Save-Progress([string]$phase,[int]$done,[int]$total){
    if($phase -ne 'Concluido' -and $phase -ne 'Artes locais prontas' -and $script:progressWriteClock.ElapsedMilliseconds -lt 250){return}
    $obj=@{Phase=$phase;Done=$done;Total=$total;Downloads=$script:downloads;Time=(Get-Date).ToString('s')}
    $obj.Saved=0;$obj.Failed=0;$obj.NotFound=0
    foreach($key in @(@($requests.Systems)+@($requests.Games)|Where-Object {$_}|ForEach-Object {$_.Key}|Select-Object -Unique)){
        switch($state[$key].Status){'downloaded'{$obj.Saved++}'error'{$obj.Failed++}'fallback'{$obj.NotFound++}}
    }
    [IO.File]::WriteAllText((Join-Path $data 'hydra-midia-progresso.json'),(ConvertTo-Json $obj),(New-Object Text.UTF8Encoding($false)))
    $script:progressWriteClock.Restart()
}
function Get-Asset([string]$url,[string]$path){
    if([IO.File]::Exists($path)){return}
    Receive-HydraMedia $url $path
    $script:downloads++
}
function Normalize-Title([string]$name){
    Normalize-HydraArtworkTitle $name
}
function Write-Card($item,[string]$imagePath,[bool]$official){
    $neutral=(-not $official -and $item.Kind -eq 'game')
    if($neutral -and -not $imagePath){
        $shippedLogo=Join-Path $PSScriptRoot ('Marca\Sistemas\'+$item.SystemId+'.png')
        if([IO.File]::Exists($shippedLogo)){$imagePath=$shippedLogo}
        $platform=$state[('system:'+$item.SystemId)]
        if($platform -and $platform.Source){
            $iconHash=Get-TarginoStringSHA256 ($platform.Source)
            $icon=Join-Path $media ('Originais\'+$iconHash+'.png')
            if(-not $imagePath -and [IO.File]::Exists($icon)){$imagePath=$icon}
        }
    }
    $dest=Join-Path $Root $item.Path
    $bitmap=New-Object Drawing.Bitmap(480,680)
    $g=[Drawing.Graphics]::FromImage($bitmap)
    $brush=$null;$font=$null;$small=$null;$format=$null;$pen=$null;$image=$null;$textBrush=$null;$muted=$null;$accent=$null
    try {
        $color=[Drawing.ColorTranslator]::FromHtml($item.Color)
        $rect=New-Object Drawing.Rectangle(0,0,480,680)
        $brush=New-Object Drawing.Drawing2D.LinearGradientBrush($rect,[Drawing.Color]::FromArgb(27,37,60),[Drawing.Color]::FromArgb(8,13,24),90)
        $g.FillRectangle($brush,$rect);$g.SmoothingMode='AntiAlias';$g.InterpolationMode='HighQualityBicubic'
        $accent=New-Object Drawing.SolidBrush($color);$g.FillRectangle($accent,0,0,480,8)
        $textBrush=New-Object Drawing.SolidBrush([Drawing.Color]::White)
        $muted=New-Object Drawing.SolidBrush([Drawing.Color]::FromArgb(163,181,205))
        $font=New-Object Drawing.Font('Segoe UI',26,[Drawing.FontStyle]::Bold)
        $small=New-Object Drawing.Font('Segoe UI',12,[Drawing.FontStyle]::Bold)
        $format=New-Object Drawing.StringFormat;$format.Alignment='Center';$format.LineAlignment='Center';$format.Trimming='EllipsisWord'
        # Titles and system labels belong to the UI, not baked into artwork.
        if($imagePath -and (Test-Path -LiteralPath $imagePath)){
            $stream=New-Object IO.MemoryStream(,[IO.File]::ReadAllBytes($imagePath));try{$loaded=[Drawing.Image]::FromStream($stream);$image=New-Object Drawing.Bitmap($loaded);$loaded.Dispose()}finally{$stream.Dispose()}
            $target=if($neutral){New-Object Drawing.RectangleF(30,110,420,320)}elseif($item.Kind -eq 'system'){New-Object Drawing.RectangleF(10,40,460,600)}else{New-Object Drawing.RectangleF(12,16,456,648)}
            $scale=[Math]::Min($target.Width/$image.Width,$target.Height/$image.Height)
            $w=[single]($image.Width*$scale);$h=[single]($image.Height*$scale)
            $g.DrawImage($image,([single]($target.X+($target.Width-$w)/2)),([single]($target.Y+($target.Height-$h)/2)),$w,$h)
        } else {
            $pen=New-Object Drawing.Pen($color,4)
            $g.DrawEllipse($pen,145,160,190,190)
            $initial=$item.SystemId.ToUpperInvariant()
            $g.DrawString($initial,$font,$textBrush,(New-Object Drawing.RectangleF(130,180,220,150)),$format)
        }
        if($neutral){
            $label=if($item.SystemName){$item.SystemName}else{$item.SystemId.ToUpperInvariant()}
            $g.DrawString($label,$font,$textBrush,(New-Object Drawing.RectangleF(25,410,430,110)),$format)
            $g.DrawString('ARTE DO SISTEMA',$small,$muted,(New-Object Drawing.RectangleF(30,580,420,40)),$format)
        }elseif(-not $official){$g.DrawString('ARTE INDISPONIVEL',$small,$muted,(New-Object Drawing.RectangleF(30,580,420,40)),$format)}
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dest))
        $tmp=$dest+'.tmp';$bitmap.Save($tmp,[Drawing.Imaging.ImageFormat]::Png)
        [IO.File]::Copy($tmp,$dest,$true);[IO.File]::Delete($tmp)
    } finally {
        foreach($resource in @($image,$pen,$format,$small,$font,$brush,$textBrush,$muted,$accent,$g,$bitmap)){if($resource){$resource.Dispose()}}
    }
}
$catalogues=@{}
function Find-Boxart($item){
    $sys=$item.SystemId
    if(-not $item.Repository){return $null}
    if(-not $catalogues.ContainsKey($sys)){
        $indexFile=Join-Path $media ('Indices\'+$sys+'.html')
        $url='https://thumbnails.libretro.com/'+[Uri]::EscapeDataString($item.Repository)+'/Named_Boxarts/'
        if($state.ContainsKey('index:'+$sys) -and (Asset-RetryDue $state['index:'+$sys])){[void]$state.Remove('index:'+$sys)}
        if($state.ContainsKey('index:'+$sys) -and -not (Test-Path -LiteralPath $indexFile)) { throw 'Indice de capas indisponivel; aguarde 30 minutos ou use Tentar novamente artes pendentes.' }
        try {Get-Asset $url $indexFile} catch {
            # Servidor de miniaturas do Libretro fora do ar: usa o repositorio oficial no GitHub.
            $ghRepo=($item.Repository -replace ' ','_')
            $ghIndex=Join-Path $media ('Indices\'+$sys+'.github.json')
            try{
                Get-Asset ('https://api.github.com/repos/libretro-thumbnails/'+$ghRepo+'/contents/Named_Boxarts') $ghIndex
                $entries=Get-Content -LiteralPath $ghIndex -Raw -Encoding UTF8 | ConvertFrom-Json
                $exact=@{};$normalized=@{}
                foreach($entry in $entries){
                    if($entry.name -notlike '*.png' -or -not $entry.download_url){continue}
                    $exact[$entry.name]=$entry.download_url
                    $key=Normalize-Title $entry.name
                    if(-not $normalized.ContainsKey($key)){$normalized[$key]=New-Object Collections.Generic.List[string]}
                    $normalized[$key].Add($entry.name)
                }
                if(-not $exact.Count){throw 'Indice do GitHub vazio.'}
                $catalogues[$sys]=@{Exact=$exact;Normalized=$normalized}
                return (Find-HydraArtworkCandidate $catalogues[$sys] $item.Name $sys)
            }catch{
                $state['index:'+$sys]=@{Status='error';Error=$_.Exception.Message;TransportVersion=$script:assetTransportVersion;Checked=[datetime]::UtcNow.ToString('o')};Save-State;throw
            }
        }
        if(([datetime]::UtcNow-[IO.File]::GetLastWriteTimeUtc($indexFile)).TotalDays -ge 1){
            $refresh=$indexFile+'.refresh-'+[guid]::NewGuid().ToString('N')
            try{
                Get-Asset $url $refresh
                [void](ConvertTo-HydraArtworkCatalogue ([IO.File]::ReadAllText($refresh)) $url)
                [IO.File]::Replace($refresh,$indexFile,($indexFile+'.bak'))
            }finally{if([IO.File]::Exists($refresh)){[IO.File]::Delete($refresh)}}
        }
        $catalogues[$sys]=ConvertTo-HydraArtworkCatalogue ([IO.File]::ReadAllText($indexFile)) $url
    }
    return (Find-HydraArtworkCandidate $catalogues[$sys] $item.Name $sys)
}
try {
    $items=@($requests.Systems)+@($requests.Games)
    $recover=@{}
    $done=0
    foreach($item in $items){
        $dest=Join-Path $Root $item.Path
        if(-not(Test-Path -LiteralPath $dest)){
          try{
            $original='';$entry=$state[$item.Key]
            if($entry -and $entry.Source){
                $hash=Get-TarginoStringSHA256 ($entry.Source)
                $candidate=Join-Path $media ('Originais\'+$hash+'.png')
                if(Test-Path -LiteralPath $candidate){$original=$candidate}
            }
            Write-Card $item $original ([bool]$original)
            if(-not $original -and $entry -and $entry.Status -eq 'downloaded' -and $entry.Source){$recover[$item.Key]=$entry.Source}
          }catch{ }
        }
        $done++;if(($done % 25)-eq 0){Save-Progress 'Preparando artes locais' $done $items.Count}
    }
    if($PrepareOnly){Save-Progress 'Artes locais prontas' $items.Count $items.Count;return}
    # Prefetch paralelo: resolve as fontes e baixa os originais 6 por vez.
    $script:resolvedSources=@{}
    $jobs=@()
    foreach($item in $items){
        if($state.ContainsKey($item.Key) -and (Test-Path -LiteralPath (Join-Path $Root $item.Path))){continue}
        if($item.Kind -ne 'game'){continue}
        try{
            $supplemental=Get-HydraSupplementalArtwork $item.SystemId $item.Name
            $src=$null; try{$src=Find-Boxart $item}catch{if(-not $supplemental){throw}}
            if(-not $src -and $supplemental){$src=$supplemental}
            if($src){
                $script:resolvedSources[$item.Key]=$src
                $orig=Join-Path $media ('Originais\'+(Get-TarginoStringSHA256 $src)+'.png')
                if(-not [IO.File]::Exists($orig)){$jobs+=@{Url=$src;Path=$orig}}
            }
        }catch{ }
    }
    if($jobs.Count){
        Save-Progress 'Baixando capas e logos' 0 $items.Count
        $pool=[RunspaceFactory]::CreateRunspacePool(1,6);$pool.Open()
        $handles=@()
        foreach($job in $jobs){
            $ps=[PowerShell]::Create();$ps.RunspacePool=$pool
            [void]$ps.AddScript({param($u,$d,$m) . $m; if(-not [IO.File]::Exists($d)){Receive-HydraMedia $u $d}}).AddArgument($job.Url).AddArgument($job.Path).AddArgument((Join-Path $PSScriptRoot 'MediaTransport.ps1'))
            $handles+=@{PS=$ps;Handle=$ps.BeginInvoke()}
        }
        foreach($h in $handles){try{[void]$h.PS.EndInvoke($h.Handle)}catch{ };$h.PS.Dispose()}
        $pool.Close();$pool.Dispose()
        $script:downloads+=$jobs.Count
    }
    $done=0
    foreach($item in $items){
        $key=$item.Key;$dest=Join-Path $Root $item.Path
        if($state.ContainsKey($key) -and (Test-HydraArtworkRetryDue $state[$key] $item.Name)){[void]$state.Remove($key)}
        if($state.ContainsKey($key) -and (Test-Path -LiteralPath $dest)){
            if($recover.ContainsKey($key)){
                try{
                    $hash=Get-TarginoStringSHA256 ($recover[$key])
                    $recovered=Join-Path $media ('Originais\'+$hash+'.png')
                    Get-Asset $recover[$key] $recovered
                    Write-Card $item $recovered $true
                }catch{
                    $state[$key].Status='error'
                    $state[$key] | Add-Member NoteProperty Error $_.Exception.Message -Force
                    $state[$key] | Add-Member NoteProperty TransportVersion $script:assetTransportVersion -Force
                    $state[$key] | Add-Member NoteProperty Checked ([datetime]::UtcNow.ToString('o')) -Force
                }
                Save-State
            }
            $expectedStyle=Get-HydraArtworkStyleVersion $state[$key] $item.Kind
            if($state[$key].StyleVersion -ne $expectedStyle){
                $cached=''
                if($item.Kind -eq 'system'){
                    $shippedLogo=Join-Path $PSScriptRoot ('Marca\Sistemas\'+$item.SystemId+'.png')
                    if([IO.File]::Exists($shippedLogo)){$cached=$shippedLogo}
                }
                if(-not $cached -and $state[$key].Source){
                    $hash=Get-TarginoStringSHA256 ($state[$key].Source)
                    $candidate=Join-Path $media ('Originais\'+$hash+'.png')
                    if(Test-Path -LiteralPath $candidate){$cached=$candidate}
                }
                try{Write-Card $item $cached ([bool]$cached)}catch{Write-Card $item '' $false}
                $state[$key] | Add-Member NoteProperty StyleVersion $expectedStyle -Force
                Save-State
            }
            $done++;continue
        }
        $status='fallback';$source='';$errorText=''
        try {
            if($item.Kind -eq 'system'){
                $shippedLogo=Join-Path $PSScriptRoot ('Marca\Sistemas\'+$item.SystemId+'.png')
                if([IO.File]::Exists($shippedLogo)){$source='local:Marca/Sistemas/'+$item.SystemId+'.png'}
                else{$source='https://raw.githubusercontent.com/libretro/retroarch-assets/master/xmb/monochrome/png/'+[Uri]::EscapeDataString($item.Repository)+'.png'}
            }else{
                if($script:resolvedSources.ContainsKey($key)){$source=$script:resolvedSources[$key]}
                else{
                    $supplemental=Get-HydraSupplementalArtwork $item.SystemId $item.Name
                    try{$source=Find-Boxart $item}catch{if(-not $supplemental){throw}}
                    if(-not $source -and $supplemental){$source=$supplemental}
                }
            }
            if($source -like 'local:*'){
                Write-Card $item $shippedLogo $true
                $status='downloaded'
            }elseif($source){
                $name=Get-TarginoStringSHA256 ($source)
                $original=Join-Path $media ('Originais\'+$name+'.png')
                Get-Asset $source $original
                Write-Card $item $original $true
                $status='downloaded'
            }
        }catch{$status='error';$errorText=$_.Exception.Message}
        if($status -ne 'downloaded'){Write-Card $item '' $false}
        $sourceKind=if($source -like 'local:*'){'system-logo'}elseif($status -ne 'downloaded' -and $item.Kind -eq 'game'){'platform-neutral'}elseif($source -like 'https://archive3do.com/*'){'platform-screenshot'}else{'boxart'}
        $state[$key]=@{Status=$status;Path=$item.Path;Source=$source;SourceKind=$sourceKind;Error=$errorText;Checked=[datetime]::UtcNow.ToString('o');StyleVersion=$(if($item.Kind -eq 'system'){5}elseif($status -eq 'downloaded'){2}else{3});TransportVersion=$script:assetTransportVersion;MatchingVersion=5;MatchName=(Normalize-Title $item.Name);Reason=$(if($status -eq 'fallback'){'not-in-platform-index'}elseif($sourceKind -eq 'platform-screenshot'){'supplemental-gameplay-image'}else{''})}
        $done++;Save-State;Save-Progress 'Baixando capas e logos' $done $items.Count
    }
    Save-State -Force
    Save-Progress 'Concluido' $items.Count $items.Count
}finally{
    $lock.ReleaseMutex();$lock.Dispose()
}
