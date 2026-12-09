# ============================================================
#  OTIMIZAR VALORANT (so com o jogo FECHADO)
#  Mexe so nos arquivos de configuracao do proprio jogo:
#  graficos no minimo, sem VSync, tela cheia, resolucao escolhida.
#  Resolucao 4:3 (ex.: 1280x960) = imagem ESTICADA: alem do jogo, a
#  escala da tela do Windows passa de 'manter proporcao' para 'esticar'
#  (so vale fora da resolucao nativa; a area de trabalho nao muda).
#  Backup na 1a vez em backup\valorant\ ; -Restaurar volta tudo.
#  Devolve uma lista @{T = texto; S = ok | info | aviso}.
# ============================================================
param([switch]$Restaurar, [int]$Largura = 1280, [int]$Altura = 720)

. (Join-Path $PSScriptRoot 'comum.ps1')
function Resultado([string]$t, [string]$s = 'ok') { [pscustomobject]@{ T = $t; S = $s } }

$base = Join-Path $env:LOCALAPPDATA 'VALORANT\Saved\Config'
$pastaBk = Join-Path $PastaBackup 'valorant'
$arqEscala = Join-Path $PastaBackup 'escala-tela.json'
$chaveCfg = 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers\Configuration'

# Escala da tela (Windows): 3 = esticar; o padrao do notebook e 4 = manter proporcao (faixas pretas)
function Get-ChavesEscala { @(Get-ChildItem $chaveCfg -Recurse -ErrorAction SilentlyContinue | Where-Object { $_.Property -contains 'Scaling' }) }
function Set-EscalaEsticar {
    $orig = @{}; if (Test-Path $arqEscala) { (Get-Content $arqEscala -Raw | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $orig[$_.Name] = [int]$_.Value } }
    $n = 0
    foreach ($k in Get-ChavesEscala) {
        $p = $k.Name -replace '^HKEY_LOCAL_MACHINE', 'HKLM:'
        if (-not $orig.ContainsKey($p)) { $orig[$p] = [int]$k.GetValue('Scaling') }
        if ([int]$k.GetValue('Scaling') -ne 3) { Set-ItemProperty -Path $p -Name 'Scaling' -Value 3 -Type DWord -ErrorAction Stop; $n++ }
    }
    if ($orig.Count) { $orig | ConvertTo-Json | Set-Content $arqEscala -Encoding UTF8 }
    return $n
}
function Undo-EscalaEsticar {
    if (-not (Test-Path $arqEscala)) { return $false }
    (Get-Content $arqEscala -Raw | ConvertFrom-Json).PSObject.Properties | ForEach-Object {
        if (Test-Path $_.Name) { Set-ItemProperty -Path $_.Name -Name 'Scaling' -Value ([int]$_.Value) -Type DWord -ErrorAction SilentlyContinue }
    }
    Remove-Item $arqEscala -Force
    return $true
}
$esticada = [Math]::Abs(($Largura / $Altura) - (16 / 9)) -gt 0.05

