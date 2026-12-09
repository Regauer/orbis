param([string]$UsuarioOriginal = "")

# ============================================================
#  DIAGNOSTICO - somente leitura. NAO altera nada no sistema.
#  Gera relatorios\relatorio.txt na pasta do kit.
# ============================================================

$ErrorActionPreference = "Continue"
$PastaKit  = Split-Path -Parent $PSScriptRoot
$Relatorio = Join-Path $PastaKit "relatorios\relatorio.txt"; New-Item -ItemType Directory -Force -Path (Join-Path $PastaKit "relatorios") | Out-Null
$script:Linhas = New-Object System.Collections.Generic.List[string]

function Add-L([string]$t) {
    $script:Linhas.Add($t)
    Write-Host $t
}

function Sec([string]$t) {
    Add-L ""
    Add-L ("=" * 70)
    Add-L ("== " + $t)
    Add-L ("=" * 70)
}

function Run-Bloco([string]$titulo, [scriptblock]$bloco) {
    Sec $titulo
    try {
        $out = & $bloco 2>&1 | Out-String -Width 250
        foreach ($l in ($out -split "`r?`n")) {
            if ($l.Trim().Length -gt 0) { Add-L $l.TrimEnd() }
        }
    } catch {
        Add-L ("[ERRO] " + $_.Exception.Message)
    }
}

function Get-Reg([string]$path, [string]$name) {
    try {
        $v = (Get-ItemProperty -Path $path -Name $name -ErrorAction Stop).$name
        return ("{0} = {1}" -f $name, $v)
    } catch {
        return ("{0} = (nao definido)" -f $name)
    }
}

function Teste-Ping([string]$alvo, [int]$n) {
    $tempos = New-Object System.Collections.Generic.List[double]
    $perdas = 0
    $p = New-Object System.Net.NetworkInformation.Ping
    for ($i = 0; $i -lt $n; $i++) {
        try {
            $r = $p.Send($alvo, 1000)
            if ($r.Status -eq [System.Net.NetworkInformation.IPStatus]::Success) {
                $tempos.Add([double]$r.RoundtripTime)
            } else {
                $perdas++
            }
        } catch {
            $perdas++
        }
        Start-Sleep -Milliseconds 200
    }
    if ($tempos.Count -gt 0) {
        $m = $tempos | Measure-Object -Average -Minimum -Maximum
        $jit = 0.0
        for ($i = 1; $i -lt $tempos.Count; $i++) {
            $jit += [math]::Abs($tempos[$i] - $tempos[$i - 1])
        }
        if ($tempos.Count -gt 1) { $jit = $jit / ($tempos.Count - 1) }
        return ("{0,-30} min {1} ms | media {2:N1} ms | max {3} ms | jitter {4:N1} ms | perda {5}/{6}" -f $alvo, $m.Minimum, $m.Average, $m.Maximum, $jit, $perdas, $n)
    }
    return ("{0,-30} sem resposta ({1}/{2} perdidos)" -f $alvo, $perdas, $n)
}

# Usuario logado na tela x usuario do processo elevado (HKCU e AppData dependem disso)
$usuarioConsole = ""
try {
    $uc = (Get-CimInstance Win32_ComputerSystem -ErrorAction Stop).UserName
    if ($uc) { $usuarioConsole = ($uc -split '\\')[-1] }
} catch { }
$mesmoUsuario = ($usuarioConsole -eq "" -or $usuarioConsole -ieq $env:USERNAME)
$LocalApp   = $env:LOCALAPPDATA
$RoamingApp = $env:APPDATA
if (-not $mesmoUsuario) {
    $candidato = "C:\Users\" + $usuarioConsole + "\AppData\Local"
    if (Test-Path $candidato) {
        $LocalApp   = $candidato
        $RoamingApp = "C:\Users\" + $usuarioConsole + "\AppData\Roaming"
    }
}

