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
foreach($name in @('avatar.png','banner.png','fundo.jpg','logo-tr.png','logo-tr-esfera.png','logo-tr-transparente.png')){Copy-Item -LiteralPath (Join-Path $project ('assets\'+$name)) -Destination (Join-Path $addon 'Marca')}
# Arte personalizada do setup: gera as imagens do assistente a partir da esfera TR.
Add-Type -AssemblyName System.Drawing
$esferaPath=Join-Path $project 'assets\logo-tr-esfera.png'
if([IO.File]::Exists($esferaPath)){
    $esfera=[Drawing.Image]::FromFile($esferaPath)
    foreach($spec in @(@('WizardImage.bmp',164,314),@('WizardSmallImage.bmp',55,55))){
        $bmp=New-Object Drawing.Bitmap($spec[1],$spec[2])
        $g=[Drawing.Graphics]::FromImage($bmp)
        $g.Clear([Drawing.Color]::FromArgb(11,11,11))
        $side=[Math]::Min($spec[1],$spec[2])-16
        $g.DrawImage($esfera,[int](($spec[1]-$side)/2),[int](($spec[2]-$side)/2),$side,$side)
        $g.Dispose()
        $bmp.Save((Join-Path $PSScriptRoot $spec[0]),[Drawing.Imaging.ImageFormat]::Bmp)
        $bmp.Dispose()
    }
    $esfera.Dispose()
}
$splashVideo=Join-Path $project 'assets\splash_tr.mp4'; if([IO.File]::Exists($splashVideo)){[void][IO.Directory]::CreateDirectory((Join-Path $addon 'Midia')); Copy-Item -LiteralPath $splashVideo -Destination (Join-Path $addon 'Midia\splash_tr.mp4')}
[void][IO.Directory]::CreateDirectory((Join-Path $addon 'Marca\Sistemas'))
# As logos vivem no repositorio em base64 (.png.b64); o build decodifica para PNG de verdade.
foreach($b64 in Get-ChildItem -Path (Join-Path $project 'assets\sistemas\*.png.b64')){
    $pngName=$b64.Name.Substring(0,$b64.Name.Length-4)
    [IO.File]::WriteAllBytes((Join-Path $addon ('Marca\Sistemas\'+$pngName)),[Convert]::FromBase64String([IO.File]::ReadAllText($b64.FullName)))
}
# Cards de sistema prontos (logo oficial sobre fundo do tema), gerados no build:
# a tela de sistemas nao depende do worker de artes para mostrar as logos.
Add-Type -AssemblyName System.Drawing
$cardsDir=Join-Path $addon 'Marca\SistemasCards'
[void][IO.Directory]::CreateDirectory($cardsDir)
$cardColors=@{'snes'='#AB85FF';'genesis'='#3289FF';'sms'='#EF584C';'gamegear'='#52B6FF';'n64'='#4DC98B'}
foreach($logoFile in Get-ChildItem -Path (Join-Path $addon 'Marca\Sistemas\*.png')){
    $bitmap=New-Object Drawing.Bitmap(480,680)
    $g=[Drawing.Graphics]::FromImage($bitmap)
    $brush=$null;$accent=$null;$image=$null
    try{
        $rect=New-Object Drawing.Rectangle(0,0,480,680)
        $brush=New-Object Drawing.Drawing2D.LinearGradientBrush($rect,[Drawing.Color]::FromArgb(27,37,60),[Drawing.Color]::FromArgb(8,13,24),90)
        $g.FillRectangle($brush,$rect);$g.SmoothingMode='AntiAlias';$g.InterpolationMode='HighQualityBicubic'
        $hex=if($cardColors.ContainsKey($logoFile.BaseName)){$cardColors[$logoFile.BaseName]}else{'#49C4E5'}
        $accent=New-Object Drawing.SolidBrush([Drawing.ColorTranslator]::FromHtml($hex));$g.FillRectangle($accent,0,0,480,8)
        $stream=New-Object IO.MemoryStream(,[IO.File]::ReadAllBytes($logoFile.FullName));try{$loaded=[Drawing.Image]::FromStream($stream);$image=New-Object Drawing.Bitmap($loaded);$loaded.Dispose()}finally{$stream.Dispose()}
        $scale=[Math]::Min(460/$image.Width,600/$image.Height)
        $w=[single]($image.Width*$scale);$h=[single]($image.Height*$scale)
        $g.DrawImage($image,([single]((480-$w)/2)),([single]((680-$h)/2)),$w,$h)
        $bitmap.Save((Join-Path $cardsDir $logoFile.Name),[Drawing.Imaging.ImageFormat]::Png)
    }finally{foreach($r in @($image,$accent,$brush,$g,$bitmap)){if($r){$r.Dispose()}}}
}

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