# ---------- ajustes do Windows so para o VALORANT (aprovados pelo usuario; todos voltam no Restaurar) ----------
$arqSist = Join-Path $PastaBackup 'valorant-sistema.txt'
$arqDef = Join-Path $PastaBackup 'defender-exclusoes.txt'
$chaveLayers = 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\Layers'
function Get-PastaValorant { $j = @(Get-JogosInstalados | Where-Object { $_.Nome -eq 'VALORANT' -and $_.Pasta -and (Test-Path $_.Pasta) }); if ($j.Count) { $j[0].Pasta } else { $null } }
function Get-ExeValorant { $p = Get-PastaValorant; if (-not $p) { return $null }; $e = Join-Path $p 'live\ShooterGame\Binaries\Win64\VALORANT-Win64-Shipping.exe'; if (Test-Path $e) { $e } else { $null } }
function Set-SistemaValorant {
    $pasta = Get-PastaValorant; $exe = Get-ExeValorant
    if (-not $pasta -or -not $exe) { Resultado 'Não achei a pasta do VALORANT (ajustes do Windows pulados)' 'aviso'; return }
    # 1) antivirus nao escaneia a pasta do jogo enquanto ele le os arquivos (igual ao Fortnite)
    try {
        $ja = @(); if (Test-Path $arqDef) { $ja = @(Get-Content $arqDef) }
        if (@((Get-MpPreference).ExclusionPath) -notcontains $pasta) { Add-MpPreference -ExclusionPath $pasta -ErrorAction Stop }
        if ($ja -notcontains $pasta) { Add-Content -Path $arqDef -Value $pasta -Encoding UTF8 }
        Resultado 'Antivírus não escaneia a pasta do VALORANT (o resto do PC continua protegido)'
    } catch { Resultado ('Antivírus: não consegui ajustar (' + $_.Exception.Message + ')') 'aviso' }
    # 2) o Windows nunca coloca o jogo em "modo economia" (EcoQoS)
    try {
        & powercfg.exe /powerthrottling disable /path "$exe" 2>&1 | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "powercfg $LASTEXITCODE" }
        Resultado 'Windows não economiza CPU no VALORANT'
    } catch { Resultado ('Economia de energia: não consegui ajustar (' + $_.Exception.Message + ')') 'aviso' }
    # 3) sem "otimizacao de tela cheia" (tela cheia exclusiva de verdade)
    try {
        $atual = $null; try { $atual = [string](Get-ItemProperty -Path $chaveLayers -Name $exe -ErrorAction Stop).$exe } catch { }
        if ($atual -notmatch 'DISABLEDXMAXIMIZEDWINDOWEDMODE') {
            $novo = if ($atual) { ($atual.Trim() + ' DISABLEDXMAXIMIZEDWINDOWEDMODE') } else { '~ DISABLEDXMAXIMIZEDWINDOWEDMODE' }
            if (-not (Test-Path $chaveLayers)) { New-Item -Path $chaveLayers -Force | Out-Null }
            Set-RegComBackup $chaveLayers $exe $novo 'String'
        }
        Resultado 'Otimização de tela cheia desligada no VALORANT'
    } catch { Resultado ('Tela cheia: não consegui ajustar (' + $_.Exception.Message + ')') 'aviso' }
    Set-Content -Path $arqSist -Value $exe -Encoding UTF8
}
function Undo-SistemaValorant {
    if (-not (Test-Path $arqSist)) { return $false }
    $exe = (Get-Content $arqSist -Raw).Trim()
    $pasta = Get-PastaValorant
    if ($pasta) {
        try { Remove-MpPreference -ExclusionPath $pasta -ErrorAction Stop } catch { }
        if (Test-Path $arqDef) { $resto = @(Get-Content $arqDef | Where-Object { $_.Trim() -and $_ -ne $pasta }); if ($resto.Count) { Set-Content $arqDef $resto -Encoding UTF8 } else { Remove-Item $arqDef -Force } }
    }
    if ($exe) {
        & powercfg.exe /powerthrottling reset /path "$exe" 2>&1 | Out-Null
        Undo-RegComBackup $chaveLayers $exe
    }
    Remove-Item $arqSist -Force
    return $true
}

