# ============================================================
#  MODO JOGO (qualquer jogo) - rode antes de abrir o jogo.
#  Nao altera configuracao permanente nenhuma:
#   - confere tomada e ativa o plano do kit
#   - fecha programas em segundo plano (com sua confirmacao)
#   - espera o jogo abrir, coloca prioridade "Acima do normal"
#     e fica vigiando temperatura e travamento por calor da CPU
# ============================================================

. (Join-Path $PSScriptRoot 'comum.ps1')
Write-Host "===== MODO JOGO =====" -ForegroundColor Cyan

# ---------- 1) energia ----------
Titulo "[1] Energia"
try {
    Add-Type -AssemblyName System.Windows.Forms
    $ps = [System.Windows.Forms.SystemInformation]::PowerStatus
    if ([string]$ps.PowerLineStatus -eq 'Online') { Write-Host "    Notebook na tomada: OK" -ForegroundColor Green }
    else { Write-Host "    ATENÇÃO: NA BATERIA. Ligue o carregador - na bateria o FPS cai muito." -ForegroundColor Red }
} catch { }
# Usa o ultimo perfil de jogo escolhido (Desempenho ou Fresco)
$perfilJogo = 'DESEMPENHO'
$arqPerfil = Join-Path $PastaBackup 'perfil-atual.txt'
if (Test-Path $arqPerfil) { $p0 = (Get-Content $arqPerfil -Raw).Trim(); if ($p0 -eq 'FRESCO') { $perfilJogo = 'FRESCO' } }
if (Set-PerfilEnergia $perfilJogo -Silencioso) {
    Write-Host ("    Perfil " + $perfilJogo + " ativo: OK") -ForegroundColor Green
    if (Get-AcerWmi) { Write-Host ("    NitroSense: modo " + $(if ($perfilJogo -eq 'FRESCO') { 'Equilibrado' } else { 'Desempenho' }) + " + ventoinhas no MÁXIMO: OK") -ForegroundColor Green }
} else {
    Write-Host "    Não consegui ativar o perfil de energia." -ForegroundColor Yellow
}

# ---------- 2) programas em segundo plano ----------
Titulo "[2] Programas em segundo plano"
$jogos = Get-ProcessosDeJogo
# Fechados a forca (nao guardam trabalho)
$forcar = @('wallpaper32', 'wallpaper64', 'webwallpaper32', 'chrome', 'brave', 'msedge', 'firefox', 'opera', 'opera_gx',
            'OneDrive', 'slack', 'WhatsApp', 'WhatsApp.Root', 'ChatGPT', 'GeminiAppLauncher', 'Gemini',
            'ms-teams', 'Teams', 'PhoneExperienceHost', 'Widgets', 'DSATray',
            'IntelGraphicsSoftware', 'IntelGraphicsSoftware.Overlay')
# Launchers: so fecha se nao for o launcher do jogo que voce vai abrir
$launchers = @('steam', 'steamwebhelper', 'EpicGamesLauncher', 'EpicWebHelper', 'RiotClientServices', 'RiotClientUx', 'RiotClientUxRender')
# Fechados com educacao (se houver algo nao salvo, o programa pergunta)
$gentil = @('Code', 'CapCut', 'Notion', 'WINWORD', 'EXCEL', 'POWERPNT')
# Nunca fecha: Discord (call), anti-cheat, audio, sistema

# Spotify: pode ficar aberto em "modo leve" para ouvir musica jogando
$spotifyLeve = $true
$spot = @(Get-Process -Name 'Spotify' -ErrorAction SilentlyContinue)
if ($spot.Count -gt 0) {
    Write-Host ("    Spotify aberto ({0} MB)." -f [int](($spot | Measure-Object WorkingSet64 -Sum).Sum / 1MB))
    if (Confirmar "    Vai ouvir musica jogando? (S = deixa aberto e LEVE / Enter = fecha o Spotify)") {
        $r = Set-SpotifyLeve $true
        Write-Host ("    Spotify em modo leve: prioridade baixa + modo eficiencia. RAM: {0} MB -> {1} MB" -f $r.AntesMB, $r.DepoisMB) -ForegroundColor Green
        Write-Host "    Dica: deixe o Spotify MINIMIZADO enquanto joga (aberto na tela ele desenha animacoes)." -ForegroundColor DarkGray
    } else {
        $spotifyLeve = $false
        foreach ($p in $spot) { try { Stop-Process -Id $p.Id -Force -ErrorAction Stop } catch { } }
        Write-Host "    Spotify fechado." -ForegroundColor Green
    }
}

