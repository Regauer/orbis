# ============================================================
#  RECURSOS EXTRAS - cada um tem a sua alavanca no hub
#  (pagina "Recursos extras"). TODOS comecam DESLIGADOS.
#  Desligar a alavanca volta como era; "Restaurar tudo" tambem.
#  E carregado automaticamente no fim do comum.ps1.
# ============================================================
$ArqExtras       = Join-Path $PastaBackup 'extras.json'
$ArqHistorico    = Join-Path $PastaBackup 'historico.csv'
$ArqOpcoesPrep   = Join-Path $PastaBackup 'preparar.json'
$NomeTarefaVigia = 'Otimizador Gamer - modo automatico'

# ---------- escolhas salvas ----------
function Get-Extras {
    $e = [ordered]@{ Auto = $false; Historico = $false; Carga80 = $false; PontoRestauracao = $false; SemInterrupcao = $false }
    if (Test-Path $ArqExtras) {
        try { $j = Get-Content $ArqExtras -Raw | ConvertFrom-Json; foreach ($k in @($e.Keys)) { if ($null -ne $j.$k) { $e[$k] = [bool]$j.$k } } } catch { }
    }
    return $e
}
function Save-Extra([string]$Nome, [bool]$Valor) {
    $e = Get-Extras; $e[$Nome] = $Valor
    New-Item -ItemType Directory -Force -Path $PastaBackup | Out-Null
    ($e | ConvertTo-Json) | Set-Content -Path $ArqExtras -Encoding UTF8
}
# Escolhas do "Preparar para jogar" (as mesmas alavancas do hub)
function Get-OpcoesPreparar {
    $o = @{ Perfil = 'DESEMPENHO'; Ventoinhas = $true; FecharProgramas = $true; FecharLaunchers = $false; AjustesWindows = $true
            LimparDns = $true; Prioridade = $true; Temperatura = $true; VoltarNormal = $true; Spotify = 'LEVE' }
    if (Test-Path $ArqOpcoesPrep) {
        try { $j = Get-Content $ArqOpcoesPrep -Raw | ConvertFrom-Json; foreach ($k in @($o.Keys)) { if ($null -ne $j.$k) { $o[$k] = $j.$k } } } catch { }
    }
    return $o
}

# Liga/desliga um recurso. Devolve $true se deu certo (ultimo item da saida).
function Set-Extra([string]$Nome, [bool]$Ligar) {
    $ok = $true
    switch ($Nome) {
        'Auto'           { $ok = Set-ModoAutomatico $Ligar }
        'Carga80'        { $ok = Set-Carga80 $Ligar }
        'SemInterrupcao' { $ok = Set-SemInterrupcao $Ligar }
    }
    if ($ok) { Save-Extra $Nome $Ligar }
    return [bool]$ok
}
# Estado real de tudo (para a pagina do hub)
function Get-ExtrasEstado {
    $e = Get-Extras
    $c = Get-Carga80
    $e.Carga80Suporte = ($null -ne $c)
    if ($null -ne $c) { $e.Carga80 = $c }
    $e.Auto = [bool](Get-ScheduledTask -TaskName $NomeTarefaVigia -ErrorAction SilentlyContinue)
    return $e
}

# ---------- 1) PREPARAR AUTOMATICO ----------
# Uma tarefa do Windows abre o vigia escondido quando voce entra na conta.
# Ele fica esperando (0,1% de CPU) e prepara sozinho quando um jogo abre.
function Set-ModoAutomatico([bool]$Ligar) {
    try {
        if ($Ligar) {
            $ps  = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
            $arg = '--headless "' + $ps + '" -NoProfile -ExecutionPolicy Bypass -STA -File "' + (Join-Path $PSScriptRoot 'vigia.ps1') + '" -Espera'
            $usu = $env:USERDOMAIN + '\' + $env:USERNAME
            $acao = New-ScheduledTaskAction -Execute (Join-Path $env:SystemRoot 'System32\conhost.exe') -Argument $arg -WorkingDirectory $PastaKit
            $gat  = New-ScheduledTaskTrigger -AtLogOn -User $usu
            $cfg  = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew
            $pri  = New-ScheduledTaskPrincipal -UserId $usu -LogonType Interactive -RunLevel Highest
            Register-ScheduledTask -TaskName $NomeTarefaVigia -Action $acao -Trigger $gat -Settings $cfg -Principal $pri -Force -ErrorAction Stop | Out-Null
            $v = Get-VigiaEstado
            if (-not ($v -and $v.Vivo)) { [void](Start-Vigia -Espera) }
        } else {
            Unregister-ScheduledTask -TaskName $NomeTarefaVigia -Confirm:$false -ErrorAction SilentlyContinue
            $v = Get-VigiaEstado
            # so para o vigia se ele estiver apenas esperando (no meio de um jogo ele termina sozinho)
            if ($v -and $v.Vivo -and $v.Espera -and -not $v.Jogo -and -not $v.Preparado) { Stop-Vigia }
        }
        return $true
    } catch { return $false }
}

