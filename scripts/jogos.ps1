# ============================================================
#  MEUS JOGOS - reconhece os jogos instalados e mostra a melhor
#  configuracao para ESTE computador (classe 1 = so placa integrada,
#  2 = intermediario, 3 = forte; vem do reconhecimento do PC).
#  Jogos que o kit nao conhece: ele descobre o motor do jogo
#  (Unreal, Unity, Source) e da as dicas certas para ele.
#  Dot-source depois do comum.ps1 e do computador.ps1.
# ============================================================

# Dicas por jogo. C1/C2/C3 = classe do PC. Aplicar = o kit sabe mexer nos arquivos do jogo.
$BaseJogos = [ordered]@{
    'VALORANT' = @{ Aplicar = 'valorant'; Tipo = 'tiro competitivo'
        C1 = @('Resolução 1024x768 esticada (a que rodou melhor aqui: ~120 FPS)', 'Tudo no Baixo, Renderização multithread LIGADA', 'Vinheta, Bloom, Distorção e Sombras desligados', 'Limitar FPS sempre: desligado; nos menus: 60')
        C2 = @('Resolução da tela (ou 1280x960 esticada)', 'Material e Textura Médio, o resto Baixo', 'Multithread ligado, V-Sync desligado', 'Limite de FPS = Hz da tela + 10')
        C3 = @('Resolução da tela', 'Qualidade Alta, Antisserrilhamento MSAA 2x', 'NVIDIA Reflex: Ligado + Boost', 'Limite de FPS = 2x o Hz da tela') }
    'Fortnite' = @{ Aplicar = 'fortnite'; Tipo = 'battle royale'
        C1 = @('Modo de renderização: DESEMPENHO (o mais leve)', '1280x720, tela cheia, resolução 3D 100%', 'Distância de visão Média, o resto Baixo', 'Limite de FPS 60 (estável é melhor que pulando)')
        C2 = @('DirectX 12, gráficos Médios', 'Resolução 3D 100%, sombras desligadas', 'Limite de FPS = Hz da tela')
        C3 = @('DirectX 12, Épico ou Alto', 'Nanite e Lumen opcionais (pesam)', 'NVIDIA Reflex: Ligado + Boost') }
    'Counter-Strike 2' = @{ Aplicar = ''; Tipo = 'tiro competitivo'
        C1 = @('1280x960 esticada ou 1024x768', 'Tudo no Baixo, Boost de contraste ligado', 'Multisampling: Nenhum, FidelityFX Super Resolution: Desempenho', 'Opções de inicialização na Steam: -fullscreen')
        C2 = @('Resolução da tela ou 1280x960 esticada', 'Sombras Alto (ajudam a ver inimigos), resto Médio', 'MSAA 2x')
        C3 = @('Resolução da tela, Alto', 'MSAA 4x, Reflex ligado') }
    'League of Legends' = @{ Aplicar = ''; Tipo = 'MOBA'
        C1 = @('Qualidade Muito baixa, Sombras desligadas', 'Limite de quadros 60 ou 80', 'Esperar pela sincronização vertical: desligado', 'Antisserrilhamento desligado')
        C2 = @('Qualidade Média, limite = Hz da tela')
        C3 = @('Qualidade Muito alta, limite = Hz da tela') }
    'Roblox' = @{ Aplicar = ''; Tipo = 'plataforma'
        C1 = @('Modo gráfico Manual, qualidade 1 a 3', 'Feche abas do navegador enquanto joga', 'Use o app Roblox da loja (o do navegador pesa mais)')
        C2 = @('Qualidade 5 a 7')
        C3 = @('Qualidade máxima') }
    'Minecraft' = @{ Aplicar = ''; Tipo = 'sandbox'
        C1 = @('Java: instale Sodium/Fabric (dobra o FPS na placa integrada)', 'Distância de renderização 8 chunks', 'Gráficos Rápidos, nuvens desligadas, partículas Mínimas', 'Bedrock (Windows) já roda bem mais leve')
        C2 = @('Distância 12 a 16 chunks, Sodium recomendado')
        C3 = @('Distância 24+, shaders opcionais') }
    'Rocket League' = @{ Aplicar = ''; Tipo = 'competitivo'
        C1 = @('1280x720, qualidade Desempenho', 'Desligue: luz dinâmica, sombras, efeitos climáticos', 'Limite de FPS 60 ou 120')
        C2 = @('Qualidade Alta, limite = Hz da tela')
        C3 = @('Qualidade Alta, render 100%, sem V-Sync') }
    'GTA V' = @{ Aplicar = ''; Tipo = 'mundo aberto'
        C1 = @('1280x720, tudo Normal, MSAA desligado', 'Densidade de população e variedade no mínimo', 'Escala de distância 0')
        C2 = @('1080p, Alto, sombras Suaves')
        C3 = @('1080p+ Muito alto, MSAA 2x') }
    'Bloons TD 6' = @{ Aplicar = ''; Tipo = 'estratégia'
        C1 = @('Limite de FPS 60 e qualidade baixa nas rodadas finais')
        C2 = @('Padrão, limite = Hz da tela')
        C3 = @('Tudo no máximo') }
}
$DicasMotor = @{
    'Unreal' = @('Jogo em Unreal Engine: procure "Escala de resolução 3D" e deixe 70-85%', 'Sombras, pós-processamento e efeitos no Baixo', 'Se tiver DLSS/FSR/TSR: modo Desempenho')
    'Unity' = @('Jogo em Unity: qualidade Baixa e sombras desligadas', 'V-Sync desligado e limite de FPS fixo', 'Se ficar travando: tela cheia em vez de janela')
    'Source' = @('Jogo em Source: tudo Baixo, -fullscreen nas opções da Steam', 'Multisampling desligado')
    'Outro' = @('Comece com resolução 1280x720 e gráficos Baixos', 'V-Sync desligado e limite de FPS fixo (60 ou o Hz da tela)', 'Tela cheia rende mais que janela')
}

