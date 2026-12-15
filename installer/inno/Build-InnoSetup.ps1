# Fase A: gera o instalador profissional (Inno Setup) sem substituir
# o instalador atual. Prepara a mesma pasta de arquivos do Build.ps1
# e chama o compilador do Inno Setup 6 (ISCC.exe).
param([string]$OutputDirectory)
$ErrorActionPreference='Stop'
$project=Split-Path (Split-Path $PSScriptRoot)
# Versao vem do Build.ps1, fonte atual, para nao divergir.
$buildText=Get-Content -LiteralPath (Join-Path $project 'installer\Build.ps1') -Raw
if($buildText -notmatch "\`$version\s*=\s*'([0-9]+\.[0-9]+\.[0-9]+)'"){throw 'Versao nao encontrada em installer\Build.ps1'}
$version=$Matches[1]
$out=if($OutputDirectory){[IO.Path]::GetFullPath($OutputDirectory)}else{Join-Path $project 'dist'}
$stage=Join-Path $project ('build\inno-'+[guid]::NewGuid().ToString('N'))
$addon=Join-Path $stage 'TarginoRetroStation'
[void][IO.Directory]::CreateDirectory($addon);[void][IO.Directory]::CreateDirectory($out)
$csc=Join-Path $env:SystemRoot 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
Copy-Item -Path (Join-Path $project 'src\*') -Destination $addon -Recurse -Force
[void][IO.Directory]::CreateDirectory((Join-Path $addon 'Dados'))
[void][IO.Directory]::CreateDirectory((Join-Path $addon 'Marca'))
foreach($name in @('avatar.png','banner.png','fundo.jpg')){Copy-Item -LiteralPath (Join-Path $project ('assets\'+$name)) -Destination (Join-Path $addon 'Marca')}
[void][IO.Directory]::CreateDirectory((Join-Path $addon 'Marca\Sistemas'))
Copy-Item -LiteralPath (Join-Path $project 'assets\sistemas\*.png') -Destination (Join-Path $addon 'Marca\Sistemas')
Copy-Item -LiteralPath (Join-Path $project 'assets\Launcher.ico') -Destination $addon
Copy-Item -LiteralPath (Join-Path $project 'assets\layout.template.json') -Destination (Join-Path $addon 'Dados')
Copy-Item -LiteralPath (Join-Path $project 'installer\retroarch-fallback.json') -Destination (Join-Path $addon 'Dados')
Copy-Item -LiteralPath (Join-Path $project 'docs\Manual.html') -Destination $addon
Copy-Item -LiteralPath (Join-Path $project 'README.md') -Destination (Join-Path $addon 'LEIA-ME.txt')
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'TermoDeUso.txt') -Destination (Join-Path $addon 'TERMO-DE-USO.txt')
& $csc /nologo /target:library /platform:x64 /optimize+ /r:System.Web.Extensions.dll ('/out:'+(Join-Path $addon 'HydraDirectBridge.dll')) (Join-Path $addon 'HydraDirectBridge.cs')
if($LASTEXITCODE -ne 0){throw 'Falha ao compilar adaptador'}
foreach($file in Get-ChildItem -LiteralPath $addon -Filter '*.ps1'){
    [IO.File]::WriteAllText($file.FullName,[IO.File]::ReadAllText($file.FullName),(New-Object Text.UTF8Encoding($true)))
    $tokens=$null;$errors=$null;[void][Management.Automation.Language.Parser]::ParseFile($file.FullName,[ref]$tokens,[ref]$errors)
    if($errors.Count){throw ($errors|Out-String)}
}
Copy-Item -LiteralPath (Join-Path $project 'installer\Abrir-TarginoRetroStation.cmd') -Destination $stage
foreach($f in Get-ChildItem -LiteralPath $stage -Recurse -File){
    $rel=$f.FullName.Substring($stage.Length+1).Replace('\','/')
    if($rel -match '(?i)(^|/)(hydra\.exe|cores|roms|bios|Saves|Logs|Cache|Backups|fontes-dados\.json|usuario\.json|preferencias\.json|layout\.json)(/|$)'){throw ('Arquivo privado/fora do escopo: '+$rel)}
}
$iscc=$null
foreach($candidate in @(
    (Join-Path ${env:ProgramFiles(x86)} 'Inno Setup 6\ISCC.exe'),
    (Join-Path $env:ProgramFiles 'Inno Setup 6\ISCC.exe'),
    (Join-Path $env:LOCALAPPDATA 'Programs\Inno Setup 6\ISCC.exe'))){
    if($candidate -and [IO.File]::Exists($candidate)){$iscc=$candidate;break}
}
if(-not $iscc){throw 'Inno Setup 6 nao encontrado. Instale de https://jrsoftware.org/isdl.php e rode de novo. A pasta de arquivos ficou preparada em: '+$stage}
$setup=Join-Path $out ('TarginoRetroStation-'+$version+'-SetupInno.exe')
if([IO.File]::Exists($setup)){throw 'Build ja existe. Preserve a release anterior ou altere a versao: '+$setup}
& $iscc ('/DStageDir='+$stage) ('/DMyAppVersion='+$version) ('/O'+$out) (Join-Path $PSScriptRoot 'TarginoRetroStation.iss')
if($LASTEXITCODE -ne 0){throw 'Falha ao compilar o instalador Inno Setup'}
[pscustomobject]@{Installer=$setup;Stage=$stage;Version=$version}|ConvertTo-Json