# ---------- 2) HISTORICO DE PARTIDAS ----------
function Add-Historico($s) {
    New-Item -ItemType Directory -Force -Path $PastaBackup | Out-Null
    if (-not (Test-Path $ArqHistorico)) { Set-Content -Path $ArqHistorico -Value 'Data;Jogo;Minutos;TempMedia;TempMax;MinQuente;ClockGHz' -Encoding UTF8 }
    $inv = [Globalization.CultureInfo]::InvariantCulture
    $linha = '{0};{1};{2};{3};{4};{5};{6}' -f $s.Data.ToString('yyyy-MM-dd HH:mm', $inv), ($s.Jogo -replace ';', ','), $s.Minutos, $s.TempMedia, $s.TempMax, $s.MinQuente, $s.ClockGHz.ToString('0.00', $inv)
    Add-Content -Path $ArqHistorico -Value $linha -Encoding UTF8
}
function Get-Historico([int]$Max = 8) {
    if (-not (Test-Path $ArqHistorico)) {
        $e = Get-Extras
        $t = if ($e.Historico) { 'Nenhuma partida salva ainda. Jogue uma partida e volte aqui.' } else { 'O histórico está desligado. Ligue a alavanca "Histórico de partidas" e jogue.' }
        return @([pscustomobject]@{ T = $t; S = 'info' })
    }
    $inv = [Globalization.CultureInfo]::InvariantCulture
    $linhas = @(Import-Csv $ArqHistorico -Delimiter ';' | Select-Object -Last $Max)
    [array]::Reverse($linhas)
    foreach ($l in $linhas) {
        $d = [datetime]::ParseExact($l.Data, 'yyyy-MM-dd HH:mm', $inv)
        $m = [int]$l.Minutos
        $dur = if ($m -ge 60) { '{0}h{1:00}' -f [int][Math]::Floor($m / 60), ($m % 60) } else { "$m min" }
        $clk = [double]::Parse($l.ClockGHz, $inv)
        $t = '{0:dd/MM HH:mm}  ·  {1}  ·  {2}  ·  CPU média {3} °C, máx {4} °C  ·  {5:N1} GHz' -f $d, $l.Jogo, $dur, $l.TempMedia, $l.TempMax, $clk
        if ([int]$l.MinQuente -gt 0) { $t += ('  ·  {0} min acima de 90 °C' -f $l.MinQuente) }
        [pscustomobject]@{ T = $t; S = $(if ([int]$l.TempMax -ge 95) { 'aviso' } else { 'ok' }) }
    }
}

