param(
    [Parameter(Mandatory=$true)][string]$Version,
    [Parameter(Mandatory=$true)][int]$Revision,
    [Parameter(Mandatory=$true)][string[]]$Files,
    [string]$Notes = "Correcao rapida de scripts",
    [string]$OutputDirectory
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Security, System.IO.Compression.FileSystem
. (Join-Path $PSScriptRoot '..\src\FrontendUpdate.ps1')

$privatePath = Join-Path (Split-Path (Split-Path $PSScriptRoot)) 'work\retrostation-publisher-private\signing-key.dpapi'
$publicPath  = Join-Path $PSScriptRoot '..\src\UpdatePublicKey.xml'
$srcDir      = Join-Path $PSScriptRoot '..\src'

if (-not (Test-Path -LiteralPath $privatePath)) { throw "Chave privada nao encontrada: $privatePath" }
if (-not $OutputDirectory) {
    $OutputDirectory = Join-Path $PSScriptRoot ("..\dist\hotfix-$Version-r$Revision")
}
if (Test-Path -LiteralPath $OutputDirectory) { Remove-Item -LiteralPath $OutputDirectory -Recurse -Force }
New-Item -ItemType Directory -Path $OutputDirectory -Force | Out-Null

$stageDir = Join-Path $OutputDirectory 'stage'
New-Item -ItemType Directory -Path $stageDir -Force | Out-Null

foreach ($rel in $Files) {
    $srcFile = Join-Path $srcDir $rel
    if (-not (Test-Path -LiteralPath $srcFile)) { throw "Arquivo nao encontrado em src\: $rel" }
    $dest = Join-Path $stageDir $rel
    $destParent = Split-Path $dest -Parent
    if (-not (Test-Path -LiteralPath $destParent)) { New-Item -ItemType Directory -Path $destParent -Force | Out-Null }
    Copy-Item -LiteralPath $srcFile -Destination $dest -Force
}

$zipName = "hotfix-$Version.zip"
$zipPath = Join-Path $OutputDirectory $zipName
[IO.Compression.ZipFile]::CreateFromDirectory($stageDir, $zipPath, [IO.Compression.CompressionLevel]::Optimal, $false)
Remove-Item -LiteralPath $stageDir -Recurse -Force

$zipInfo = Get-Item -LiteralPath $zipPath
$manifest = @{
    schemaVersion = 1
    product       = 'TarginoRetroStation.Hydra'
    channel       = 'hotfix'
    baseVersion   = $Version
    revision      = $Revision
    fileName      = $zipName
    url           = "https://github.com/timtompel/TarginoRetroStation/releases/download/hotfix-v$Version/$zipName"
    size          = [long]$zipInfo.Length
    sha256        = (Get-TarginoFileSHA256 $zipPath)
    notes         = $Notes
}

$rsa = New-Object Security.Cryptography.RSACryptoServiceProvider 3072
$rsa.PersistKeyInCsp = $false
$secret = $null
try {
    $secret = [Security.Cryptography.ProtectedData]::Unprotect([IO.File]::ReadAllBytes($privatePath), $null, [Security.Cryptography.DataProtectionScope]::CurrentUser)
    $rsa.FromXmlString([Text.Encoding]::UTF8.GetString($secret))
    $bytes = [Text.Encoding]::UTF8.GetBytes(($manifest | ConvertTo-Json -Depth 5 -Compress))
    $envelope = @{
        algorithm = 'RSA-SHA256'
        payload   = [Convert]::ToBase64String($bytes)
        signature = [Convert]::ToBase64String($rsa.SignData($bytes, 'SHA256'))
    }
    $outJson = Join-Path $OutputDirectory 'hotfix.json'
    [IO.File]::WriteAllText($outJson, ($envelope | ConvertTo-Json), [Text.UTF8Encoding]::new($false))
    $null = Read-FrontendSignedHotfix $outJson $publicPath $Version
    Write-Host "`nHotfix v$Version (rev $Revision) pronto e assinado!" -ForegroundColor Green
    Write-Host "Suba '$zipName' e 'hotfix.json' na Release tag 'hotfix-v$Version' (marque como Pre-release no GitHub)." -ForegroundColor Cyan
    explorer.exe $OutputDirectory
} finally {
    if ($secret) { [Array]::Clear($secret, 0, $secret.Length) }
    $rsa.Dispose()
}