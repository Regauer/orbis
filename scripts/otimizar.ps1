# ============================================================
#  OTIMIZAR (global) - ajustes seguros e reversiveis para jogos.
#  Tudo que for alterado fica salvo em "backup" e pode ser
#  desfeito pela opcao Restaurar do menu.
#
#  SEGURANCA: NAO faz overclock, undervolt, nao mexe em voltagem,
#  BIOS, drivers, servicos do Windows, Windows Update, antivirus,
#  bcdedit nem prioridade "Tempo real". A CPU continua com todas
#  as protecoes de temperatura de fabrica (ela se protege sozinha).
# ============================================================
param([switch]$PularRestauracao)

. (Join-Path $PSScriptRoot 'comum.ps1')
New-Item -ItemType Directory -Force -Path $PastaBackup | Out-Null

Log ""
Log ("===== OTIMIZAR (global) - " + (Get-Date -Format "yyyy-MM-dd HH:mm:ss") + " =====") "Cyan"

Write-Host ""
Write-Host "Este script vai:" -ForegroundColor Yellow
Write-Host "  1) Criar/atualizar o plano de energia 'Otimizador Gamer' (só quando na tomada)"
Write-Host "  2) Ligar o Modo de Jogo, desligar a gravacao em segundo plano, deixar o visual"
Write-Host "     do Windows mais leve e ligar as otimizacoes para jogos em janela"
Write-Host "  3) (opcional) Tirar programas pesados da inicializacao do Windows"
Write-Host "  4) (opcional) Ajustar o arquivo de configuração do Fortnite"
Write-Host ""
Write-Host "Como a GTX 1650 não esta funcionando, quem roda os jogos e a Intel UHD (integrada)."
Write-Host "Ela divide energia, calor e memória RAM com a CPU - por isso o foco aqui e"
Write-Host "deixar RAM livre e não esquentar a CPU a toa."
Write-Host ""
if (-not (Confirmar "Aplicar?")) { Log "Cancelado. Nada foi alterado." "Yellow"; return }

# ---------- 0) ponto de restauracao ----------
Log ""
Log "[0] Ponto de restauracao do Windows..." "Cyan"
if ($PularRestauracao) {
    Log "    Pulado a seu pedido. O backup proprio do kit cobre tudo (Restaurar tudo)." "Yellow"
} else {
Write-Host "    (pode levar alguns minutos; se passar de 4 minutos o kit pula esta parte sozinho)" -ForegroundColor DarkGray
$jobRP = Start-Job -ScriptBlock { Checkpoint-Computer -Description "Antes do Otimizador Gamer" -RestorePointType MODIFY_SETTINGS -ErrorAction Stop -WarningAction SilentlyContinue }
if (Wait-Job $jobRP -Timeout 240) {
    try { Receive-Job $jobRP -ErrorAction Stop | Out-Null; Log "    OK (ou ja existia um recente)." "Green" }
    catch { Log "    Nao foi criado (protecao do sistema desligada?). O backup proprio do kit cobre tudo." "Yellow" }
} else {
    Stop-Job $jobRP -ErrorAction SilentlyContinue
    Log "    O Windows demorou demais; pulado. O backup proprio do kit cobre tudo (Restaurar tudo)." "Yellow"
}
Remove-Job $jobRP -Force -ErrorAction SilentlyContinue
}

# ---------- 1) plano de energia ----------
Log ""
Log "[1] Plano de energia..." "Cyan"
Write-Host "    Escolha o perfil:"
Write-Host "      1 = DESEMPENHO  (turbo da CPU ligado - mais FPS, mais calor)   [recomendado]"
Write-Host "      2 = FRESCO      (sem turbo - CPU bem mais fria e silenciosa, um pouco menos FPS)"
Write-Host "    (depois da para trocar com um clique no hub)"
$perfil = Read-Host "    Perfil (1 ou 2, Enter = 1)"
$nomePerfil = if ($perfil.Trim() -eq '2') { 'FRESCO' } else { 'DESEMPENHO' }
try {
    if (Set-PerfilEnergia $nomePerfil) { Log ("    Plano 'Otimizador Gamer' ATIVO - perfil " + $nomePerfil) "Green" }
    else { Log "    Nao consegui ativar o plano. O anterior continua ativo." "Yellow" }
} catch {
    Log ("    ERRO no plano de energia: " + $_.Exception.Message) "Red"
}

