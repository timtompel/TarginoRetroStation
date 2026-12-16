$ErrorActionPreference='Stop'
$project=Split-Path $PSScriptRoot
$iss=Get-Content -LiteralPath (Join-Path $project 'installer\inno\TarginoRetroStation.iss') -Raw
foreach($required in @(
    'AppId={{D6409CF7-65DA-4F5B-93BD-C8087FAF5D89}',
    'PrivilegesRequired=lowest',
    'BrazilianPortuguese.isl',
    "FileExists(ExpandConstant('{app}\hydra.exe'))",
    'onlyifdoesntexist uninsneveruninstall',
    'Excludes: "Dados\*,Midia\*"',
    'Midia\\splash_tr.mp4',
    'desktopicon',
    'WizardForm.SelectDirLabel.Caption',
    'LicenseFile=TermoDeUso.txt',
    'preparehydra',
    'hydra-bootstrap.json'
)){
    if(-not $iss.Contains($required)){throw ('Inno Setup sem item obrigatorio: '+$required)}
}
if($iss.Contains('DirEditLabel')){throw 'DirEditLabel nao existe no Inno Setup 6; use SelectDirLabel'}
if($iss -match '(?i)PrivilegesRequired\s*=\s*admin'){throw 'Instalador nao deve pedir administrador'}
$build=Get-Content -LiteralPath (Join-Path $project 'installer\inno\Build-InnoSetup.ps1') -Raw
if(-not $build.Contains('ISCC.exe')){throw 'Build-InnoSetup nao chama o ISCC'}
if(-not $build.Contains("installer\Build.ps1")){throw 'Versao deve vir do Build.ps1'}
'INNO_SETUP_SCRIPT_GUARDS_OK'
