# Pure matching/cache rules shared by the UI and the artwork worker.
function Get-HydraArtworkQueryTitle([string]$name){
    $name=$name -replace '(?i)\.png$',''
    $name=$name -replace '(?i)\s*\.(?:sfc|smc|sms|nes|md|bin|gen|gg|gb|gbc|gba|n64|z64|v64|iso|chd|cue|32x|pce|sgx|a26|a78|lnx|ws|wsc|ngp|ngc|col|int|vec|d64|adf|rvz|wbfs|gcm|gcz|pbp|m3u|zip|7z|rar)\s*$',''
    $name=$name -replace '(?i)\s+[—–-]\s+(?:Telegram|TESTE SOB DEMANDA)\s*$',''
    return $name.Trim()
}
function Normalize-HydraArtworkTitle([string]$name){
    $name=Get-HydraArtworkQueryTitle $name
    $name=$name -replace '\([^)]*\)|\[[^]]*\]',' '
    $name=$name -replace '(?i)[_ -]+(?:ptbr|pt-br|traduzid[ao]s?|translation|hack|v\d+(?:\.\d+)*).*$',''
    $name=$name -replace '(?i)_(?:gg|sms|snes)$',''
    $name=$name -replace '(?i)[_ ]+(?:USA|US|Europe|EU|Japan|Brazil|World|Korea|Asia)\s*$',''
    # Article order and filename-safe ampersands differ between dump sets.
    $name=$name -replace '(?i)\b(?:the|and)\b',' '
    # Numeros romanos e comuns sao o mesmo titulo: Street Fighter 2 = Street Fighter II.
    # X fica de fora de proposito: Mega Man X nao e Mega Man 10.
    $romanos=@{'ii'='2';'iii'='3';'iv'='4';'v'='5';'vi'='6';'vii'='7';'viii'='8';'ix'='9';'xi'='11';'xii'='12';'xiii'='13';'xiv'='14';'xv'='15'}
    $name=[regex]::Replace($name,'(?i)\b(xv|xiii|xii|xiv|xi|viii|vii|vi|iv|ix|iii|ii|v)\b',{param($m)$romanos[$m.Value.ToLowerInvariant()]})
    $name=$name.Normalize([Text.NormalizationForm]::FormD) -replace '\p{Mn}',''
    return ($name.ToLowerInvariant() -replace '[^a-z0-9]','')
}
function ConvertTo-HydraArtworkCatalogue([string]$html,[string]$url){
    $exact=@{};$normalized=@{}
    foreach($match in [regex]::Matches($html,'(?i)href="([^"?]+\.png)"')){
        $file=[Net.WebUtility]::HtmlDecode([Uri]::UnescapeDataString($match.Groups[1].Value))
        if($file.IndexOfAny([char[]]@('/','\',':')) -ge 0){continue}
        $exact[$file]=$url+[Uri]::EscapeDataString($file)
        $key=Normalize-HydraArtworkTitle $file
        if(-not $normalized.ContainsKey($key)){$normalized[$key]=New-Object Collections.Generic.List[string]}
        $normalized[$key].Add($file)
    }
    if(-not $exact.Count){throw 'Indice de capas vazio ou invalido; nao e uma ausencia de correspondencia do jogo.'}
    return @{Exact=$exact;Normalized=$normalized}
}
# Aliases embutidos (sistema|titulo normalizado -> nome no indice Libretro).
# Montados uma unica vez ao carregar o modulo, nao a cada jogo consultado.
$script:HydraArtworkBuiltInAliases=@{
        'sms|columns'='Columns _ Shapes and Columns';
        'sms|eswatcityundersiege'='E-SWAT';
        'sms|summergames'='Summer Games _ Jogos Olimpicos';
        'sms|worldcupitalia90'="World Cup Italia '90 _ Super Futebol II";
        'snes|spawn'="Todd McFarlane's Spawn - The Video Game";
        'snes|mahoukishirayearth'='Magic Knight Rayearth';
        'snes|treasureofrudras'='Rudra no Hihou';
        'snes|disneyspinocchio'='Pinocchio';
        'snes|frontmissiongunhazard'='Front Mission Series - Gun Hazard';
        'snes|princeofpersia2shadowflame'='Prince of Persia 2';
        'snes|streetfighter2turbohyperfighting'='Street Fighter II Turbo';
        'snes|joeemac2lostintropics'='Joe _ Mac 2 - Lost in the Tropics';
        'snes|tomejerry'='Tom and Jerry';
        'snes|marvelous'='Marvelous - Mouhitotsu no Takara-jima';
        'snes|marvelousanothertreasureisland'='Marvelous - Mouhitotsu no Takara-jima';
        'snes|secretofstars'='Tecmo Secret of the Stars';
        'snes|sailormoonanotherstory'='Bishoujo Senshi Sailor Moon - Another Story';
        'snes|assaultsuitsvalken'='Juusou Kihei Valken';
        'snes|fantasticparodius'='Gokujou Parodius';
        'snes|chattingparodiuslive'='Jikkyou Oshaberi Parodius';
        'snes|mickeydonaldmagicaladventure3'='Mickey to Donald - Magical Adventure 3';
        'snes|mobilesuitgundamwingendlessduel'='Shin Kidou Senki Gundam W - Endless Duel';
        'snes|flyingherobugyurusadventure'='Flying Hero - Bugyuru no Daibouken';
        'snes|racoonrascal'='Araiguma Rascal';
        'snes|tomorrowsjoe'='Ashita no Joe';
        'snes|sdgreatbattleanewchallenge'='SD The Great Battle - Aratanaru Chousen';
        'snes|supernaxatopenspikemcfanggolf'='Super Naxat Open - Golf de Shoubu da Dorabocchan';
        'snes|ganbaregoemonrescueofprincessyuki'='Ganbare Goemon - Yuki Hime Kyuushutsu Emaki';
        'snes|goforitgoemonrescueofprincessyuki'='Ganbare Goemon - Yuki Hime Kyuushutsu Emaki';
        'snes|goemon2oestranhogeneralmacguiness'='Ganbare Goemon 2 - Kiteretsu Shougun Magginesu';
        'snes|getgoingebisumarumechanicalmazemysteryofmissinggoemon'='Soreyuke Ebisumaru Karakuri Meiro - Kieta Goemon no Nazo!!';
        'snes|soreyukeebisumarumechanicalmazemysteryofmissinggoemon'='Soreyuke Ebisumaru Karakuri Meiro - Kieta Goemon no Nazo!!';
        'nes|simpsonsbartvsspacemutants'='Simpsons, The - Bart vs. the Space Mutants';
        'nes|addams'='Addams Family, The'
}
# Aliases extras do usuario (Dados\hydra-capas-aliases.json). Formato:
# { "snes": { "Nome do jogo na biblioteca": "Nome exato no Libretro" }, "nes": { ... } }
# Valores vazios sao ignorados. Os do usuario tem prioridade sobre os embutidos.
$script:HydraArtworkUserAliases=@{}
$script:HydraArtworkUserAliasError=''
function Import-HydraArtworkUserAliases([string]$Path){
    $script:HydraArtworkUserAliases=@{};$script:HydraArtworkUserAliasError=''
    if(-not $Path -or -not [IO.File]::Exists($Path)){return 0}
    try{
        if((Get-Item -LiteralPath $Path).Length -gt 1MB){throw 'Arquivo de aliases excede 1 MB.'}
        $json=[IO.File]::ReadAllText($Path)|ConvertFrom-Json
        $loaded=@{}
        foreach($system in @($json.PSObject.Properties)){
            $systemId=([string]$system.Name).Trim().ToLowerInvariant()
            if(-not $systemId -or $system.Value -isnot [pscustomobject]){continue}
            foreach($pair in @($system.Value.PSObject.Properties)){
                $target=[string]$pair.Value
                if($pair.Value -isnot [string] -or -not $target.Trim()){continue}
                $key=Normalize-HydraArtworkTitle $pair.Name
                if($key){$loaded[$systemId+'|'+$key]=$target.Trim()}
            }
        }
        $script:HydraArtworkUserAliases=$loaded
        return $loaded.Count
    }catch{
        $script:HydraArtworkUserAliasError=$_.Exception.Message
        $script:HydraArtworkUserAliases=@{}
        return 0
    }
}
function Get-HydraArtworkAlias([string]$systemId,[string]$name){
    $key=Normalize-HydraArtworkTitle $name
    if($systemId -eq 'nes' -and $name -match '^Simpsons_PT-BR_v\d+_DEBUG_Fase_[1-5]_(?:Springfield|Shopping|Krustyland|Museu|Usina)$'){
        return 'Simpsons, The - Bart vs. the Space Mutants'
    }
    $id=$systemId+'|'+$key
    if($script:HydraArtworkUserAliases.ContainsKey($id)){return $script:HydraArtworkUserAliases[$id]}
    return $script:HydraArtworkBuiltInAliases[$id]
}
function Find-HydraArtworkCandidate($catalogue,[string]$name,[string]$systemId=''){
    $filename=(Get-HydraArtworkQueryTitle $name)+'.png'
    if($catalogue.Exact.ContainsKey($filename)){return $catalogue.Exact[$filename]}
    $key=Normalize-HydraArtworkTitle $name
    $alias=Get-HydraArtworkAlias $systemId $name
    if($alias){$key=Normalize-HydraArtworkTitle $alias}
    $choices=@($catalogue.Normalized[$key]|Where-Object {$_ -and $_ -notmatch '(?i)\((?:Beta|Proto|Demo)'})
    # No prefix guessing: Street Fighter must not become Street Fighter II.
    $choice=$choices|Sort-Object @{Expression={if($_ -match '\(Brazil'){0}elseif($_ -match '\(USA'){1}elseif($_ -match '\(World'){2}elseif($_ -match '\(Europe'){3}else{4}}},Length|Select-Object -First 1
    if($choice){return $catalogue.Exact[$choice]}
    return $null
}
function Get-HydraSupplementalArtwork([string]$systemId,[string]$name){
    # Platform-specific gameplay image, never advertised as an official box cover.
    if($systemId -eq '3do' -and (Normalize-HydraArtworkTitle $name) -eq 'pacman'){
        return 'https://archive3do.com/wp-content/uploads/2023/05/capture-4.png'
    }
    return $null
}
function Test-HydraArtworkRetryDue($entry,[string]$name=''){
    if(-not $entry){return $false}
    if($entry.Status -eq 'error'){
        if($entry.TransportVersion -ne 5){return $true}
        # Falhas atuais não são reconsultadas em todo início do launcher.
        # A ação "Tentar novamente artes pendentes" continua fazendo a limpeza manual.
        return $false
    }elseif($entry.Status -eq 'fallback'){
        if($entry.MatchingVersion -ne 5){return $true}
        if($name -and $entry.MatchName -cne (Normalize-HydraArtworkTitle $name)){return $true}
        $minutes=1440
    }else{return $false}
    $checked=[datetime]::MinValue
    return (-not [datetime]::TryParse([string]$entry.Checked,[ref]$checked) -or ([datetime]::UtcNow-$checked.ToUniversalTime()).TotalMinutes -ge $minutes)
}
function Get-HydraArtworkStyleVersion($entry,$kind){
    if($kind -eq 'system'){return 5}
    if($entry -and $entry.Status -eq 'downloaded'){return 2}
    return 3
}