# ---------- 2) configuracoes de jogo do Windows ----------
Log ""
Log "[2] Modo de Jogo, gravacao em segundo plano e som em chamadas..." "Cyan"
if (-not $MesmoUsuario) {
    Log "    Pulado: elevado com outra conta de administrador. Ligue o Modo de Jogo em Configuracoes > Jogos." "Yellow"
} else {
    $regTweaks = @(
        @('HKCU:\Software\Microsoft\GameBar', 'AutoGameModeEnabled', 1, 'Modo de Jogo ligado'),
        @('HKCU:\Software\Microsoft\GameBar', 'AllowAutoGameMode', 1, 'Modo de Jogo permitido'),
        @('HKCU:\System\GameConfigStore', 'GameDVR_Enabled', 0, 'Game DVR desligado'),
        @('HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR', 'AppCaptureEnabled', 0, 'Captura da Game Bar desligada'),
        @('HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR', 'HistoricalCaptureEnabled', 0, 'Gravacao em segundo plano desligada'),
        @('HKCU:\Software\Microsoft\Multimedia\Audio', 'UserDuckingPreference', 3, 'Windows nao abaixa o som do jogo em chamadas'),
        @('HKCU:\Control Panel\Mouse', 'MouseSpeed', '0', 'Mouse: "aprimorar precisao do ponteiro" desligado (mira consistente)'),
        # Visual leve: a placa integrada tambem desenha a area de trabalho; menos efeitos = mais folga pro jogo
        @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize', 'EnableTransparency', 0, 'Visual leve: transparencia do Windows desligada'),
        @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced', 'TaskbarAnimations', 0, 'Visual leve: animacoes da barra de tarefas desligadas'),
        @('HKCU:\Control Panel\Desktop\WindowMetrics', 'MinAnimate', '0', 'Visual leve: animacao de minimizar/maximizar desligada')
    )
    $jaSalvos = ""
    if (Test-Path $ArqRegistro) { $jaSalvos = (Get-Content $ArqRegistro -Raw) }
    foreach ($r in $regTweaks) {
        try {
            $path = $r[0]; $name = $r[1]; $valor = $r[2]
            $tipo = if ($valor -is [string]) { 'String' } else { 'DWord' }
            $existia = $false; $antigo = ''
            try { $antigo = (Get-ItemProperty -Path $path -Name $name -ErrorAction Stop).$name; $existia = $true } catch { }
            $marca = "{0}|{1}|" -f $path, $name
            if (-not ([string]$jaSalvos).Contains($marca)) {
                Add-Content -Path $ArqRegistro -Value ("{0}|{1}|{2}|{3}|{4}" -f $path, $name, $existia, $antigo, $tipo) -Encoding ASCII
            }
            if (-not (Test-Path $path)) { New-Item -Path $path -Force | Out-Null }
            New-ItemProperty -Path $path -Name $name -Value $valor -PropertyType $tipo -Force | Out-Null
            if ($name -eq 'MouseSpeed') {
                # as curvas do mouse so mudam junto com os limites; zera os dois para desligar de verdade
                foreach ($n2 in @('MouseThreshold1', 'MouseThreshold2')) {
                    $m2 = "{0}|{1}|" -f $path, $n2
                    if (-not ([string]$jaSalvos).Contains($m2)) {
                        $e2 = $false; $a2 = ''
                        try { $a2 = (Get-ItemProperty -Path $path -Name $n2 -ErrorAction Stop).$n2; $e2 = $true } catch { }
                        Add-Content -Path $ArqRegistro -Value ("{0}|{1}|{2}|{3}|String" -f $path, $n2, $e2, $a2) -Encoding ASCII
                    }
                    New-ItemProperty -Path $path -Name $n2 -Value '0' -PropertyType String -Force | Out-Null
                }
            }
            Log ("    OK   " + $r[3] + "  (antes: " + $(if ($existia) { $antigo } else { 'nao definido' }) + ")") "Green"
        } catch {
            Log ("    ERRO em " + $r[1] + ": " + $_.Exception.Message) "Red"
        }
    }
    # "Otimizacoes para jogos em janela" do Windows 11 (recurso oficial da Microsoft):
    # jogos DirectX 10/11 em janela/tela cheia sem borda ficam com menos atraso.
    try {
        $dxPath = 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences'; $dxNome = 'DirectXUserGlobalSettings'
        $existia = $false; $antigo = ''
        try { $antigo = (Get-ItemProperty -Path $dxPath -Name $dxNome -ErrorAction Stop).$dxNome; $existia = $true } catch { }
        $marca = "{0}|{1}|" -f $dxPath, $dxNome
        if (-not ([string]$jaSalvos).Contains($marca)) {
            Add-Content -Path $ArqRegistro -Value ("{0}|{1}|{2}|{3}|String" -f $dxPath, $dxNome, $existia, $antigo) -Encoding ASCII
        }
        $novoDx = if ($antigo -match 'SwapEffectUpgradeEnable=\d') { $antigo -replace 'SwapEffectUpgradeEnable=\d', 'SwapEffectUpgradeEnable=1' } else { ($antigo.TrimEnd(';') + ';SwapEffectUpgradeEnable=1;').TrimStart(';') }
        if (-not (Test-Path $dxPath)) { New-Item -Path $dxPath -Force | Out-Null }
        New-ItemProperty -Path $dxPath -Name $dxNome -Value $novoDx -PropertyType String -Force | Out-Null
        Log "    OK   Otimizacoes para jogos em janela (menos atraso em DirectX 11)" "Green"
    } catch { Log ("    ERRO nas otimizacoes de janela: " + $_.Exception.Message) "Red" }
    Log "    (mouse e animacoes passam a valer depois de sair e entrar de novo no Windows)" "DarkGray"
}