$achados = @(Get-Process -Name ($forcar + $gentil) -ErrorAction SilentlyContinue | Where-Object { -not $jogos.Contains($_.ProcessName) })
$achadosL = @(Get-Process -Name $launchers -ErrorAction SilentlyContinue)

if ($achados.Count -eq 0) {
    Write-Host "    Nenhum programa pesado da lista esta aberto." -ForegroundColor Green
} else {
    Write-Host "    Abertos agora:"
    $achados | Group-Object ProcessName | ForEach-Object {
        Write-Host ("      {0,-26} {1,6} MB" -f $_.Name, [int](($_.Group | Measure-Object WorkingSet64 -Sum).Sum / 1MB))
    }
    if (Confirmar "    Fechar esses programas?") {
        foreach ($p in $achados) {
            if ($gentil -contains $p.ProcessName) { try { $p.CloseMainWindow() | Out-Null } catch { } }
            else { try { Stop-Process -Id $p.Id -Force -ErrorAction Stop } catch { } }
        }
        Start-Sleep -Seconds 2
        Write-Host "    Programas fechados." -ForegroundColor Green
    }
}
if ($achadosL.Count -gt 0) {
    $nomes = ($achadosL | Select-Object -ExpandProperty ProcessName -Unique) -join ', '
    Write-Host ("    Launchers abertos: " + $nomes)
    Write-Host "    (Fortnite precisa da Epic, CS2 da Steam e VALORANT do Riot. Feche só os que NÃO vai usar.)" -ForegroundColor DarkGray
    if (Confirmar "    Fechar TODOS os launchers? (o do seu jogo abre de novo sozinho quando voce clicar no jogo)") {
        foreach ($p in $achadosL) { try { Stop-Process -Id $p.Id -Force -ErrorAction Stop } catch { } }
        Write-Host "    Launchers fechados." -ForegroundColor Green
    }
}
if (Get-Process -Name 'Discord' -ErrorAction SilentlyContinue) {
    Write-Host "    Discord aberto (ok para call). Desligue nele: Overlay de jogo e Aceleracao de hardware." -ForegroundColor Yellow
}

# ---------- 3) rede e memoria ----------
Titulo "[3] Rede e memoria"
try { & ipconfig /flushdns | Out-Null; Write-Host "    Cache de DNS limpo: OK" -ForegroundColor Green } catch { }
try {
    $p = New-Object System.Net.NetworkInformation.Ping; $t = @(); $perdas = 0
    for ($i = 0; $i -lt 8; $i++) {
        try { $r = $p.Send('1.1.1.1', 1000); if ($r.Status -eq 'Success') { $t += [double]$r.RoundtripTime } else { $perdas++ } } catch { $perdas++ }
        Start-Sleep -Milliseconds 120
    }
    if ($t.Count -gt 0) {
        $m = $t | Measure-Object -Average -Minimum -Maximum
        Write-Host ("    Ping: min {0} | media {1:N0} | max {2} ms | perda {3}/8" -f $m.Minimum, $m.Average, $m.Maximum, $perdas)
    }
} catch { }
try {
    $os = Get-CimInstance Win32_OperatingSystem
    $livre = $os.FreePhysicalMemory / 1MB
    Write-Host ("    RAM livre: {0:N1} GB de {1:N1} GB" -f $livre, ($os.TotalVisibleMemorySize / 1MB)) $(if ($livre -lt 4) { 'Yellow' } else { 'Green' })
} catch { }

# ---------- 4) vigia do jogo ----------
Titulo "[4] Vigia do jogo"
Write-Host "    Abra o jogo agora. Esta janela vai:"
Write-Host "      - colocar o jogo em prioridade 'Acima do normal' (seguro; nunca 'Tempo real')"
Write-Host "      - avisar se a temperatura subir demais ou se a CPU estiver segurando o clock por calor"
Write-Host "    Para sair: feche esta janela ou aperte Ctrl+C. (Enter agora = pular o vigia)"
if (-not (Confirmar "    Ligar o vigia?")) { Write-Host "    Bom jogo!" -ForegroundColor Green; return }

