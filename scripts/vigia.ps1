# ============================================================
#  VIGIA - roda ESCONDIDO (so um icone perto do relogio).
#  Gasta quase nada: olha a lista de processos a cada 5 s e a
#  temperatura a cada 10 s.
#   - descobre sozinho qual jogo voce abriu e da prioridade Alta
#   - Spotify aberto durante o jogo fica em modo leve
#   - avisa se a CPU passar de 95 C
#   - quando o jogo fecha: ventoinhas no automatico, Spotify normal,
#     (opcional) volta ao perfil Normal e mostra o resumo.
#  Modo normal (ligado pelo "Preparar para jogar"): sai sozinho quando
#  o jogo fecha, ou se nenhum jogo abrir em 30 min.
#  Modo -Espera ("Preparar automatico" ligado): fica esperando; quando
#  um jogo abre, prepara o notebook sozinho com as escolhas do Preparar.
#  -Preparado = o Preparar manual ja rodou para o proximo jogo.
#  Historico de partidas (se ligado): salva cada partida em backup\historico.csv
# ============================================================
param([switch]$Prioridade, [switch]$Temperatura, [switch]$VoltarNormal, [switch]$SpotifyLeve, [switch]$Espera, [switch]$Preparado)

. (Join-Path $PSScriptRoot 'comum.ps1')
$mtx = New-Object System.Threading.Mutex($false, 'Local\OtimizadorGamerVigia')
$tem = $false
try { $tem = $mtx.WaitOne(0) } catch [System.Threading.AbandonedMutexException] { $tem = $true }
if (-not $tem) { return }

Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

# ---------- escolhas em uso ----------
# No modo normal vem dos parametros; no automatico, das alavancas do Preparar.
$script:f = @{ Prioridade = [bool]$Prioridade; Temperatura = [bool]$Temperatura; VoltarNormal = [bool]$VoltarNormal; SpotifyLeve = [bool]$SpotifyLeve }
$script:pronto = (-not $Espera) -or [bool]$Preparado
function Ler-Escolhas {
    $o = Get-OpcoesPreparar
    $script:f = @{ Prioridade = [bool]$o.Prioridade; Temperatura = [bool]$o.Temperatura; VoltarNormal = [bool]$o.VoltarNormal; SpotifyLeve = ($o.Spotify -eq 'LEVE') }
    return $o
}
if ($Espera -and -not $Preparado) { [void](Ler-Escolhas) }