# ---------- 3) inicializacao do Windows ----------
Log ""
Log "[3] Programas que abrem sozinhos com o Windows..." "Cyan"
if (-not $MesmoUsuario) {
    Log "    Pulado (outra conta de administrador)." "Yellow"
} else {
    $chaveRun = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
    $chaveAprov = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'
    # Nunca oferecer: audio, seguranca, anti-cheat, touchpad, Acer
    $protegidos = 'SecurityHealth|Defender|Vanguard|vgtray|Rtk|Realtek|Synaptics|Elan|NitroSense|Acer|Intel|Killer|OneDrive|Updater|Update'
    $itens = @()
    try {
        foreach ($nome in @((Get-Item -Path $chaveRun -ErrorAction Stop).Property)) {
            if (-not $nome -or $nome -match $protegidos) { continue }
            $ligado = $true
            try {
                $b = (Get-ItemProperty -Path $chaveAprov -Name $nome -ErrorAction Stop).$nome
                if ($b -and ($b[0] % 2) -eq 1) { $ligado = $false }
            } catch { }
            if ($ligado) { $itens += $nome }
        }
    } catch { }
    if ($itens.Count -eq 0) {
        Log "    Nenhum programa extra ligado na inicializacao." "Green"
    } else {
        for ($i = 0; $i -lt $itens.Count; $i++) { Write-Host ("      {0,2}) {1}" -f ($i + 1), $itens[$i]) }
        Write-Host "    Cada um desses come RAM - e a placa integrada usa a MESMA RAM como memória de vídeo."
        Write-Host "    Desligar aqui só impede de abrir sozinho; o programa continua instalado e abre normal quando você clicar."
        $esc = Read-Host "    Numeros para desligar separados por virgula (T = todos, Enter = nenhum)"
        $alvo = @()
        if ($esc -match '^\s*[tT]') { $alvo = $itens }
        else { foreach ($n in ($esc -split '[,; ]+')) { if ($n -match '^\d+$' -and [int]$n -ge 1 -and [int]$n -le $itens.Count) { $alvo += $itens[[int]$n - 1] } } }
        if (-not (Test-Path $chaveAprov)) { New-Item -Path $chaveAprov -Force | Out-Null }
        foreach ($nome in ($alvo | Select-Object -Unique)) {
            try {
                $antes = $null
                try { $antes = (Get-ItemProperty -Path $chaveAprov -Name $nome -ErrorAction Stop).$nome } catch { }
                $hex = if ($antes) { ($antes | ForEach-Object { $_.ToString('X2') }) -join '' } else { '' }
                Add-Content -Path $ArqInicializacao -Value ("{0}|{1}" -f $nome, $hex) -Encoding UTF8
                $bytes = [byte[]](3, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)   # 3 = desligado (igual o Gerenciador de Tarefas)
                [BitConverter]::GetBytes((Get-Date).ToFileTime()).CopyTo($bytes, 4)
                New-ItemProperty -Path $chaveAprov -Name $nome -Value $bytes -PropertyType Binary -Force | Out-Null
                Log ("    OK   " + $nome + " nao abre mais sozinho") "Green"
            } catch { Log ("    ERRO em " + $nome + ": " + $_.Exception.Message) "Red" }
        }
        if ($alvo.Count -eq 0) { Log "    Nada alterado." "Gray" }
    }
}

# ---------- 4) Fortnite ----------
Log ""
Log "[4] Configuracao do Fortnite..." "Cyan"
$ini = Join-Path $LocalApp 'FortniteGame\Saved\Config\WindowsClient\GameUserSettings.ini'
if (-not (Test-Path $ini)) {
    Log "    Fortnite nao encontrado; pulado." "DarkGray"
} elseif (Get-Process -Name 'Fortnite*' -ErrorAction SilentlyContinue) {
    Log "    O Fortnite esta ABERTO. Feche o jogo e rode de novo para aplicar esta parte." "Yellow"
} elseif (Confirmar "    Ajustar o Fortnite (tela cheia, VSync off, 1280x720 com a mesma carga 3D)?") {
    & (Join-Path $PSScriptRoot 'jogo-fortnite.ps1') -Ini $ini
} else {
    Log "    Fortnite mantido como esta." "Gray"
}

Log ""
Log "===== CONCLUIDO =====" "Cyan"
Log "Antes de jogar: notebook NA TOMADA e clique em 'Preparar para jogar' no hub (ele ja liga o modo Desempenho e as ventoinhas)."
Log "Para desfazer tudo: botao 'Restaurar tudo' no hub (modo Avancado)."
