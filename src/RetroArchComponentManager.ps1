# Gerenciamento opcional do RetroArch e dos cores usados pelos sistemas do Hydra.
# Este arquivo nao baixa ROMs ou BIOS e pode ser usado em modo offline para diagnostico.
$script:RetroArchCoreMap=@{
    '3do'='opera_libretro.dll';'arcade'='fbneo_libretro.dll';'atari2600'='stella_libretro.dll';
    'dreamcast'='flycast_libretro.dll';'gameboy'='mgba_libretro.dll';'gameboycolor'='mgba_libretro.dll';
    'gamegear'='genesis_plus_gx_libretro.dll';'gba'='mgba_libretro.dll';'genesis'='genesis_plus_gx_libretro.dll';
    'megacd'='genesis_plus_gx_libretro.dll';'n64'='mupen64plus_next_libretro.dll';'neogeo'='geolith_libretro.dll';
    'nes'='mesen_libretro.dll';'pce'='mednafen_pce_libretro.dll';'ps2'='pcsx2_libretro.dll';
    'psx'='swanstation_libretro.dll';'saturn'='mednafen_saturn_libretro.dll';'sms'='gearsystem_libretro.dll';
    'snes'='snes9x_libretro.dll';'gamecube'='dolphin_libretro.dll'
}
$script:RetroArchSystemAliases=@{
    'megadrive'='genesis';'mega-drive'='genesis';'sega genesis'='genesis';'sfc'='snes';
    'super-nintendo'='snes';'super nintendo'='snes';'nintendo'='nes';'gb'='gameboy';'gbc'='gameboycolor';
    'gba'='gba';'ps1'='psx';'playstation'='psx';'playstation 1'='psx';'tg16'='pce';'pc-engine'='pce'
}
# Libretro P-256 signing key d28989b6af403a92 from RetroArch core_signing_keys.h.
$script:LibretroCoreSigningPublicKey=[byte[]](
    0x04,0xf5,0x34,0x74,0x8b,0x00,0x9c,0x94,0x2e,0xc7,0x6a,0x9a,0xda,0x57,0x86,0x6b,
    0x03,0xc4,0x76,0x8a,0xaa,0xbe,0xb6,0xc2,0x9d,0xe0,0x39,0xbd,0x12,0xc4,0x40,0x5c,
    0x15,0x64,0x45,0x4a,0x94,0xb2,0xfb,0xe9,0x4f,0xe8,0xae,0x48,0x60,0x6a,0x62,0x99,
    0x61,0x36,0x05,0x08,0xd0,0xb8,0x7b,0x37,0xe8,0xc7,0xd3,0x34,0x3c,0x6e,0xa1,0x5e,0x2b
)
$script:RetroArchStableSetupUrl='https://buildbot.libretro.com/stable/1.22.2/windows/x86_64/RetroArch-Win64-setup.exe'
$script:RetroArchCoreBaseUrl='https://buildbot.libretro.com/nightly/windows/x86_64/latest/'
function Get-RetroArchManagedRoot {
    if($Root){return (Join-Path $Root 'Sistemas\RetroArch')}
    return (Join-Path (Split-Path $PSScriptRoot) 'Sistemas\RetroArch')
}
function Resolve-RetroArchSystemId([string]$name){
    $key=(([string]$name).Trim().ToLowerInvariant() -replace '_','-' -replace '\s+',' ')
    if($script:RetroArchCoreMap.ContainsKey($key)){return $key}
    if($script:RetroArchSystemAliases.ContainsKey($key)){return $script:RetroArchSystemAliases[$key]}
    return $null
}
function Get-HydraRetroArchSystems([string]$HydraRoot){
    $romRoot=Join-Path $HydraRoot 'roms';$seen=@{}
    if(-not [IO.Directory]::Exists($romRoot)){return @()}
    foreach($dir in Get-ChildItem -LiteralPath $romRoot -Directory -ErrorAction SilentlyContinue){
        $id=Resolve-RetroArchSystemId $dir.Name
        if($id -and -not $seen.ContainsKey($id)){$seen[$id]=$true}
    }
    return @($seen.Keys|Sort-Object)
}
function Get-RetroArchComponentState([string]$HydraRoot,[string]$RetroArchRoot){
    if(-not $RetroArchRoot){$RetroArchRoot=Get-RetroArchManagedRoot}
    $systems=@(Get-HydraRetroArchSystems $HydraRoot);$cores=Join-Path $RetroArchRoot 'cores'
    $missing=@();$present=@()
    foreach($system in $systems){$core=$script:RetroArchCoreMap[$system];if(Test-Path (Join-Path $cores $core)){$present+=$system}else{$missing+=$system}}
    [pscustomobject]@{HydraRoot=$HydraRoot;RetroArchRoot=$RetroArchRoot;HydraPresent=[IO.File]::Exists((Join-Path $HydraRoot 'hydra.exe'));RetroArchPresent=[IO.File]::Exists((Join-Path $RetroArchRoot 'retroarch.exe'));Systems=$systems;PresentCores=@($present);MissingCores=@($missing)}
}
function Enable-RetroArchManagedFallback([string]$RetroArchRoot){
    $cfg=Join-Path $DataDir 'retroarch-fallback.json';$state=@{Enabled=$true;Exe=(Join-Path $RetroArchRoot 'retroarch.exe');Cores=@{}}
    foreach($system in $script:RetroArchCoreMap.Keys){$state.Cores[$system]=(Join-Path $RetroArchRoot ('cores\'+$script:RetroArchCoreMap[$system]))}
    [void](WriteJson $cfg $state 4);return $state
}
function Disable-RetroArchManagedFallback {
    $cfg=Join-Path $DataDir 'retroarch-fallback.json';$state=ReadJson $cfg $false
    if(-not $state){$state=@{Enabled=$false;Exe='';Cores=@{}}}else{$state.Enabled=$false}
    [void](WriteJson $cfg $state 4);return $state
}
function Invoke-RetroArchDownload([string]$Url,[string]$Destination){
    [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
    $parent=Split-Path $Destination;if($parent){[IO.Directory]::CreateDirectory($parent)|Out-Null}
    $tmp=$Destination+'.download';if(Test-Path $tmp){Remove-Item $tmp -Force}
    try{$client=New-Object Net.WebClient;$client.Headers['User-Agent']='TarginoRetroStation component manager';$client.DownloadFile($Url,$tmp);Move-Item $tmp $Destination -Force}finally{if($client){$client.Dispose()};if(Test-Path $tmp){Remove-Item $tmp -Force -ErrorAction SilentlyContinue}}
    return $Destination
}
function Get-RetroArchCoreUrl([string]$system){$id=Resolve-RetroArchSystemId $system;if(-not $id){return $null};return ($script:RetroArchCoreBaseUrl+$script:RetroArchCoreMap[$id]+'.zip')}
function Test-LibretroCoreSignature([string]$CorePath,[string]$CoreName,[string]$SignaturePath){
    $sha=$null;$key=$null;$verifier=$null
    try{
        $sig=[IO.File]::ReadAllBytes($SignaturePath)
        if($sig.Length -lt 122 -or $sig.Length -gt 376 -or [Text.Encoding]::ASCII.GetString($sig,0,8) -ne 'RACSIG01'){return $false}
        $nameLength=[int]$sig[56];$signatureOffset=57+$nameLength
        if($nameLength -eq 0 -or $sig.Length -ne ($signatureOffset+64) -or [Text.Encoding]::ASCII.GetString($sig,57,$nameLength) -cne $CoreName){return $false}
        $hasBuildTime=$false;for($i=16;$i -lt 24;$i++){if($sig[$i] -ne 0){$hasBuildTime=$true;break}}
        if(-not $hasBuildTime){return $false}
        $sha=[Security.Cryptography.SHA256]::Create()
        $coreBytes=[IO.File]::ReadAllBytes($CorePath);$coreHash=$sha.ComputeHash($coreBytes)
        $keyHash=$sha.ComputeHash($script:LibretroCoreSigningPublicKey);$diff=0
        for($i=0;$i -lt 32;$i++){if($coreHash[$i] -ne $sig[24+$i]){$diff=1}}
        for($i=0;$i -lt 8;$i++){if($keyHash[$i] -ne $sig[8+$i]){$diff=1}}
        if($diff -ne 0){return $false}
        $signedHeader=New-Object byte[] $signatureOffset;[Array]::Copy($sig,0,$signedHeader,0,$signatureOffset);$digest=$sha.ComputeHash($signedHeader)
        $rawSignature=New-Object byte[] 64;[Array]::Copy($sig,$signatureOffset,$rawSignature,0,64)
        $publicBlob=New-Object byte[] 72;[Array]::Copy([BitConverter]::GetBytes([uint32]0x31534345),0,$publicBlob,0,4);[Array]::Copy([BitConverter]::GetBytes([uint32]32),0,$publicBlob,4,4);[Array]::Copy($script:LibretroCoreSigningPublicKey,1,$publicBlob,8,64)
        $key=[Security.Cryptography.CngKey]::Import($publicBlob,[Security.Cryptography.CngKeyBlobFormat]::EccPublicBlob)
        $verifier=New-Object Security.Cryptography.ECDsaCng($key)
        return [bool]$verifier.VerifyHash($digest,$rawSignature)
    }catch{return $false}finally{if($verifier){$verifier.Dispose()};if($key){$key.Dispose()};if($sha){$sha.Dispose()}}
}
function Install-RetroArchCore([string]$RetroArchRoot,[string]$system,[switch]$Download){
    $id=Resolve-RetroArchSystemId $system;if(-not $id){throw "Sistema sem core configurado: $system"}
    $coreName=$script:RetroArchCoreMap[$id];$cores=Join-Path $RetroArchRoot 'cores';$target=Join-Path $cores $coreName
    if(Test-Path $target){return [pscustomobject]@{System=$id;Core=$coreName;Status='present';Path=$target}}
    if(-not $Download){return [pscustomobject]@{System=$id;Core=$coreName;Status='missing';Path=$target;Url=(Get-RetroArchCoreUrl $id)}}
    $downloads=Join-Path $RetroArchRoot 'downloads';$zip=Join-Path $downloads ($coreName+'.zip');$signature=Join-Path $downloads ($coreName+'.sig');Invoke-RetroArchDownload (Get-RetroArchCoreUrl $id) $zip|Out-Null;Invoke-RetroArchDownload (($script:RetroArchCoreBaseUrl+$coreName+'.sig')) $signature|Out-Null
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $temp=Join-Path ([IO.Path]::GetTempPath()) ('trs-core-'+[guid]::NewGuid().ToString('N'));[IO.Directory]::CreateDirectory($temp)|Out-Null
    try{Expand-Archive -LiteralPath $zip -DestinationPath $temp -Force;$dll=Get-ChildItem $temp -Recurse -Filter $coreName -File|Select-Object -First 1;if(-not $dll){throw "O pacote nao contem $coreName"};if(-not (Test-LibretroCoreSignature $dll.FullName $coreName $signature)){throw "A assinatura oficial do core $coreName e invalida."};[IO.Directory]::CreateDirectory($cores)|Out-Null;Copy-Item $dll.FullName $target -Force}
    finally{Remove-Item $temp -Recurse -Force -ErrorAction SilentlyContinue}
    return [pscustomobject]@{System=$id;Core=$coreName;Status='installed';Path=$target}
}
function Start-HydraFirstRun([string]$HydraRoot){
    $exe=Join-Path $HydraRoot 'hydra.exe';if(-not [IO.File]::Exists($exe)){return [pscustomobject]@{Status='missing-hydra';Path=$exe}}
    $marker=Join-Path $DataDir 'hydra-bootstrap.json';$roms=Join-Path $HydraRoot 'roms';$cores=Join-Path $HydraRoot 'cores'
    if([IO.Directory]::Exists($roms) -and [IO.Directory]::Exists($cores)){return [pscustomobject]@{Status='ready';Path=$exe}}
    $proc=Start-Process -FilePath $exe -WorkingDirectory $HydraRoot -PassThru
    [void](WriteJson $marker @{Launched=(Get-Date).ToString('s');Pid=$proc.Id;HydraRoot=$HydraRoot} 3)
    return [pscustomobject]@{Status='launched-first-run';Path=$exe;Pid=$proc.Id}
}