$tratados = New-Object System.Collections.Generic.HashSet[int]
$spotTratados = New-Object System.Collections.Generic.HashSet[int]
foreach ($p in @(Get-Process -Name 'Spotify' -ErrorAction SilentlyContinue)) { [void]$spotTratados.Add($p.Id) }
$jogoAtual = $null; $pico = 0; $avisoCalor = $false; $inicio = Get-Date; $throttle = 0; $amostras = 0
while ($true) {
    $proc = @(Get-Process -ErrorAction SilentlyContinue | Where-Object { $jogos.Contains($_.ProcessName) })
    foreach ($g in $proc) {
        if ($tratados.Add($g.Id)) {
            try {
                if ($g.PriorityClass -eq 'Normal') { $g.PriorityClass = 'AboveNormal'; Write-Host ("    " + $g.ProcessName + ": prioridade Acima do normal") -ForegroundColor Green }
            } catch { Write-Host ("    " + $g.ProcessName + ": protegido pelo anti-cheat; deixado como esta (normal).") -ForegroundColor DarkGray }
            $jogoAtual = $g.ProcessName
        }
    }
    # Spotify aberto DEPOIS (ou reaberto) tambem fica leve enquanto o jogo roda
    if ($spotifyLeve -and $jogoAtual) {
        foreach ($s in @(Get-Process -Name 'Spotify' -ErrorAction SilentlyContinue)) {
            if ($spotTratados.Add($s.Id)) { if (Set-ProcessoLeve $s $true) { Write-Host "    Spotify: modo leve ligado" -ForegroundColor Green } }
        }
    }
    if ($proc.Count -eq 0 -and $jogoAtual) {
        Write-Host ""
        if (Get-AcerWmi) { [void](Set-AcerVentoinhas AUTO); Write-Host "    Ventoinhas de volta ao automático." -ForegroundColor Green }
        if ($spotifyLeve -and (Get-Process -Name 'Spotify' -ErrorAction SilentlyContinue)) { [void](Set-SpotifyLeve $false); Write-Host "    Spotify de volta ao normal." -ForegroundColor Green }
        Write-Host ("    Jogo fechado. Temperatura maxima vista: {0} C | tempo com clock limitado: {1}%" -f $pico, $(if ($amostras) { [int](100 * $throttle / $amostras) } else { 0 })) -ForegroundColor Cyan
        break
    }

    $t = 0
    $ac = Get-AcerStatus
    if ($ac -and $ac.TempCPU) { $t = $ac.TempCPU } else { $temps = @(Get-TempZonas); if ($temps.Count -gt 0) { $t = ($temps | Measure-Object -Maximum).Maximum } }
    if ($t -gt $pico) { $pico = $t }
    $cpuUso = 0; $cpuDes = 0
    try {
        $pi = Get-CimInstance Win32_PerfFormattedData_Counters_ProcessorInformation -Filter "Name='_Total'" -ErrorAction Stop
        $cpuUso = [int]$pi.PercentProcessorUtility; $cpuDes = [int]$pi.PercentProcessorPerformance
    } catch { }
    if ($jogoAtual) {
        $amostras++
        # Com o jogo rodando e a CPU ocupada, desempenho abaixo de ~60% do nominal indica limitacao (calor/energia)
        if ($cpuUso -ge 30 -and $cpuDes -gt 0 -and $cpuDes -lt 60) { $throttle++ }
    }
    $linha = "    [{0:HH:mm:ss}] {1} | CPU uso {2,3}% | clock {3,3}% do nominal | temp {4} C" -f (Get-Date), $(if ($jogoAtual) { $jogoAtual } else { 'aguardando jogo...' }), $cpuUso, $cpuDes, $(if ($t) { $t } else { '?' })
    $cor = 'Gray'
    if ($t -ge 95) { $cor = 'Red' } elseif ($t -ge 88) { $cor = 'Yellow' }
    Write-Host $linha -ForegroundColor $cor
    if ($t -ge 95 -and -not $avisoCalor) {
        $avisoCalor = $true
        Write-Host "    !!! MUITO QUENTE. A CPU vai se proteger sozinha (reduz o clock), mas para durar mais:" -ForegroundColor Red
        Write-Host "        ventoinha no máximo no NitroSense, levante a traseira do notebook, limpe as entradas de ar," -ForegroundColor Red
        Write-Host "        ou rode OTIMIZAR de novo e escolha o perfil FRESCO." -ForegroundColor Red
        try { [console]::Beep(880, 300) } catch { }
    }
    if (((Get-Date) - $inicio).TotalHours -gt 6) { break }
    Start-Sleep -Seconds 5
}
Write-Host "    Vigia encerrado." -ForegroundColor Green