function Nome-Backup($arq) { Join-Path $pastaBk (($arq.FullName.Substring($base.Length).TrimStart('\')) -replace '[\\/:]', '_') }

if ($Restaurar) {
    if (Undo-EscalaEsticar) { Resultado 'Escala da tela voltou ao normal (vale depois de reiniciar)' }
    if (Undo-SistemaValorant) { Resultado 'Antivírus, economia de energia e tela cheia do VALORANT voltaram ao normal' }
    if (Get-Process -Name 'VALORANT-Win64-Shipping', 'VALORANT' -ErrorAction SilentlyContinue) {
        Resultado 'Feche o VALORANT e restaure de novo para voltar os arquivos do jogo.' 'aviso'; return
    }
    $n = 0
    foreach ($a in @(Get-ChildItem $base -Recurse -Filter 'GameUserSettings.ini' -ErrorAction SilentlyContinue)) { $bk = Nome-Backup $a; if (Test-Path $bk) { Copy-Item $bk $a.FullName -Force; $n++ } }
    if ($n) { Resultado "Configurações do VALORANT restauradas ($n arquivo(s))" } else { Resultado 'Não há backup dos arquivos do VALORANT para restaurar.' 'info' }
    return
}

if (Get-Process -Name 'VALORANT-Win64-Shipping', 'VALORANT' -ErrorAction SilentlyContinue) {
    Resultado 'Feche o VALORANT antes (ele regrava as configurações ao sair).' 'aviso'; return
}
if (-not (Test-Path $base)) {
    Resultado 'Abra o VALORANT uma vez até o menu e feche; depois rode de novo.' 'aviso'; return
}
$arqs = @(Get-ChildItem $base -Recurse -Filter 'GameUserSettings.ini' -ErrorAction SilentlyContinue)
if ($arqs.Count -eq 0) { Resultado 'Ainda não há configurações do VALORANT. Abra o jogo até o menu e feche.' 'aviso'; return }

# Troca (ou cria) chave=valor dentro de [secao]
function Set-Ini([string]$txt, [string]$secao, [string]$chave, [string]$valor) {
    $nl = "`r`n"
    $m = [regex]::Match($txt, '(?m)^\[' + [regex]::Escape($secao) + '\][ \t]*(\r?\n|\z)')
    if (-not $m.Success) { return ($txt.TrimEnd() + $nl + $nl + "[$secao]" + $nl + "$chave=$valor" + $nl) }
    $ini = $m.Index + $m.Length
    $prox = [regex]::Match($txt.Substring($ini), '(?m)^\[')
    $fim = if ($prox.Success) { $ini + $prox.Index } else { $txt.Length }
    $bloco = $txt.Substring($ini, $fim - $ini)
    $rxK = '(?m)^' + [regex]::Escape($chave) + '=[^\r\n]*'
    if ([regex]::IsMatch($bloco, $rxK)) { $bloco = [regex]::Replace($bloco, $rxK, ("$chave=$valor").Replace('$', '$$')) }
    else { $bloco = "$chave=$valor" + $nl + $bloco }
    return $txt.Substring(0, $ini) + $bloco + $txt.Substring($fim)
}

$sgu = '/Script/ShooterGame.ShooterGameUserSettings'
$valores = [ordered]@{
    # tela: cheia de verdade (menos atraso), resolucao escolhida, sem VSync
    'bUseVSync' = 'False'; 'bUseDynamicResolution' = 'False'
    'ResolutionSizeX' = "$Largura"; 'ResolutionSizeY' = "$Altura"
    'LastUserConfirmedResolutionSizeX' = "$Largura"; 'LastUserConfirmedResolutionSizeY' = "$Altura"
    'DesiredScreenWidth' = "$Largura"; 'DesiredScreenHeight' = "$Altura"
    'LastUserConfirmedDesiredScreenWidth' = "$Largura"; 'LastUserConfirmedDesiredScreenHeight' = "$Altura"
    'FullscreenMode' = '0'; 'LastConfirmedFullscreenMode' = '0'; 'PreferredFullscreenMode' = '0'
    'bShouldLetterbox' = 'False'; 'bLastConfirmedShouldLetterbox' = 'False'
}
$qualidade = [ordered]@{
    # 0 = Baixo em tudo (o VALORANT grava 3 = Alto na 1a vez). Sao os "numeros" que mais pesam na placa Intel:
    'sg.ViewDistanceQuality' = '0'; 'sg.AntiAliasingQuality' = '0'; 'sg.ShadowQuality' = '0'; 'sg.GlobalIlluminationQuality' = '0'
    'sg.ReflectionQuality' = '0'; 'sg.PostProcessQuality' = '0'; 'sg.TextureQuality' = '0'; 'sg.EffectsQuality' = '0'
    'sg.FoliageQuality' = '0'; 'sg.ShadingQuality' = '0'
}

New-Item -ItemType Directory -Force -Path $pastaBk | Out-Null
$ok = 0
foreach ($a in $arqs) {
    try {
        $bk = Nome-Backup $a
        if (-not (Test-Path $bk)) { Copy-Item $a.FullName $bk -Force }
        if ($a.IsReadOnly) { $a.IsReadOnly = $false }
        $txt = [IO.File]::ReadAllText($a.FullName)
        foreach ($k in $valores.Keys) { $txt = Set-Ini $txt $sgu $k $valores[$k] }
        foreach ($k in $qualidade.Keys) { $txt = Set-Ini $txt 'ScalabilityGroups' $k $qualidade[$k] }
        [IO.File]::WriteAllText($a.FullName, $txt, (New-Object Text.UTF8Encoding $false))
        $ok++
    } catch { Resultado ('Não consegui alterar ' + $a.Name + ': ' + $_.Exception.Message) 'aviso' }
}
if ($ok) {
    Resultado ('Gráficos do VALORANT no mínimo ({0} perfil(is))' -f $ok)
    Resultado ('Tela cheia em {0}x{1}, sem VSync{2}' -f $Largura, $Altura, $(if ($esticada) { ', esticada (sem faixas pretas)' } else { '' }))
    try {
        if ($esticada) {
            $n = Set-EscalaEsticar
            if ($n) { Resultado 'Escala da tela: esticar. Reinicie o notebook uma vez para valer.' 'aviso' } else { Resultado 'Escala da tela já estava em esticar' 'info' }
        } elseif (Undo-EscalaEsticar) { Resultado 'Escala da tela voltou ao normal (vale depois de reiniciar)' 'info' }
    } catch { Resultado ('Não consegui mudar a escala da tela: ' + $_.Exception.Message) 'aviso' }
    Set-SistemaValorant
    Resultado 'Backup salvo; "Restaurar tudo" ou Restaurar VALORANT volta como era' 'info'
}