function Get-MotorJogo([string]$pasta) {
    if (-not $pasta -or -not (Test-Path -LiteralPath $pasta)) { return 'Outro' }
    try {
        if (@(Get-ChildItem -LiteralPath $pasta -Filter 'UnityPlayer.dll' -Recurse -Depth 2 -ErrorAction SilentlyContinue).Count) { return 'Unity' }
        if (@(Get-ChildItem -LiteralPath $pasta -Filter '*-Win64-Shipping.exe' -Recurse -Depth 5 -ErrorAction SilentlyContinue).Count -or (Test-Path -LiteralPath (Join-Path $pasta 'Engine\Binaries'))) { return 'Unreal' }
        if ((Test-Path -LiteralPath (Join-Path $pasta 'game\bin\win64')) -or @(Get-ChildItem -LiteralPath $pasta -Filter '*.vpk' -Depth 2 -ErrorAction SilentlyContinue | Select-Object -First 1).Count) { return 'Source' }
    } catch { }
    return 'Outro'
}
function Get-ExeJogo($j) {
    switch -Regex ($j.Nome) {
        '^VALORANT$' { $e = Join-Path $j.Pasta 'live\VALORANT.exe'; if (Test-Path $e) { return $e } }
        '^Fortnite' { $e = Join-Path $j.Pasta 'FortniteGame\Binaries\Win64\FortniteClient-Win64-Shipping.exe'; if (Test-Path $e) { return $e } }
        '^Roblox$' { $v = @(Get-ChildItem (Join-Path $env:LOCALAPPDATA 'Roblox\Versions') -Filter 'RobloxPlayerBeta.exe' -Recurse -Depth 2 -ErrorAction SilentlyContinue | Select-Object -First 1); if ($v.Count) { return $v[0].FullName } }
    }
    if ($j.Pasta -and (Test-Path -LiteralPath $j.Pasta)) {
        foreach ($pn in @($j.Processo) + @($JogosConhecidos[$j.Nome]) + @($(if ($j.Nome -match 'Counter-Strike') { 'cs2' }))) {
            if (-not $pn) { continue }
            $y = @(Get-ChildItem -LiteralPath $j.Pasta -Filter ($pn + '.exe') -Recurse -Depth 5 -ErrorAction SilentlyContinue | Select-Object -First 1)
            if ($y.Count) { return $y[0].FullName }
        }
        $x = @(Get-ChildItem -LiteralPath $j.Pasta -Filter '*.exe' -Recurse -Depth 3 -ErrorAction SilentlyContinue | Where-Object { $_.Name -notmatch 'unins|setup|crash|redist|launcher|helper|vc_|dx|EasyAntiCheat|BattlEye|UnityCrash' } | Sort-Object Length -Descending | Select-Object -First 1)
        if ($x.Count) { return $x[0].FullName }
    }
    return $null
}
function Get-ArqFortnite { $a = Join-Path $env:LOCALAPPDATA 'FortniteGame\Saved\Config\WindowsClient\GameUserSettings.ini'; if (Test-Path $a) { $a } else { $null } }

# Lista os jogos instalados com as dicas para este PC
function Get-MeusJogos {
    $pc = $null; try { $pc = Get-PerfilComputador } catch { }
    $classe = $(if ($pc -and $pc.Classe) { [int]$pc.Classe } else { 1 })
    $vistos = @{}; $r = @()
    foreach ($j in @(Get-JogosInstalados)) {
        $chave = $null
        foreach ($k in $BaseJogos.Keys) { if ($j.Nome -like "$k*" -or ($k -eq 'Counter-Strike 2' -and $j.Nome -match 'Counter-Strike')) { $chave = $k; break } }
        $nome = $(if ($chave) { $chave } else { $j.Nome })
        if ($vistos[$nome]) { continue }; $vistos[$nome] = $true
        if ($chave) {
            $b = $BaseJogos[$chave]
            $dicas = @($b["C$classe"]); $tipo = $b.Tipo; $aplicar = $b.Aplicar; $origem = 'perfil do kit'
        } else {
            $motor = Get-MotorJogo $j.Pasta
            $dicas = @($DicasMotor[$motor]); $tipo = $(if ($motor -ne 'Outro') { "motor $motor" } else { 'jogo' }); $aplicar = ''; $origem = 'descoberto agora'
        }
        if ($classe -le 1 -and $pc -and $pc.TelaHz -ge 100 -and -not ($dicas -match 'limite|Limite|FPS')) { $dicas += 'Limite o FPS em 60 ou 90 para ficar estável' }
        if ($aplicar -eq 'fortnite' -and -not (Get-ArqFortnite)) { $aplicar = '' }
        $r += [pscustomobject]@{ Nome = $nome; Loja = $j.Loja; Tipo = $tipo; Origem = $origem; Dicas = $dicas; Aplicar = $aplicar; Exe = (Get-ExeJogo $j); Classe = $classe }
    }
    return @($r | Sort-Object @{ e = { if ($_.Aplicar) { 0 } elseif ($_.Origem -eq 'perfil do kit') { 1 } else { 2 } } }, Nome)
}