try {
    Add-L "RELATORIO DE DIAGNOSTICO - Otimizador Fortnite (Claude)"
    Add-L ("Gerado em: " + (Get-Date -Format "yyyy-MM-dd HH:mm:ss"))
    Add-L "Este diagnostico NAO altera nada. Aguarde, leva de 1 a 3 minutos."

    Run-Bloco "1. SISTEMA" {
        $cs = Get-CimInstance Win32_ComputerSystem
        $bios = Get-CimInstance Win32_BIOS
        $os = Get-CimInstance Win32_OperatingSystem
        "Fabricante/Modelo : {0} {1}" -f $cs.Manufacturer, $cs.Model
        "BIOS              : {0} | data {1}" -f $bios.SMBIOSBIOSVersion, $bios.ReleaseDate
        "Windows           : {0} | build {1}" -f $os.Caption, $os.BuildNumber
        "Ultimo boot       : {0}" -f $os.LastBootUpTime
        "Usuario elevado   : {0} | Usuario na tela: {1}" -f $env:USERNAME, $usuarioConsole
    }

    Run-Bloco "2. PROCESSADOR" {
        Get-CimInstance Win32_Processor | ForEach-Object {
            "CPU: {0}" -f ([string]$_.Name).Trim()
            "Nucleos/Threads: {0}/{1} | Clock max: {2} MHz | Clock atual: {3} MHz | Carga: {4}%" -f $_.NumberOfCores, $_.NumberOfLogicalProcessors, $_.MaxClockSpeed, $_.CurrentClockSpeed, $_.LoadPercentage
            "VT-x ativo no firmware: {0}" -f $_.VirtualizationFirmwareEnabled
        }
        $pp = Get-CimInstance Win32_PerfFormattedData_Counters_ProcessorInformation -Filter "Name='_Total'" -ErrorAction SilentlyContinue
        if ($pp) { "Percentual de desempenho do processador agora: {0}%" -f $pp.PercentProcessorPerformance }
    }

    Run-Bloco "3. MEMORIA RAM (dual channel e o item mais importante para a integrada)" {
        $mods = @(Get-CimInstance Win32_PhysicalMemory)
        foreach ($m in $mods) {
            "Slot {0} | {1:N0} GB | {2} MHz (configurado {3} MHz) | {4} {5}" -f $m.DeviceLocator, ($m.Capacity / 1GB), $m.Speed, $m.ConfiguredClockSpeed, ([string]$m.Manufacturer).Trim(), ([string]$m.PartNumber).Trim()
        }
        if ($mods.Count -ge 2) {
            "RESULTADO: {0} pentes -> DUAL CHANNEL provavel (bom)." -f $mods.Count
        } else {
            "RESULTADO: 1 pente -> SINGLE CHANNEL. A integrada perde bastante FPS assim."
        }
        $os = Get-CimInstance Win32_OperatingSystem
        "RAM livre agora: {0:N1} GB de {1:N1} GB" -f ($os.FreePhysicalMemory / 1MB), ($os.TotalVisibleMemorySize / 1MB)
        Get-CimInstance Win32_PageFileUsage | ForEach-Object {
            "Arquivo de paginacao: {0} | alocado {1} MB | em uso {2} MB" -f $_.Name, $_.AllocatedBaseSize, $_.CurrentUsage
        }
    }

    Run-Bloco "4. VIDEO" {
        Get-CimInstance Win32_VideoController | ForEach-Object {
            "Placa: {0}" -f $_.Name
            "  Driver: {0} | Data: {1} | Status: {2}" -f $_.DriverVersion, $_.DriverDate, $_.Status
            "  Resolucao atual: {0}x{1} @ {2} Hz" -f $_.CurrentHorizontalResolution, $_.CurrentVerticalResolution, $_.CurrentRefreshRate
        }
        "--- Dispositivos de video no Gerenciador de Dispositivos ---"
        Get-PnpDevice -Class Display -ErrorAction SilentlyContinue | Select-Object Status, Problem, FriendlyName | Format-Table -AutoSize
        "--- Agendamento de GPU acelerado por hardware (2=ligado, 1=desligado) ---"
        Get-Reg 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'HwSchMode'
    }

    Run-Bloco "5. ENERGIA" {
        Add-Type -AssemblyName System.Windows.Forms
        $ps = [System.Windows.Forms.SystemInformation]::PowerStatus
        "Tomada: {0} | Bateria: {1}%" -f $ps.PowerLineStatus, [int]($ps.BatteryLifePercent * 100)
        "--- Plano ativo ---"
        & powercfg /getactivescheme
        "--- Planos existentes ---"
        & powercfg /list
    }

    Run-Bloco "6. SECURE BOOT + TPM + IOMMU (exigido so em torneio OFICIAL da Epic; partida personalizada normalmente nao exige)" {
        try {
            $sb = Confirm-SecureBootUEFI -ErrorAction Stop
            if ($sb) { "Secure Boot : ATIVADO (ok)" } else { "Secure Boot : DESATIVADO (so importa para torneio oficial da Epic)" }
        } catch {
            "Secure Boot : nao foi possivel verificar -> " + $_.Exception.Message
        }
        try {
            $t = Get-Tpm -ErrorAction Stop
            "TPM         : presente={0} | pronto={1} | habilitado={2}" -f $t.TpmPresent, $t.TpmReady, $t.TpmEnabled
        } catch {
            "TPM         : nao foi possivel verificar -> " + $_.Exception.Message
        }
        try {
            $tv = Get-CimInstance -Namespace 'root\cimv2\Security\MicrosoftTpm' -ClassName Win32_Tpm -ErrorAction Stop
            "TPM versao  : {0}" -f $tv.SpecVersion
        } catch {
            "TPM versao  : nao foi possivel ler"
        }
        try {
            $dg = Get-CimInstance -Namespace 'root\Microsoft\Windows\DeviceGuard' -ClassName Win32_DeviceGuard -ErrorAction Stop
            $props = @($dg.AvailableSecurityProperties)
            "DeviceGuard : propriedades disponiveis = {0}  (3 = protecao DMA / IOMMU)" -f ($props -join ',')
            if ($props -contains 3) {
                "IOMMU/VT-d  : DETECTADO (ok)"
            } else {
                "IOMMU/VT-d  : NAO detectado por este teste (ver linha 'DMA' abaixo e opcao VT-d na BIOS)"
            }
            "VBS status  : {0} (0=desligado, 1=configurado, 2=rodando) | servicos rodando: {1}" -f $dg.VirtualizationBasedSecurityStatus, (@($dg.SecurityServicesRunning) -join ',')
        } catch {
            "DeviceGuard : nao foi possivel ler -> " + $_.Exception.Message
        }
        "--- Linhas do msinfo32 (pode demorar ate 90s) ---"
        try {
            $tmp = Join-Path $env:TEMP 'msinfo_claude.txt'
            if (Test-Path $tmp) { Remove-Item $tmp -Force }
            $argumentos = '/report "{0}" /categories +SystemSummary' -f $tmp
            $proc = Start-Process -FilePath 'msinfo32.exe' -ArgumentList $argumentos -PassThru
            if (-not $proc.WaitForExit(90000)) {
                try { $proc.Kill() } catch { }
                "msinfo32 demorou demais; pulei esta parte."
            }
            if (Test-Path $tmp) {
                Get-Content $tmp | Select-String -Pattern 'DMA|Secure Boot|Inicializa..o Segura|Virtualiza' | ForEach-Object { $_.Line.Trim() }
                Remove-Item $tmp -Force -ErrorAction SilentlyContinue
            }
        } catch {
            "msinfo32: falhou -> " + $_.Exception.Message
        }
    }

    Run-Bloco "7. CONFIGURACOES DE JOGO DO WINDOWS" {
        "--- Modo de Jogo (1 = ligado) ---"
        Get-Reg 'HKCU:\Software\Microsoft\GameBar' 'AutoGameModeEnabled'
        Get-Reg 'HKCU:\Software\Microsoft\GameBar' 'AllowAutoGameMode'
        "--- Gravacao em segundo plano / Game DVR (0 = desligado) ---"
        Get-Reg 'HKCU:\System\GameConfigStore' 'GameDVR_Enabled'
        Get-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' 'AppCaptureEnabled'
        Get-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' 'HistoricalCaptureEnabled'
        "--- Mouse do Windows (MouseSpeed 1 = 'aprimorar precisao do ponteiro' ligado) ---"
        Get-Reg 'HKCU:\Control Panel\Mouse' 'MouseSpeed'
        Get-Reg 'HKCU:\Control Panel\Mouse' 'MouseSensitivity'
        "--- Windows abaixa o som do jogo durante chamadas? (3 = nao; nao definido = abaixa 80%) ---"
        Get-Reg 'HKCU:\Software\Microsoft\Multimedia\Audio' 'UserDuckingPreference'
        "--- Discord ---"
        $ds = Join-Path $RoamingApp 'discord\settings.json'
        if (Test-Path $ds) {
            $achou = @(Select-String -Path $ds -Pattern 'enableHardwareAcceleration' -ErrorAction SilentlyContinue)
            if ($achou.Count -gt 0) {
                $achou | ForEach-Object { "settings.json: " + $_.Line.Trim() }
            } else {
                "settings.json: enableHardwareAcceleration nao definido (= aceleracao de hardware LIGADA, padrao)"
            }
        } else {
            "settings.json do Discord nao encontrado."
        }
        $dp = @(Get-Process -Name 'Discord' -ErrorAction SilentlyContinue)
        if ($dp.Count -gt 0) {
            "Discord aberto: {0} processos, {1} MB de RAM" -f $dp.Count, [int](($dp | Measure-Object WorkingSet64 -Sum).Sum / 1MB)
        } else {
            "Discord fechado agora."
        }
    }

    Run-Bloco "8. REDE" {
        "--- Adaptadores conectados ---"
        Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' } | Select-Object Name, InterfaceDescription, LinkSpeed, MediaType | Format-Table -AutoSize
        "--- Wi-Fi (se estiver em uso) ---"
        & netsh wlan show interfaces
        "--- DNS ---"
        Get-DnsClientServerAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.ServerAddresses.Count -gt 0 } | Select-Object InterfaceAlias, ServerAddresses | Format-Table -AutoSize
        "--- Teste de ping (15 pacotes cada) ---"
        $gw = $null
        try {
            $rota = Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction Stop | Sort-Object RouteMetric | Select-Object -First 1
            if ($rota) { $gw = $rota.NextHop }
        } catch { }
        if ($gw) { Teste-Ping $gw 15 } else { "Gateway padrao nao encontrado." }
        Teste-Ping '1.1.1.1' 15
        Teste-Ping '8.8.8.8' 15
        "(o servidor abaixo e da Epic/Brasil e pode nao responder a ping; e normal)"
        Teste-Ping 'ping-br.ds.on.epicgames.com' 8
    }

    Run-Bloco "9. PROCESSOS QUE MAIS USAM MEMORIA (agrupados)" {
        Get-Process | Group-Object ProcessName | ForEach-Object {
            $ram = ($_.Group | Measure-Object WorkingSet64 -Sum -ErrorAction SilentlyContinue).Sum
            $cpu = 0
            foreach ($g in $_.Group) { if ($g.CPU) { $cpu += $g.CPU } }
            New-Object PSObject -Property @{ Processo = $_.Name; Qtde = $_.Count; RAM_MB = [int]($ram / 1MB); CPU_s = [int]$cpu }
        } | Sort-Object RAM_MB -Descending | Select-Object -First 30 Processo, Qtde, RAM_MB, CPU_s | Format-Table -AutoSize
    }

    Run-Bloco "10. PROGRAMAS QUE INICIAM COM O WINDOWS" {
        Get-CimInstance Win32_StartupCommand | Select-Object Name, Location, Command | Format-Table -AutoSize -Wrap
    }

    Run-Bloco "11. DISCO" {
        Get-PhysicalDisk -ErrorAction SilentlyContinue | Select-Object FriendlyName, MediaType, BusType, @{ n = 'Tamanho_GB'; e = { [int]($_.Size / 1GB) } }, HealthStatus | Format-Table -AutoSize
        Get-Volume -ErrorAction SilentlyContinue | Where-Object { $_.DriveLetter } | Select-Object DriveLetter, FileSystemLabel, @{ n = 'Livre_GB'; e = { [int]($_.SizeRemaining / 1GB) } }, @{ n = 'Total_GB'; e = { [int]($_.Size / 1GB) } } | Format-Table -AutoSize
    }

    Run-Bloco "12. FORTNITE" {
        $man = 'C:\ProgramData\Epic\EpicGamesLauncher\Data\Manifests'
        if (Test-Path $man) {
            Get-ChildItem $man -Filter *.item -ErrorAction SilentlyContinue | ForEach-Object {
                try {
                    $j = Get-Content $_.FullName -Raw | ConvertFrom-Json
                    "Instalado: {0} -> {1}" -f $j.DisplayName, $j.InstallLocation
                } catch { }
            }
        } else {
            "Pasta de manifests da Epic nao encontrada."
        }
        $ini = Join-Path $LocalApp 'FortniteGame\Saved\Config\WindowsClient\GameUserSettings.ini'
        if (Test-Path $ini) {
            $item = Get-Item $ini
            "Config: {0}" -f $ini
            "Somente leitura: {0} | Modificado em: {1}" -f $item.IsReadOnly, $item.LastWriteTime
            Select-String -Path $ini -Pattern '^(FullscreenMode|ResolutionSize[XY]|FrameRateLimit|FrontendFrameRateLimit|bUseVSync|bUseDynamicResolution|PreferredFeatureLevel|PreferredRHI|sg\.ResolutionQuality|NeverUpscaledResolutionQuality|DesiredScreen(Width|Height)|bShowFPS|LowInputLatencyModeIsEnabled|bDisableMouseAcceleration|FortAntiAliasingMethod)=' | ForEach-Object { "  " + $_.Line }
        } else {
            "GameUserSettings.ini nao encontrado em {0}" -f $ini
        }
        $fn = Get-Process -Name 'Fortnite*' -ErrorAction SilentlyContinue
        if ($fn) { "Fortnite esta ABERTO agora." } else { "Fortnite esta fechado agora." }
    }

    Run-Bloco "13. SERVICOS E SOFTWARES RELEVANTES" {
        Get-Service -ErrorAction SilentlyContinue | Where-Object { ($_.Name + ' ' + $_.DisplayName) -match 'Killer|Acer|Nitro|Predator|Xbox|SysMain|wuauserv|WSearch|DiagTrack|Intel\(R\) Graphics|igfx' } | Select-Object Status, StartType, Name, DisplayName | Format-Table -AutoSize
        "--- Apps Acer/Nitro/Intel instalados ---"
        try {
            Get-AppxPackage -AllUsers -ErrorAction Stop | Where-Object { $_.Name -match 'Nitro|Acer|Predator|IntelGraphics|Killer' } | Select-Object Name, Version | Format-Table -AutoSize
        } catch {
            "Nao foi possivel listar apps da loja."
        }
    }

    Run-Bloco "14. TEMPERATURA (nem todo notebook informa por aqui)" {
        try {
            Get-CimInstance -Namespace 'root\wmi' -ClassName MSAcpi_ThermalZoneTemperature -ErrorAction Stop | ForEach-Object {
                "Zona termica: {0:N1} C" -f (($_.CurrentTemperature / 10) - 273.15)
            }
        } catch {
            "Sensor nao disponivel por WMI (normal). Use o NitroSense para ver a temperatura."
        }
    }

    Sec "FIM"
    Add-L "Diagnostico concluido."
}
finally {
    try {
        $enc = New-Object System.Text.UTF8Encoding($true)
        [System.IO.File]::WriteAllLines($Relatorio, $script:Linhas, $enc)
        Write-Host ""
        Write-Host ("Relatório salvo em: " + $Relatorio) -ForegroundColor Green
        Write-Host "Agora volte ao chat do Claude e escreva: rodei o diagnóstico" -ForegroundColor Green
    } catch {
        Write-Host ("Não consegui salvar o relatório: " + $_.Exception.Message) -ForegroundColor Red
    }
}