# ---------- 3) LIMITE DE CARGA 80% (recurso oficial da Acer, o mesmo do NitroSense) ----------
function Get-Carga80 {   # $true / $false ; $null = este notebook nao tem
    try {
        $i = Get-CimInstance -Namespace root/WMI -ClassName BatteryControl -ErrorAction Stop | Select-Object -First 1
        $r = Invoke-CimMethod -InputObject $i -MethodName GetBatteryHealthControlStatus -Arguments @{ uBatteryNo = [byte]1; uFunctionQuery = [byte]1; uReserved = [byte[]](0, 0) } -ErrorAction Stop
        if (-not ([int]$r.uFunctionList -band 1)) { return $null }
        return ([int]$r.uFunctionStatus[0] -eq 1)
    } catch { return $null }
}
function Set-Carga80([bool]$Ligar) {
    try {
        $i = Get-CimInstance -Namespace root/WMI -ClassName BatteryControl -ErrorAction Stop | Select-Object -First 1
        [void](Invoke-CimMethod -InputObject $i -MethodName SetBatteryHealthControl -Arguments @{ uBatteryNo = [byte]1; uFunctionMask = [byte]1; uFunctionStatus = [byte]$(if ($Ligar) { 1 } else { 0 }); uReservedIn = [byte[]](0, 0, 0, 0, 0) } -ErrorAction Stop)
        Start-Sleep -Milliseconds 400
        return ((Get-Carga80) -eq $Ligar)
    } catch { return $false }
}

