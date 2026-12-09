# ============================================================
#  AJUSTES DO WINDOWS PARA JOGOS (sem perguntas; pode rodar
#  quantas vezes quiser: o valor original so e salvo na 1a vez
#  e tudo volta com "Restaurar tudo").
#  Junta o que era o "Otimizar o Windows" e os "Ajustes extras".
#  Dot-source depois do comum.ps1 e chame Invoke-AjustesWindows.
# ============================================================

function Invoke-AjustesWindows {
    $feitos = 0; $erros = 0

    # 1) Windows do usuario: Modo de Jogo, sem gravacao, mouse consistente, visual leve
    if ($MesmoUsuario) {
        $hkcu = @(
            @('HKCU:\Software\Microsoft\GameBar', 'AutoGameModeEnabled', 1),
            @('HKCU:\Software\Microsoft\GameBar', 'AllowAutoGameMode', 1),
            @('HKCU:\System\GameConfigStore', 'GameDVR_Enabled', 0),
            @('HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR', 'AppCaptureEnabled', 0),
            @('HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR', 'HistoricalCaptureEnabled', 0),
            @('HKCU:\Software\Microsoft\Multimedia\Audio', 'UserDuckingPreference', 3),
            @('HKCU:\Control Panel\Mouse', 'MouseSpeed', '0'),
            @('HKCU:\Control Panel\Mouse', 'MouseThreshold1', '0'),
            @('HKCU:\Control Panel\Mouse', 'MouseThreshold2', '0'),
            @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize', 'EnableTransparency', 0),
            @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced', 'TaskbarAnimations', 0),
            @('HKCU:\Control Panel\Desktop\WindowMetrics', 'MinAnimate', '0')
        )
        foreach ($r in $hkcu) {
            try {
                $tipo = if ($r[2] -is [string]) { 'String' } else { 'DWord' }
                $atual = $null; try { $atual = (Get-ItemProperty -Path $r[0] -Name $r[1] -ErrorAction Stop).($r[1]) } catch { }
                if ("$atual" -ne "$($r[2])") { Set-RegComBackup $r[0] $r[1] $r[2] $tipo }
                $feitos++
            } catch { $erros++ }
        }
        # "Otimizacoes para jogos em janela" do Windows 11
        try {
            $dxPath = 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences'; $dxNome = 'DirectXUserGlobalSettings'
            $antigo = ''; try { $antigo = [string](Get-ItemProperty -Path $dxPath -Name $dxNome -ErrorAction Stop).$dxNome } catch { }
            if ($antigo -notmatch 'SwapEffectUpgradeEnable=1') {
                $novo = if ($antigo -match 'SwapEffectUpgradeEnable=\d') { $antigo -replace 'SwapEffectUpgradeEnable=\d', 'SwapEffectUpgradeEnable=1' } else { ($antigo.TrimEnd(';') + ';SwapEffectUpgradeEnable=1;').TrimStart(';') }
                Set-RegComBackup $dxPath $dxNome $novo 'String'
            }
            $feitos++
        } catch { $erros++ }
    }

    # 2) Prioridade Alta fixa (o Windows aplica sozinho quando o jogo abre, mesmo sem o vigia)
    $ifeo = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options'
    $exes = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
    foreach ($v in $JogosConhecidos.Values) { foreach ($p in $v) { [void]$exes.Add($p) } }
    foreach ($j in (Get-JogosInstalados)) { if ($j.Processo) { [void]$exes.Add($j.Processo) } }
    foreach ($x in @('javaw', 'Minecraft.Windows')) { [void]$exes.Remove($x) }   # javaw = qualquer programa Java
    foreach ($e in $exes) {
        if ($e -match 'Launcher|Crash|Helper') { continue }
        try {
            $k = "$ifeo\$e.exe\PerfOptions"
            $atual = $null; try { $atual = (Get-ItemProperty -Path $k -Name 'CpuPriorityClass' -ErrorAction Stop).CpuPriorityClass } catch { }
            if ($atual -ne 3) { Set-RegComBackup $k 'CpuPriorityClass' 3 'DWord' }
            $feitos++
        } catch { $erros++ }
    }

    # 3) Agendador multimidia do Windows (MMCSS) com foco em jogos
    try {
        $sp = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'
        $vals = @(@($sp, 'SystemResponsiveness', 10, 'DWord'), @($sp, 'NetworkThrottlingIndex', [int]-1, 'DWord'),
                  @("$sp\Tasks\Games", 'GPU Priority', 8, 'DWord'), @("$sp\Tasks\Games", 'Priority', 6, 'DWord'),
                  @("$sp\Tasks\Games", 'Scheduling Category', 'High', 'String'), @("$sp\Tasks\Games", 'SFIO Priority', 'High', 'String'))
        foreach ($v in $vals) {
            $atual = $null; try { $atual = (Get-ItemProperty -Path $v[0] -Name $v[1] -ErrorAction Stop).($v[1]) } catch { }
            if ("$atual" -ne "$($v[2])") { Set-RegComBackup $v[0] $v[1] $v[2] $v[3] }
        }
        $feitos++
    } catch { $erros++ }

    # 4) Antivirus nao escaneia a pasta do Fortnite durante o jogo (o resto do PC continua protegido)
    try {
        $arqDef = Join-Path $PastaBackup 'defender-exclusoes.txt'
        $ja = @(); if (Test-Path $arqDef) { $ja = @(Get-Content $arqDef) }
        $pastasF = @(Get-JogosInstalados | Where-Object { $_.Nome -match '^Fortnite' -and $_.Pasta -and (Test-Path $_.Pasta) } | Select-Object -ExpandProperty Pasta -Unique)
        foreach ($p in $pastasF) {
            if ($ja -notcontains $p) { Add-MpPreference -ExclusionPath $p -ErrorAction Stop; Add-Content -Path $arqDef -Value $p -Encoding UTF8 }
        }
        $feitos++
    } catch { $erros++ }

    # 5) Teclado: desliga os ATALHOS de acessibilidade (Shift 5x, segurar Shift 8s, Num Lock 5s)
    #    que abrem janelas no meio do jogo. Os recursos continuam disponiveis nas Configuracoes.
    if ($MesmoUsuario) {
        foreach ($a in 'HKCU:\Control Panel\Accessibility\StickyKeys', 'HKCU:\Control Panel\Accessibility\Keyboard Response', 'HKCU:\Control Panel\Accessibility\ToggleKeys') {
            try {
                $f = 0; $tem = [int]::TryParse([string](Get-ItemProperty -Path $a -Name Flags -ErrorAction Stop).Flags, [ref]$f)
                if ($tem -and ($f -band 4)) { Set-RegComBackup $a 'Flags' ([string]($f - 4)) 'String' }
                $feitos++
            } catch { $erros++ }
        }
    }

    # 6) Wi-Fi com menos picos de ping (backup em wifi-original.txt; "Restaurar tudo" desfaz)
    #    roaming no minimo = menos varreduras em segundo plano; 5 GHz preferido;
    #    sem agrupar pacotes; sem economia de energia no radio.
    $wifiReiniciado = $false
    try {
        $wifi = Get-NetAdapter -Physical -ErrorAction Stop | Where-Object { $_.NdisPhysicalMedium -eq 9 -or $_.InterfaceDescription -match 'Wi-?Fi|Wireless' } | Select-Object -First 1
        if ($wifi) {
            $arqW = Join-Path $PastaBackup 'wifi-original.txt'
            $ja = @{}; if (Test-Path $arqW) { foreach ($l in Get-Content $arqW) { $ja[($l -split '\|')[0]] = $true } }
            $mudou = $false
            foreach ($d in @(@('RoamAggressiveness', '0'), @('RoamingPreferredBandType', '2'), @('*PacketCoalescing', '0'), @('MIMOPowerSaveMode', '3'))) {
                $p = Get-NetAdapterAdvancedProperty -Name $wifi.Name -RegistryKeyword $d[0] -ErrorAction SilentlyContinue | Select-Object -First 1
                if (-not $p -or @($p.ValidRegistryValues) -notcontains $d[1]) { continue }
                $atual = [string]($p.RegistryValue | Select-Object -First 1)
                if ($atual -ne $d[1]) {
                    if (-not $ja[$d[0]]) { Add-Content -Path $arqW -Value ($d[0] + '|' + $atual) -Encoding UTF8; $ja[$d[0]] = $true }
                    Set-NetAdapterAdvancedProperty -Name $wifi.Name -RegistryKeyword $d[0] -RegistryValue $d[1] -NoRestart -ErrorAction Stop
                    $mudou = $true
                }
            }
            # caixinha "Permitir que o computador desligue este dispositivo para economizar energia"
            $pw = Get-CimInstance -Namespace root/wmi -ClassName MSPower_DeviceEnable -ErrorAction SilentlyContinue | Where-Object { $_.InstanceName -like ($wifi.PnPDeviceID + '_*') } | Select-Object -First 1
            if ($pw -and $pw.Enable) {
                if (-not $ja['#Energia']) { Add-Content -Path $arqW -Value '#Energia|True' -Encoding UTF8 }
                Set-CimInstance -InputObject $pw -Property @{ Enable = $false } -ErrorAction Stop
                $mudou = $true
            }
            if ($mudou) {
                Restart-NetAdapter -Name $wifi.Name -ErrorAction Stop
                for ($i = 0; $i -lt 40; $i++) {
                    Start-Sleep -Seconds 1
                    try { if ((Get-NetIPConfiguration -InterfaceAlias $wifi.Name -ErrorAction Stop).IPv4DefaultGateway) { break } } catch { }
                }
                $wifiReiniciado = $true
            }
        }
        $feitos++
    } catch { $erros++ }

    return [pscustomobject]@{ Feitos = $feitos; Erros = $erros; WifiReiniciado = $wifiReiniciado }
}