# ---------- quem e jogo ----------
$conhecidos = Get-ProcessosDeJogo
$nomeDe = New-Object 'System.Collections.Generic.Dictionary[string,string]' ([StringComparer]::OrdinalIgnoreCase)
foreach ($k in $JogosConhecidos.Keys) { foreach ($p in $JogosConhecidos[$k]) { $nomeDe[$p] = $k } }
$pastas = @()
foreach ($j in (Get-JogosInstalados)) {
    if ($j.Processo -and -not $nomeDe.ContainsKey($j.Processo)) { $nomeDe[$j.Processo] = $j.Nome }
    if ($j.Pasta -and (Test-Path $j.Pasta)) { $pastas += [pscustomobject]@{ Pasta = ($j.Pasta.TrimEnd('\') + '\'); Nome = $j.Nome } }
}
$rxIgnorar = 'Crash|Launcher|EasyAntiCheat|EAC|BattlEye|BEService|UnrealCEF|CEFProcess|Helper|Setup|Update|Redist|Prereq|dxsetup|Uninst|Report'
# Jogos com anti-cheat de kernel (Vanguard da Riot) e o proprio anti-cheat: o vigia NUNCA abre esses
# processos (nem para ler o caminho, nem para mudar prioridade). Ele so ve o NOME na lista do Windows,
# igual ao Gerenciador de Tarefas. A prioridade alta do VALORANT vem do proprio Windows (registro IFEO).
$rxAntiCheat = '^(VALORANT.*|vgc|vgtray|vgk|Riot.*|League of Legends|LeagueClient.*|.*EasyAntiCheat.*|BEService.*|FortniteClient.*|Fortnite.*)$'
Add-Type -Namespace OG -Name Img -MemberDefinition @"
[DllImport("kernel32.dll", SetLastError=true)] static extern IntPtr OpenProcess(uint a, bool h, int id);
[DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
[DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)] static extern bool QueryFullProcessImageName(IntPtr h, int f, System.Text.StringBuilder s, ref int n);
public static string Caminho(int id) {
    IntPtr h = OpenProcess(0x1000, false, id);   // PROCESS_QUERY_LIMITED_INFORMATION: so le o nome do arquivo
    if (h == IntPtr.Zero) return null;
    try { var s = new System.Text.StringBuilder(1024); int n = s.Capacity; return QueryFullProcessImageName(h, 0, s, ref n) ? s.ToString() : null; }
    finally { CloseHandle(h); }
}
"@ -ErrorAction SilentlyContinue
function Get-NomeJogo([System.Diagnostics.Process]$p) {
    if ($conhecidos.Contains($p.ProcessName)) {
        if ($p.ProcessName -match $rxIgnorar) { return $null }
        if ($nomeDe.ContainsKey($p.ProcessName)) { return $nomeDe[$p.ProcessName] }
        return $p.ProcessName
    }
    if ($pastas.Count -eq 0 -or $p.Id -le 4) { return $null }
    $caminho = $null
    if ($p.ProcessName -match $rxAntiCheat) { return $null }
    try { $caminho = [OG.Img]::Caminho($p.Id) } catch { return $null }
    if (-not $caminho) { return $null }
    foreach ($x in $pastas) {
        if ($caminho.StartsWith($x.Pasta, [StringComparison]::OrdinalIgnoreCase)) {
            if ($p.ProcessName -match $rxIgnorar) { return $null }
            return $x.Nome
        }
    }
    return $null
}

# ---------- estado (o hub le este arquivo) ----------
$script:est = [ordered]@{ Pid = $PID; Ativo = $true; Espera = [bool]$Espera; Preparado = $script:pronto; Jogo = $null
                          Inicio = (Get-Date).ToString('o'); InicioJogo = $null; TempMax = 0; TempAtual = $null; Fim = $null
                          Minutos = 0; Motivo = $null; Ultima = $null }
function Salvar-Estado { $script:est.Preparado = $script:pronto; try { ($script:est | ConvertTo-Json) | Set-Content -Path $ArqVigia -Encoding UTF8 } catch { } }
Salvar-Estado

# ---------- icone perto do relogio ----------
$icone = New-Object System.Windows.Forms.NotifyIcon
try { $icone.Icon = New-Object System.Drawing.Icon ((Join-Path $PastaKit 'app\otimizador.ico'), 16, 16) } catch { $icone.Icon = [System.Drawing.SystemIcons]::Application }
function Texto-Espera { if ($Espera -and -not $script:pronto) { 'Orbis: automático, esperando um jogo' } else { 'Orbis: esperando o jogo' } }
$icone.Text = Texto-Espera
$menu = New-Object System.Windows.Forms.ContextMenuStrip
$itParar = $menu.Items.Add('Parar o vigia')
$itAbrir = $menu.Items.Add('Abrir o Orbis')
$icone.ContextMenuStrip = $menu
$icone.Visible = $true

$script:vistos = New-Object 'System.Collections.Generic.HashSet[int]'
$script:pidsJogo = New-Object 'System.Collections.Generic.HashSet[int]'
$script:pidsSpot = New-Object 'System.Collections.Generic.HashSet[int]'
$script:tick = 0; $script:avisado = $false; $script:inicio = Get-Date; $script:inicioJogo = $null; $script:saindo = $false
$script:hist = $null   # amostras da partida (so com o historico ligado)

function Ler-Temp {
    $v = Invoke-AcerGet 'GetGamingSysInfo' 0x0101
    if ($null -ne $v -and ($v -band 0xFF) -eq 0) { return [int](($v -shr 8) -band 0xFFFF) }
    $z = @(Get-TempZonas); if ($z.Count) { return [int](($z | Measure-Object -Maximum).Maximum) }
    return $null
}
function Ler-ClockGHz {
    try {
        $pi = Get-CimInstance Win32_PerfFormattedData_Counters_ProcessorInformation -Filter "Name='_Total'" -ErrorAction Stop
        return ($pi.ProcessorFrequency * $pi.PercentProcessorPerformance / 100000)
    } catch { return $null }
}
function Duracao-Txt([int]$m) { if ($m -ge 60) { '{0}h{1:00}' -f [int][Math]::Floor($m / 60), ($m % 60) } else { '{0} min' -f $m } }

# Prepara o notebook sozinho (modo automatico): mesmas escolhas do Preparar,
# mas sem fechar launchers (o jogo depende deles), sem reiniciar o Wi-Fi e sem DNS.
function Preparar-Sozinho([string]$jogo) {
    $o = Ler-Escolhas
    $o.FecharLaunchers = $false; $o.AjustesWindows = $false; $o.LimparDns = $false; $o.Auto = $true
    try { [void](& (Join-Path $PSScriptRoot 'preparar.ps1') -Op $o) } catch { }
    $script:pronto = $true
    $perf = $(if ($o.Perfil -eq 'FRESCO') { 'Fresco' } else { 'Desempenho' })
    $icone.ShowBalloonTip(5000, 'Orbis', ('{0} abriu: preparei o notebook ({1}{2}).' -f $jogo, $perf, $(if ($o.Ventoinhas) { ', ventoinhas no máximo' } else { '' })), [System.Windows.Forms.ToolTipIcon]::Info)
}

# Desfaz o que foi feito para o jogo e (no modo normal) sai.
function Encerrar([string]$motivo) {
    if ($script:saindo) { return }
    $script:saindo = $true
    $timer.Stop()
    if ($script:pronto) {
        if (Get-AcerWmi) { if ($script:f.VoltarNormal) { [void](Set-PlanoNormal) } else { [void](Set-AcerVentoinhas AUTO) } }
        elseif ($script:f.VoltarNormal) { [void](Set-PlanoNormal) }
        if ($script:f.SpotifyLeve) { [void](Set-SpotifyLeve $false) }
    }
    if ($script:inicioJogo) { $script:est.Minutos = [int]((Get-Date) - $script:inicioJogo).TotalMinutes }
    # historico da partida
    if ($script:est.Jogo -and $motivo -eq 'fim' -and $script:hist -and $script:hist.N -gt 0) {
        try {
            $h = $script:hist
            Add-Historico ([pscustomobject]@{ Data = $script:inicioJogo; Jogo = $script:est.Jogo; Minutos = $script:est.Minutos
                TempMedia = [int]($h.Soma / $h.N); TempMax = $script:est.TempMax; MinQuente = [int]($h.Quente * 10 / 60)
                ClockGHz = $(if ($h.NC -gt 0) { [double]($h.SomaC / $h.NC) } else { [double]0 }) })
        } catch { }
    }
    $txt = $null
    if ($script:est.Jogo -and $motivo -eq 'fim') {
        $txt = ('{0} fechado · {1} · máx {2} °C' -f $script:est.Jogo, (Duracao-Txt $script:est.Minutos), $script:est.TempMax)
        if ($script:pronto) { if ($script:f.VoltarNormal) { $txt += "`nPerfil Normal e ventoinhas no automático." } else { $txt += "`nVentoinhas de volta ao automático." } }
        $script:est.Ultima = ('{0} · {1} · máx {2} °C' -f $script:est.Jogo, (Duracao-Txt $script:est.Minutos), $script:est.TempMax)
    } elseif ($motivo -eq 'semjogo') { $txt = "Nenhum jogo foi aberto em 30 min.`nVentoinhas de volta ao automático." }

    # Modo automatico: volta a esperar o proximo jogo (a nao ser que tenham mandado parar)
    $continuar = $Espera -and $motivo -ne 'parado' -and $motivo -ne 'tempo'
    if ($continuar) { try { $continuar = [bool](Get-Extras).Auto } catch { } }
    if ($continuar) {
        if ($txt) { $icone.ShowBalloonTip(6000, 'Orbis', $txt, [System.Windows.Forms.ToolTipIcon]::Info) }
        $script:est.Fim = (Get-Date).ToString('o'); $script:est.Motivo = $motivo
        $script:est.Jogo = $null; $script:est.InicioJogo = $null; $script:est.TempMax = 0; $script:est.Minutos = 0
        $script:inicioJogo = $null; $script:hist = $null; $script:pronto = $false; $script:avisado = $false
        $script:inicio = Get-Date; $script:pidsJogo.Clear(); $script:pidsSpot.Clear()
        [void](Ler-Escolhas)
        $icone.Text = Texto-Espera
        Salvar-Estado
        $script:saindo = $false
        $timer.Start()
        return
    }
    $script:est.Ativo = $false; $script:est.Fim = (Get-Date).ToString('o'); $script:est.Motivo = $motivo
    Salvar-Estado
    if ($txt) {
        $icone.ShowBalloonTip(6000, 'Orbis', $txt, [System.Windows.Forms.ToolTipIcon]::Info)
        $fimT = New-Object System.Windows.Forms.Timer; $fimT.Interval = 7000
        $fimT.Add_Tick({ $icone.Visible = $false; $icone.Dispose(); [System.Windows.Forms.Application]::Exit() })
        $fimT.Start()
    } else { $icone.Visible = $false; $icone.Dispose(); [System.Windows.Forms.Application]::Exit() }
}

$itParar.Add_Click({ Encerrar 'parado' })
$itAbrir.Add_Click({ try { Start-Process (Join-Path $PastaKit 'Orbis.exe') } catch { } })

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 5000
$timer.Add_Tick({
    try {
        $script:tick++
        $agora = Get-Date
        $procs = [System.Diagnostics.Process]::GetProcesses()
        $ids = New-Object 'System.Collections.Generic.HashSet[int]'
        $novos = @()
        foreach ($p in $procs) {
            [void]$ids.Add($p.Id)
            if ($script:pidsJogo.Contains($p.Id) -or -not $script:vistos.Add($p.Id)) { continue }
            $nome = Get-NomeJogo $p
            if ($nome) { [void]$script:pidsJogo.Add($p.Id); $novos += , @($p, $nome) }
        }
        if ($novos.Count -and -not $script:est.Jogo) {
            $nome = $novos[0][1]
            if (-not $script:pronto) { Preparar-Sozinho $nome }
            $script:est.Jogo = $nome; $script:inicioJogo = $agora; $script:est.InicioJogo = $agora.ToString('o')
            if ($script:est.TempAtual) { $script:est.TempMax = $script:est.TempAtual }
            $script:hist = $null
            try { if ((Get-Extras).Historico) { $script:hist = @{ Soma = 0; N = 0; Quente = 0; SomaC = 0.0; NC = 0 } } } catch { }
            $icone.Text = ('Orbis: ' + $nome + ' em prioridade alta').Substring(0, [Math]::Min(63, ('Orbis: ' + $nome + ' em prioridade alta').Length))
            Salvar-Estado
        }
        if ($script:f.Prioridade) {
            foreach ($n in $novos) { if ($n[0].ProcessName -match $rxAntiCheat) { continue }; try { if ($n[0].PriorityClass -eq 'Normal' -or $n[0].PriorityClass -eq 'AboveNormal') { $n[0].PriorityClass = 'High' } } catch { } }
        }
        $script:pidsJogo.IntersectWith($ids); $script:vistos.IntersectWith($ids)

        if ($script:est.Jogo -and $script:pidsJogo.Count -eq 0) { Encerrar 'fim'; return }

        if ($script:f.SpotifyLeve -and $script:est.Jogo) {
            foreach ($s in @(Get-Process -Name 'Spotify' -ErrorAction SilentlyContinue)) {
                if ($script:pidsSpot.Add($s.Id)) { [void](Set-ProcessoLeve $s $true) }
            }
        }

        if (($script:tick % 2) -eq 0 -and ($script:est.Jogo -or $script:f.Temperatura)) {
            $t = Ler-Temp
            if ($t) {
                $script:est.TempAtual = $t
                if ($script:est.Jogo -and $t -gt $script:est.TempMax) { $script:est.TempMax = $t }
                if ($script:est.Jogo -and $script:hist) {
                    $script:hist.Soma += $t; $script:hist.N++; if ($t -ge 90) { $script:hist.Quente++ }
                    $c = Ler-ClockGHz; if ($c) { $script:hist.SomaC += $c; $script:hist.NC++ }
                }
                if ($script:f.Temperatura -and $t -ge 95 -and -not $script:avisado) {
                    $script:avisado = $true
                    $icone.ShowBalloonTip(8000, 'CPU muito quente: ' + $t + ' °C',
                        "Ela se protege sozinha, mas para durar mais: levante a traseira do notebook ou use o perfil Fresco.",
                        [System.Windows.Forms.ToolTipIcon]::Warning)
                }
                if ($t -lt 88) { $script:avisado = $false }
            }
        }
        if ($script:est.Jogo -and ($script:tick % 6) -eq 0) {
            $script:est.Minutos = [int]($agora - $script:inicioJogo).TotalMinutes; Salvar-Estado
        }
        # Preparou e nenhum jogo abriu em 30 min: desfaz (no automatico continua esperando)
        if (-not $script:est.Jogo -and $script:pronto -and ($agora - $script:inicio).TotalMinutes -ge 30) { Encerrar 'semjogo'; return }
        if (-not $Espera -and ($agora - $script:inicio).TotalHours -ge 8) { Encerrar 'tempo'; return }
        # Automatico desligado no hub enquanto esperava: sai
        if ($Espera -and -not $script:est.Jogo -and -not $script:pronto -and ($script:tick % 12) -eq 0) {
            $auto = $true; try { $auto = [bool](Get-Extras).Auto } catch { }
            if (-not $auto) { Encerrar 'parado'; return }
        }
    } catch { }
})
$timer.Start()
[System.Windows.Forms.Application]::Run()
try { $mtx.ReleaseMutex() } catch { }