# ---------- 4) PONTO DE RESTAURACAO (no maximo 1 por semana, antes de preparar) ----------
function New-PontoRestauracaoKit {
    $ult = $null
    try { $ult = Get-ComputerRestorePoint -ErrorAction Stop | Where-Object { $_.Description -like 'Otimizador Gamer*' -or $_.Description -like 'Antes do Otimizador*' } | ForEach-Object { $_.ConvertToDateTime($_.CreationTime) } | Sort-Object | Select-Object -Last 1 } catch { }
    if ($ult -and ((Get-Date) - $ult).TotalDays -lt 7) { return 'recente' }
    try {
        Enable-ComputerRestore -Drive ($env:SystemDrive + '\') -ErrorAction SilentlyContinue
        Checkpoint-Computer -Description ('Otimizador Gamer - ' + (Get-Date -Format 'dd/MM/yyyy')) -RestorePointType MODIFY_SETTINGS -ErrorAction Stop -WarningAction SilentlyContinue
        return 'criado'
    } catch { return 'erro' }
}

# ---------- 5) JOGO SEM INTERRUPCAO ----------
#  - o Windows Update nao reinicia sozinho com voce logado (as atualizacoes continuam chegando)
#  - "horario ativo" 10h as 4h (o Windows nao reinicia nesse horario)
#  - atualizacoes baixam so da Microsoft (sem enviar para outros PCs) e no maximo 50% da internet em segundo plano
$ValoresSemInterrupcao = @(
    @('HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU', 'NoAutoRebootWithLoggedOnUsers', 1),
    @('HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings', 'SmartActiveHoursState', 0),
    @('HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings', 'ActiveHoursStart', 10),
    @('HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings', 'ActiveHoursEnd', 4),
    @('HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization', 'DODownloadMode', 0),
    @('HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization', 'DOPercentageMaxBackgroundBandwidth', 50)
)
# Volta um valor gravado por Set-RegComBackup e tira ele do arquivo de backup
function Undo-RegComBackup([string]$Path, [string]$Nome) {
    if (-not (Test-Path $ArqRegistro)) { return }
    $marca = '{0}|{1}|' -f $Path, $Nome
    $linhas = @(Get-Content $ArqRegistro)
    $l = $linhas | Where-Object { $_.StartsWith($marca) } | Select-Object -First 1
    if (-not $l) { return }
    $pt = $l.Split('|'); $tipo = if ($pt.Count -ge 5 -and $pt[4]) { $pt[4] } else { 'DWord' }
    if ($pt[2] -eq 'True') {
        $v = if ($tipo -eq 'DWord') { [int]$pt[3] } else { $pt[3] }
        New-ItemProperty -Path $Path -Name $Nome -Value $v -PropertyType $tipo -Force | Out-Null
    } else { Remove-ItemProperty -Path $Path -Name $Nome -ErrorAction SilentlyContinue }
    @($linhas | Where-Object { -not $_.StartsWith($marca) }) | Set-Content -Path $ArqRegistro -Encoding ASCII
}
function Set-SemInterrupcao([bool]$Ligar) {
    try {
        foreach ($v in $ValoresSemInterrupcao) {
            if ($Ligar) {
                $atual = $null; try { $atual = (Get-ItemProperty -Path $v[0] -Name $v[1] -ErrorAction Stop).($v[1]) } catch { }
                if ("$atual" -ne "$($v[2])") { Set-RegComBackup $v[0] $v[1] $v[2] 'DWord' }
            } else { Undo-RegComBackup $v[0] $v[1] }
        }
        return $true
    } catch { return $false }
}

# ---------- FERRAMENTAS (so rodam quando voce clica) ----------
# Teste de ping: mede de verdade (nao "reduz" nada). ICMP para o roteador/internet
# e tempo de conexao TCP para os servidores da Amazon onde o Fortnite roda.
function Test-PingJogos([int]$Vezes = 15) {
    $alvos = @()
    $gw = $null; try { $gw = (Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction Stop | Sort-Object RouteMetric | Select-Object -First 1).NextHop } catch { }
    if ($gw) { $alvos += , @('Seu roteador (Wi-Fi)', 'icmp', $gw, 5) }
    $alvos += , @('Internet (Cloudflare)', 'icmp', '1.1.1.1', 25)
    $alvos += , @('São Paulo (Fortnite BR, Valorant, CS2)', 'tcp', 'ec2.sa-east-1.amazonaws.com', 40)
    $alvos += , @('EUA leste (Fortnite NA-East, Roblox)', 'tcp', 'ec2.us-east-1.amazonaws.com', 160)
    $ping = New-Object System.Net.NetworkInformation.Ping
    foreach ($a in $alvos) {
        $tempos = New-Object System.Collections.Generic.List[double]; $perdas = 0
        $ip = $a[2]
        if ($a[1] -eq 'tcp') { try { $ip = ([System.Net.Dns]::GetHostAddresses($a[2]) | Where-Object { $_.AddressFamily -eq 'InterNetwork' } | Select-Object -First 1) } catch { $ip = $null } }
        if (-not $ip) { [pscustomobject]@{ T = ($a[0] + ': sem resposta (internet desligada?)'); S = 'aviso' }; continue }
        for ($i = 0; $i -lt $Vezes; $i++) {
            $ms = $null
            try {
                if ($a[1] -eq 'icmp') { $r = $ping.Send($ip, 1000); if ($r.Status -eq 'Success') { $ms = [double]$r.RoundtripTime } }
                else {
                    $c = New-Object System.Net.Sockets.TcpClient; $sw = [Diagnostics.Stopwatch]::StartNew()
                    $t = $c.ConnectAsync($ip, 443)
                    if ($t.Wait(1500) -and $c.Connected) { $ms = $sw.Elapsed.TotalMilliseconds }
                    $c.Close()
                }
            } catch { }
            if ($null -eq $ms) { $perdas++ } else { $tempos.Add($ms) }
            Start-Sleep -Milliseconds 100
        }
        if ($tempos.Count -eq 0) { [pscustomobject]@{ T = ($a[0] + ': sem resposta'); S = 'aviso' }; continue }
        $med = ($tempos | Measure-Object -Average).Average
        $jit = 0; for ($i = 1; $i -lt $tempos.Count; $i++) { $jit += [Math]::Abs($tempos[$i] - $tempos[$i - 1]) }; if ($tempos.Count -gt 1) { $jit = $jit / ($tempos.Count - 1) }
        $perda = [int](100 * $perdas / $Vezes)
        $ruim = ($perda -gt 0) -or ($jit -gt 15) -or ($med -gt $a[3] * 2)
        $t = '{0}: {1:N0} ms  ·  variação {2:N0} ms  ·  perda {3}%' -f $a[0], $med, $jit, $perda
        [pscustomobject]@{ T = $t; S = $(if ($ruim) { 'aviso' } else { 'ok' }) }
    }
    [pscustomobject]@{ T = 'Variação acima de 15 ms ou qualquer perda = jogue mais perto do roteador ou use cabo.'; S = 'info' }
}

# Limpa o cache de shaders (resolve travadinhas depois de atualizar driver ou jogo).
# O jogo recria sozinho; as primeiras partidas podem dar umas travadinhas enquanto isso.
function Clear-CacheShaders {
    $jogos = Get-ProcessosDeJogo
    $abertos = @([System.Diagnostics.Process]::GetProcesses() | Where-Object { $jogos.Contains($_.ProcessName) })
    if ($abertos.Count) { return @([pscustomobject]@{ T = 'Feche o jogo antes de limpar o cache de shaders.'; S = 'aviso' }) }
    $pastas = @(
        @('DirectX', (Join-Path $env:LOCALAPPDATA 'D3DSCache')),
        @('Intel', (Join-Path $env:LOCALAPPDATA 'Intel\ShaderCache')),
        @('NVIDIA', (Join-Path $env:LOCALAPPDATA 'NVIDIA\DXCache')),
        @('NVIDIA OpenGL', (Join-Path $env:LOCALAPPDATA 'NVIDIA\GLCache'))
    )
    $total = 0
    foreach ($p in $pastas) {
        if (-not (Test-Path -LiteralPath $p[1])) { continue }
        $antes = [double](Get-ChildItem -LiteralPath $p[1] -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
        Get-ChildItem -LiteralPath $p[1] -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
        $depois = [double](Get-ChildItem -LiteralPath $p[1] -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
        $mb = ($antes - $depois) / 1MB; $total += $mb
        [pscustomobject]@{ T = ('Cache {0}: {1:N0} MB apagados' -f $p[0], $mb); S = 'ok' }
    }
    if ($total -lt 1) { [pscustomobject]@{ T = 'O cache já estava limpo.'; S = 'info' } }
    [pscustomobject]@{ T = 'Nas primeiras partidas o jogo recria o cache (pode travar um pouco no começo).'; S = 'info' }
}

# Saude da bateria e do SSD (so le, nao muda nada)
function Get-SaudeBateriaSsd {
    $x = Join-Path $env:TEMP 'og-bateria.xml'
    try {
        & powercfg /batteryreport /xml /output $x 2>$null | Out-Null
        [xml]$b = Get-Content $x -Raw
        $bat = @($b.BatteryReport.Batteries.Battery)[0]
        $proj = [double]$bat.DesignCapacity; $cheia = [double]$bat.FullChargeCapacity
        if ($proj -gt 0) {
            $s = [int](100 * $cheia / $proj)
            $t = 'Bateria: {0}% da capacidade de fábrica ({1:N1} de {2:N1} Wh)' -f $s, ($cheia / 1000), ($proj / 1000)
            if ([int]$bat.CycleCount -gt 0) { $t += ('  ·  {0} ciclos' -f $bat.CycleCount) }
            [pscustomobject]@{ T = $t; S = $(if ($s -ge 80) { 'ok' } elseif ($s -ge 60) { 'info' } else { 'aviso' }) }
        }
    } catch { [pscustomobject]@{ T = 'Não consegui ler a bateria.'; S = 'aviso' } }
    finally { Remove-Item $x -Force -ErrorAction SilentlyContinue }
    $c = Get-Carga80
    if ($null -ne $c) { [pscustomobject]@{ T = $(if ($c) { 'Limite de carga 80%: ligado (a bateria dura mais)' } else { 'Limite de carga 80%: desligado' }); S = 'info' } }
    foreach ($d in @(Get-PhysicalDisk -ErrorAction SilentlyContinue)) {
        $rc = $null; try { $rc = $d | Get-StorageReliabilityCounter -ErrorAction Stop } catch { }
        $saude = switch ([string]$d.HealthStatus) { 'Healthy' { 'saudável' } 'Warning' { 'ATENÇÃO' } 'Unhealthy' { 'COM PROBLEMA' } default { [string]$d.HealthStatus } }
        $t = '{0}: {1}' -f $d.FriendlyName, $saude
        if ($rc) {
            if ($null -ne $rc.Wear) { $t += ('  ·  desgaste {0}%' -f $rc.Wear) }
            if ($rc.Temperature) { $t += ('  ·  {0} °C' -f $rc.Temperature) }
            if ($rc.PowerOnHours) { $t += ('  ·  {0:N0} h ligado' -f $rc.PowerOnHours) }
        }
        [pscustomobject]@{ T = $t; S = $(if ([string]$d.HealthStatus -eq 'Healthy') { 'ok' } else { 'aviso' }) }
    }
}
