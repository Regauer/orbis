# Funções e caminhos usados por todos os scripts
# Orbis - Copyright (C) 2026 Nícolas Regauer de Souza. Todos os direitos reservados (veja LICENSE)

$ErrorActionPreference = "Continue"
$PastaKit    = Split-Path -Parent $PSScriptRoot
$PastaBackup = Join-Path $PastaKit "backup"
$PastaRel    = Join-Path $PastaKit "relatorios"
$ArqLog      = Join-Path $PastaRel "log-otimizacao.txt"
New-Item -ItemType Directory -Force -Path $PastaRel | Out-Null

$ArqPlanoOriginal = Join-Path $PastaBackup "plano-energia-original.txt"
$ArqFechados      = Join-Path $PastaBackup "fechados.txt"
$ArqPlanoKit      = Join-Path $PastaBackup "plano-kit.txt"
$ArqPlanoAntigo   = Join-Path $PastaBackup "plano-fortnite.txt"
$ArqRegistro      = Join-Path $PastaBackup "registro-original.txt"
$ArqIniOriginal   = Join-Path $PastaBackup "GameUserSettings.ini.original"
$ArqInicializacao = Join-Path $PastaBackup "inicializacao-desligada.txt"

. (Join-Path $PSScriptRoot 'listas.ps1')
$RxGuid = '([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})'

function Log([string]$t, [string]$cor = "Gray") {
    Write-Host $t -ForegroundColor $cor
    try { Add-Content -Path $ArqLog -Value $t -Encoding UTF8 } catch { }
}

function Titulo([string]$t) {
    Write-Host ""
    Write-Host $t -ForegroundColor Cyan
}

function Confirmar([string]$pergunta) {
    if ($global:KitAuto) { return $true }
    $r = Read-Host ($pergunta + " (S = sim / Enter = nao)")
    return ($r -match '^\s*[sS]')
}

# Usuario logado na tela x usuario do processo elevado
$script:UsuarioConsole = ""
try {
    $uc = (Get-CimInstance Win32_ComputerSystem -ErrorAction Stop).UserName
    if ($uc) { $script:UsuarioConsole = ($uc -split '\\')[-1] }
} catch { }
$MesmoUsuario = ($script:UsuarioConsole -eq "" -or $script:UsuarioConsole -ieq $env:USERNAME)
$LocalApp   = $env:LOCALAPPDATA
$RoamingApp = $env:APPDATA
if (-not $MesmoUsuario) {
    $candidato = "C:\Users\" + $script:UsuarioConsole + "\AppData\Local"
    if (Test-Path $candidato) {
        $LocalApp   = $candidato
        $RoamingApp = "C:\Users\" + $script:UsuarioConsole + "\AppData\Roaming"
    }
}

# GUID do plano de energia criado pelo kit. Migra o arquivo da versao antiga
function Get-PlanoKit {
    if (-not (Test-Path $ArqPlanoKit) -and (Test-Path $ArqPlanoAntigo)) {
        try { Copy-Item $ArqPlanoAntigo $ArqPlanoKit -Force } catch { }
    }
    if (-not (Test-Path $ArqPlanoKit)) { return $null }
    $g = (Get-Content $ArqPlanoKit -Raw).Trim()
    if ($g -eq "") { return $null }
    $lista = (& powercfg /list) -join ' '
    if ($lista -match [regex]::Escape($g)) { return $g }
    return $null
}

# Acer
$script:AcerWmi = $null
function Get-AcerWmi {
    if ($null -eq $script:AcerWmi) {
        try { $script:AcerWmi = Get-CimInstance -Namespace root/WMI -ClassName AcerGamingFunction -ErrorAction Stop } catch { $script:AcerWmi = $false }
    }
    return $script:AcerWmi
}
function Invoke-AcerGet([string]$metodo, [uint32]$entrada) {
    $a = Get-AcerWmi; if (-not $a) { return $null }
    try { return [uint64](Invoke-CimMethod -InputObject $a -MethodName $metodo -Arguments @{ gmInput = $entrada } -ErrorAction Stop).gmOutput } catch { return $null }
}
function Invoke-AcerSet([string]$metodo, [uint64]$entrada) {
    $a = Get-AcerWmi; if (-not $a) { return $false }
    try { [void](Invoke-CimMethod -InputObject $a -MethodName $metodo -Arguments @{ gmInput = $entrada } -ErrorAction Stop); return $true } catch { return $false }
}
function Set-AcerModo([ValidateSet('DESEMPENHO', 'EQUILIBRADO')][string]$Modo) {
    $v = if ($Modo -eq 'DESEMPENHO') { 0x040B } else { 0x010B }
    [void](Invoke-AcerSet 'SetGamingMiscSetting' $v)
    $l = Invoke-AcerGet 'GetGamingMiscSetting' 0x0B
    return ($null -ne $l -and (($l -shr 8) -band 0xFF) -eq ($v -shr 8))
}
# nivel fixo nas duas ventoinhas; 1 = processador, 4 = placa de video
function Set-AcerVentoinhaNivel([ValidateRange(50, 100)][int]$Pct) {
    if (-not (Invoke-AcerSet 'SetGamingFanBehavior' 0xC30009)) { return $false }
    $ok = (Invoke-AcerSet 'SetGamingFanSpeed' (($Pct -shl 8) -bor 1)) -and (Invoke-AcerSet 'SetGamingFanSpeed' (($Pct -shl 8) -bor 4))
    if ($ok) { try { Set-Content (Join-Path $PastaBackup 'ventoinha-nivel.txt') $Pct -Encoding ASCII } catch { } }
    return $ok
}
function Set-AcerVentoinhas([ValidateSet('MAX', 'AUTO')][string]$Modo) {
    $v = if ($Modo -eq 'MAX') { 0x820009 } else { 0x410009 }
    [void](Invoke-AcerSet 'SetGamingFanBehavior' $v)
    $l = Invoke-AcerGet 'GetGamingFanBehavior' 0x9
    return ($null -ne $l -and (($l -shr 8) -band 0x3) -eq $(if ($Modo -eq 'MAX') { 2 } else { 1 }))
}
# Le sensores reais da Acer
function Get-AcerStatus {
    if (-not (Get-AcerWmi)) { return $null }
    $t = Invoke-AcerGet 'GetGamingSysInfo' 0x0101
    $f1 = Invoke-AcerGet 'GetGamingSysInfo' 0x0201
    $f2 = Invoke-AcerGet 'GetGamingSysInfo' 0x0601
    $m = Invoke-AcerGet 'GetGamingMiscSetting' 0x0B
    $v = Invoke-AcerGet 'GetGamingFanBehavior' 0x9
    $modo = $null
    if ($null -ne $m -and ($m -band 0xFF) -eq 0) { $modo = switch (($m -shr 8) -band 0xFF) { 0 { 'Silencioso' } 1 { 'Equilibrado' } 4 { 'Desempenho' } 5 { 'Turbo' } 6 { 'Eco' } default { '?' } } }
    $vent = $null
    if ($null -ne $v -and ($v -band 0xFF) -eq 0) { $vent = switch ((($v -shr 8) -band 0x3)) { 2 { 'Maximo' } 3 { 'Personalizado' } default { 'Auto' } } }
    $ok = { param($x) ($null -ne $x -and ($x -band 0xFF) -eq 0) }
    return [pscustomobject]@{
        TempCPU   = $(if (& $ok $t) { [int](($t -shr 8) -band 0xFFFF) } else { $null })
        RpmCPU    = $(if (& $ok $f1) { [int](($f1 -shr 8) -band 0xFFFF) } else { $null })
        RpmGPU    = $(if (& $ok $f2) { [int](($f2 -shr 8) -band 0xFFFF) } else { $null })
        Modo      = $modo
        Ventoinha = $vent
    }
}

# Grava um valor no registro guardando o valor antigo para o Restaurar
function Set-RegComBackup([string]$Path, [string]$Nome, $Valor, [ValidateSet('DWord', 'String')][string]$Tipo = 'DWord') {
    New-Item -ItemType Directory -Force -Path $PastaBackup | Out-Null
    $jaSalvos = ""; if (Test-Path $ArqRegistro) { $jaSalvos = Get-Content $ArqRegistro -Raw }
    $marca = "{0}|{1}|" -f $Path, $Nome
    if (-not ([string]$jaSalvos).Contains($marca)) {
        $existia = $false; $antigo = ''
        try { $antigo = (Get-ItemProperty -Path $Path -Name $Nome -ErrorAction Stop).$Nome; $existia = $true } catch { }
        Add-Content -Path $ArqRegistro -Value ("{0}|{1}|{2}|{3}|{4}" -f $Path, $Nome, $existia, $antigo, $Tipo) -Encoding ASCII
    }
    if (-not (Test-Path $Path)) { New-Item -Path $Path -Force | Out-Null }
    New-ItemProperty -Path $Path -Name $Nome -Value $Valor -PropertyType $Tipo -Force | Out-Null
}

# Cria o plano do kit se nao existir. Retorna o GUID ou $null
function New-PlanoKit {
    New-Item -ItemType Directory -Force -Path $PastaBackup | Out-Null
    $planoAtual = Get-PlanoAtivo
    $planoKit = Get-PlanoKit
    if (-not (Test-Path $ArqPlanoOriginal) -and $planoAtual -and $planoAtual -ne $planoKit) {
        Set-Content -Path $ArqPlanoOriginal -Value $planoAtual -Encoding ASCII
    }
    if ($planoKit) { return $planoKit }
    $novo = [guid]::NewGuid().ToString()
    & powercfg -duplicatescheme '381b4222-f694-41f0-9685-ff5bb260df2e' $novo 2>$null | Out-Null
    $lista = (& powercfg /list) -join ' '
    if ($lista -notmatch [regex]::Escape($novo) -and $planoAtual) {
        & powercfg -duplicatescheme $planoAtual $novo 2>$null | Out-Null
        $lista = (& powercfg /list) -join ' '
    }
    if ($lista -match [regex]::Escape($novo)) {
        Set-Content -Path $ArqPlanoKit -Value $novo -Encoding ASCII
        return $novo
    }
    return $null
}

# Aplica um perfil no plano do kit e ativa
function Set-PerfilEnergia([ValidateSet('DESEMPENHO', 'FRESCO')][string]$Perfil, [switch]$Silencioso) {
    $plano = New-PlanoKit
    if (-not $plano) { Log "    Nao consegui criar o plano de energia." "Yellow"; return $false }
    & powercfg -changename $plano "Otimizador Gamer" "Criado pelo Otimizador Gamer. Removido pela opcao Restaurar." | Out-Null
    $cpu = '54533251-82be-4824-96c1-47b60b740d00'
    $fresco = ($Perfil -eq 'FRESCO')
    if ($fresco) { $boost = '0'; $epp = '50' } else { $boost = '2'; $epp = '20' }
    # Estado minimo 5%: a CPU descansa entre quadros, esquenta menos e
    $ajustes = @(
        @($cpu, '893dee8e-2bef-41e0-89c6-b55d0929964c', '5', 'CPU: estado minimo 5%'),
        @($cpu, 'bc5038f7-23e0-4960-96da-33abaf5935ec', '100', 'CPU: estado maximo 100%'),
        @($cpu, 'be337238-0d82-4146-a960-4f3749d470c7', $boost, $(if ($fresco) { 'CPU: turbo DESLIGADO' } else { 'CPU: turbo agressivo' })),
        @($cpu, '36687f9e-e3a5-4dbf-b1dc-15eb381c6863', $epp, ('CPU: preferencia de energia ' + $epp)),
        @($cpu, '0cc5b647-c1df-4637-891a-dec35c318583', '100', 'CPU: sem estacionamento de nucleos'),
        @($cpu, '94d3a615-a899-4ac5-ae2b-e4d8f634367f', '1', 'CPU: ventoinha antes de reduzir a velocidade'),
        @('2a737441-1930-4402-8d77-b2bebba308a3', '48e6b7a6-50f5-4782-a5d4-53bb8f07e226', '0', 'USB: sem suspensao (mouse/teclado)'),
        @('501a4d13-42af-4429-9fd1-a8218c268e20', 'ee12f906-d277-404b-b6da-e5fa1a576df5', '0', 'PCI Express: sem economia de link'),
        @('19cbb8fa-5279-450e-9fac-8a3d5fedd0c1', '12bbebe6-58d6-4636-95bb-3217ef867c1a', '0', 'Wi-Fi: desempenho maximo'),
        @('44f3beca-a7c0-460e-9df2-bb8b99e0cba6', '3619c3f2-afb2-4afc-b0e9-e7fef372de36', '2', 'Intel Graphics: desempenho maximo')
    )
    foreach ($a in $ajustes) {
        & powercfg -setacvalueindex $plano $a[0] $a[1] $a[2] 2>$null | Out-Null
        if (-not $Silencioso) {
            if ($LASTEXITCODE -eq 0) { Log ("    OK   " + $a[3]) "Green" } else { Log ("    --   " + $a[3] + " (nao existe neste PC)") "DarkGray" }
        }
    }
    & powercfg -setactive $plano | Out-Null
    if ($LASTEXITCODE -ne 0) { return $false }
    try { Set-Content -Path (Join-Path $PastaBackup 'perfil-atual.txt') -Value $Perfil -Encoding ASCII } catch { }
    # NitroSense: Desempenho = modo Desempenho + ventoinhas no maximo
    if (Get-AcerWmi) {
        [void](Set-AcerModo $(if ($fresco) { 'EQUILIBRADO' } else { 'DESEMPENHO' }))
        [void](Set-AcerVentoinhas $(if ($fresco) { 'AUTO' } else { 'MAX' }))
    } else { [void](Set-RefrigeracaoJogo (-not $fresco)) }
    return $true
}

# Volta para o plano normal do Windows
function Set-PlanoNormal {
    if (Get-AcerWmi) { [void](Set-AcerModo EQUILIBRADO); [void](Set-AcerVentoinhas AUTO) } else { [void](Set-RefrigeracaoJogo $false) }
    if (Test-Path $ArqPlanoOriginal) {
        $o = (Get-Content $ArqPlanoOriginal -Raw).Trim()
        if ($o) { & powercfg -setactive $o 2>$null | Out-Null; if ($LASTEXITCODE -eq 0) { return $true } }
    }
    & powercfg -setactive '381b4222-f694-41f0-9685-ff5bb260df2e' 2>$null | Out-Null
    return ($LASTEXITCODE -eq 0)
}

function Get-PerfilAtual {
    $kit = Get-PlanoKit
    if ($kit -and (Get-PlanoAtivo) -eq $kit) {
        $f = Join-Path $PastaBackup 'perfil-atual.txt'
        if (Test-Path $f) { return (Get-Content $f -Raw).Trim() }
        return 'DESEMPENHO'
    }
    return 'NORMAL'
}

function Get-PlanoAtivo {
    $s = (& powercfg /getactivescheme) -join ' '
    if ($s -match $RxGuid) { return $Matches[1] }
    return $null
}

# Temperatura das zonas termicas ACPI em Celsius
function Get-TempZonas {
    $r = @()
    try {
        $z = Get-CimInstance Win32_PerfFormattedData_Counters_ThermalZoneInformation -ErrorAction Stop
        foreach ($i in $z) {
            $k = [double]$i.HighPrecisionTemperature / 10
            if ($k -le 0) { $k = [double]$i.Temperature }
            if ($k -gt 200) { $r += [math]::Round($k - 273.15, 1) }
        }
    } catch { }
    return $r
}

# Lista de jogos conhecidos: nome amigavel -> processo
$JogosConhecidos = [ordered]@{
    'Fortnite'          = @('FortniteClient-Win64-Shipping')
    'Counter-Strike 2'  = @('cs2')
    'VALORANT'          = @('VALORANT-Win64-Shipping')
    'Roblox'            = @('RobloxPlayerBeta')
    'Bloons TD 6'       = @('BloonsTD6')
    'League of Legends' = @('League of Legends')
    'Minecraft'         = @('javaw', 'Minecraft.Windows')
    'Rocket League'     = @('RocketLeague')
    'GTA V'             = @('GTA5', 'GTA5_Enhanced')
}

# Le os jogos instalados na Epic e na Steam, sem alterar nada
function Get-JogosInstalados {
    $lista = New-Object System.Collections.Generic.List[object]
    # Epic
    $man = 'C:\ProgramData\Epic\EpicGamesLauncher\Data\Manifests'
    if (Test-Path $man) {
        foreach ($f in (Get-ChildItem $man -Filter *.item -ErrorAction SilentlyContinue)) {
            try {
                $j = Get-Content $f.FullName -Raw | ConvertFrom-Json
                if ($j.bIsApplication -eq $false) { continue }
                $exe = ""
                if ($j.LaunchExecutable) { $exe = [IO.Path]::GetFileNameWithoutExtension($j.LaunchExecutable) }
                $lista.Add([pscustomobject]@{ Loja = 'Epic'; Nome = $j.DisplayName; Pasta = $j.InstallLocation; Processo = $exe })
            } catch { }
        }
    }
    # Steam
    $steam = $null
    try { $steam = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction Stop).SteamPath } catch { }
    if ($steam) {
        $steam = $steam -replace '/', '\'
        $bibliotecas = @($steam)
        $vdf = Join-Path $steam 'steamapps\libraryfolders.vdf'
        if (Test-Path $vdf) {
            foreach ($m in [regex]::Matches((Get-Content $vdf -Raw), '"path"\s+"([^"]+)"')) {
                $bibliotecas += ($m.Groups[1].Value -replace '\\\\', '\')
            }
        }
        $bibliotecas = $bibliotecas | ForEach-Object { $_.TrimEnd('\') } | Sort-Object -Unique
        foreach ($b in $bibliotecas) {
            $apps = Join-Path $b 'steamapps'
            foreach ($acf in (Get-ChildItem $apps -Filter 'appmanifest_*.acf' -ErrorAction SilentlyContinue)) {
                $t = Get-Content $acf.FullName -Raw
                $n = [regex]::Match($t, '"name"\s+"([^"]+)"').Groups[1].Value
                $d = [regex]::Match($t, '"installdir"\s+"([^"]+)"').Groups[1].Value
                if ($n -and $n -notmatch 'Steamworks|Redistributable|Proton|Steam Linux|Wallpaper Engine') {
                    $lista.Add([pscustomobject]@{ Loja = 'Steam'; Nome = $n; Pasta = (Join-Path $apps ('common\' + $d)); Processo = '' })
                }
            }
        }
    }
    # Riot / Roblox
    if (Test-Path 'C:\Riot Games\VALORANT') { $lista.Add([pscustomobject]@{ Loja = 'Riot'; Nome = 'VALORANT'; Pasta = 'C:\Riot Games\VALORANT'; Processo = 'VALORANT-Win64-Shipping' }) }
    if (Test-Path 'C:\Riot Games\League of Legends') { $lista.Add([pscustomobject]@{ Loja = 'Riot'; Nome = 'League of Legends'; Pasta = 'C:\Riot Games\League of Legends'; Processo = 'League of Legends' }) }
    if ((Test-Path (Join-Path $LocalApp 'Roblox\Versions')) -or (Test-Path 'C:\Program Files\Roblox')) {
        $lista.Add([pscustomobject]@{ Loja = 'Roblox'; Nome = 'Roblox'; Pasta = ''; Processo = 'RobloxPlayerBeta' })
    }
    return $lista
}

# Todos os nomes de processo de jogo que o kit reconhece
function Get-ProcessosDeJogo {
    $n = New-Object System.Collections.Generic.HashSet[string]([StringComparer]::OrdinalIgnoreCase)
    foreach ($v in $JogosConhecidos.Values) { foreach ($p in $v) { [void]$n.Add($p) } }
    foreach ($j in (Get-JogosInstalados)) { if ($j.Processo) { [void]$n.Add($j.Processo) } }
    # launchers/ferramentas que NAO sao jogo
    foreach ($x in @('EpicGamesLauncher', 'EpicWebHelper', 'steam', 'RiotClientServices', 'UnrealCEFSubProcess', 'CrashReportClient')) { [void]$n.Remove($x) }
    return , $n
}

# "Modo leve" para programas que ficam abertos junto com o jogo
function Initialize-Leveza {
    if ('Leveza' -as [type]) { return $true }
    try {
        Add-Type -ErrorAction Stop -TypeDefinition @'
using System; using System.Runtime.InteropServices;
public static class Leveza {
    [StructLayout(LayoutKind.Sequential)] struct PPTS { public uint Version; public uint ControlMask; public uint StateMask; }
    [DllImport("kernel32.dll", SetLastError = true)] static extern bool SetProcessInformation(IntPtr h, int cls, ref PPTS info, int size);
    [DllImport("psapi.dll", SetLastError = true)] static extern bool EmptyWorkingSet(IntPtr h);
    // ProcessPowerThrottling = 4 ; EXECUTION_SPEED = 1. on=false devolve a decisao ao Windows.
    public static bool Eco(IntPtr h, bool on) {
        PPTS s = new PPTS(); s.Version = 1; s.ControlMask = on ? 1u : 0u; s.StateMask = on ? 1u : 0u;
        return SetProcessInformation(h, 4, ref s, Marshal.SizeOf(typeof(PPTS)));
    }
    public static bool Aparar(IntPtr h) { return EmptyWorkingSet(h); }
}
'@
        return $true
    } catch { return $false }
}

function Set-ProcessoLeve([System.Diagnostics.Process]$Proc, [bool]$Leve) {
    if (-not (Initialize-Leveza)) { return $false }
    try {
        if ($Leve) {
            $Proc.PriorityClass = 'BelowNormal'
            [void][Leveza]::Eco($Proc.Handle, $true)
            [void][Leveza]::Aparar($Proc.Handle)
        } else {
            if ($Proc.PriorityClass -eq 'BelowNormal') { $Proc.PriorityClass = 'Normal' }
            [void][Leveza]::Eco($Proc.Handle, $false)
        }
        return $true
    } catch { return $false }
}

function Get-RamLivreGB { try { return (Get-CimInstance Win32_OperatingSystem -Property FreePhysicalMemory).FreePhysicalMemory / 1MB } catch { return $null } }
# Fecha e CONFERE: devolve quem saiu mesmo e quem continua (ou voltou sozinho)
function Stop-Programas($Procs, [string[]]$Gentis = @()) {
    $Procs = @($Procs | Where-Object { $_ }); $nomes = @($Procs | ForEach-Object { $_.ProcessName } | Select-Object -Unique)
    if (-not $nomes.Count) { return [pscustomobject]@{ Fechados = @(); Ficaram = @(); Processos = @() } }
    foreach ($p in $Procs) {
        if ($Gentis -contains $p.ProcessName) { try { [void]$p.CloseMainWindow() } catch { } }
        else { try { Stop-Process -Id $p.Id -Force -ErrorAction Stop } catch { } }
    }
    for ($i = 0; $i -lt 8; $i++) { Start-Sleep -Milliseconds 500; if ($i -ge 2 -and -not (Get-Process -Name $nomes -ErrorAction SilentlyContinue)) { break } }
    $vivos = @(Get-Process -Name $nomes -ErrorAction SilentlyContinue | ForEach-Object { $_.ProcessName } | Select-Object -Unique)
    $bonito = { param($l) @($l | ForEach-Object { if ($NomesApps.ContainsKey($_)) { $NomesApps[$_] } else { $_ } } | Select-Object -Unique) }
    $fic = @(& $bonito $vivos)
    return [pscustomobject]@{ Fechados = @(& $bonito $nomes | Where-Object { $fic -notcontains $_ }); Ficaram = $fic; Processos = @($nomes | Where-Object { $vivos -notcontains $_ }) }
}

# Programas que abrem com o Windows
$ChaveRunUsuario   = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$ChaveAprovUsuario = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'
$RxInicioProtegido = 'SecurityHealth|Defender|Vanguard|vgtray|Rtk|Realtek|Synaptics|Elan|NitroSense|Acer|Intel|Killer|OneDrive|Updater|Update'
function Get-ItensInicializacao {
    $r = @()
    try {
        foreach ($nome in @((Get-Item -Path $ChaveRunUsuario -ErrorAction Stop).Property)) {
            if (-not $nome -or $nome -match $RxInicioProtegido) { continue }
            $ligado = $true
            try { $b = (Get-ItemProperty -Path $ChaveAprovUsuario -Name $nome -ErrorAction Stop).$nome; if ($b -and ($b[0] % 2) -eq 1) { $ligado = $false } } catch { }
            $exe = $null
            try {
                $cmd = [Environment]::ExpandEnvironmentVariables([string](Get-ItemProperty -Path $ChaveRunUsuario -Name $nome -ErrorAction Stop).$nome).Trim()
                if ($cmd -match '^"([^"]+)"') { $exe = $Matches[1] } elseif ($cmd -match '^(.+?\.exe)\b') { $exe = $Matches[1] }
                # Discord/Teams etc. iniciam por Update.exe
                if ($exe -and $cmd -match '--processStart\s+"?([^"\s]+\.exe)') {
                    $real = Get-ChildItem -Path (Split-Path $exe) -Filter $Matches[1] -Recurse -Depth 1 -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
                    if ($real) { $exe = $real.FullName }
                }
            } catch { }
            $r += [pscustomobject]@{ Nome = $nome; Ligado = $ligado; Caminho = $exe }
        }
    } catch { }
    return $r
}
function Set-ItemInicializacao([string]$Nome, [bool]$Ligar) {
    try {
        New-Item -ItemType Directory -Force -Path $PastaBackup | Out-Null
        if (-not (Test-Path $ChaveAprovUsuario)) { New-Item -Path $ChaveAprovUsuario -Force | Out-Null }
        $ja = ''; if (Test-Path $ArqInicializacao) { $ja = Get-Content $ArqInicializacao -Raw }
        if (-not ([string]$ja).Contains($Nome + '|')) {
            $antes = $null; try { $antes = (Get-ItemProperty -Path $ChaveAprovUsuario -Name $Nome -ErrorAction Stop).$Nome } catch { }
            $hex = if ($antes) { ($antes | ForEach-Object { $_.ToString('X2') }) -join '' } else { '' }
            Add-Content -Path $ArqInicializacao -Value ("{0}|{1}" -f $Nome, $hex) -Encoding UTF8
        }
        $bytes = [byte[]](0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)
        if ($Ligar) { $bytes[0] = 2 } else { $bytes[0] = 3; [BitConverter]::GetBytes((Get-Date).ToFileTime()).CopyTo($bytes, 4) }
        New-ItemProperty -Path $ChaveAprovUsuario -Name $Nome -Value $bytes -PropertyType Binary -Force | Out-Null
        return $true
    } catch { return $false }
}

# Vigia
$ArqVigia = Join-Path $PastaBackup 'vigia.json'
function Get-VigiaEstado {
    if (-not (Test-Path $ArqVigia)) { return $null }
    try { $e = Get-Content $ArqVigia -Raw | ConvertFrom-Json } catch { return $null }
    $vivo = $false
    if ($e.Pid) { $p = Get-Process -Id $e.Pid -ErrorAction SilentlyContinue; $vivo = ($p -and $p.ProcessName -eq 'powershell') }
    $e | Add-Member -NotePropertyName Vivo -NotePropertyValue ($vivo -and $e.Ativo) -Force
    return $e
}
# Para o vigia. -Restaurar = volta ventoinhas ao automatico e o Spotify ao normal
function Stop-Vigia([switch]$Restaurar) {
    $e = Get-VigiaEstado
    if ($e -and $e.Vivo) { try { Stop-Process -Id $e.Pid -Force -ErrorAction Stop } catch { } }
    if ($e -and $e.Ativo) {
        try { $e.Ativo = $false; $e | Select-Object * -ExcludeProperty Vivo | ConvertTo-Json | Set-Content $ArqVigia -Encoding UTF8 } catch { }
    }
    if ($Restaurar) {
        Reset-DepoisDoJogo
        [void](Set-SpotifyLeve $false)
    }
}
# Marca de "PC preparado para jogo": se o PC desligar no meio, o Orbis desfaz ao ligar
$ArqJogoAtivo = Join-Path $PastaBackup 'preparado-para-jogo.txt'
function Set-MarcaJogo([bool]$VoltarNormal) {
    try { New-Item -ItemType Directory -Force -Path $PastaBackup | Out-Null; Set-Content $ArqJogoAtivo ('VoltarNormal=' + [int]$VoltarNormal + '; ' + (Get-Date).ToString('o')) -Encoding ASCII } catch { }
}
# Depois do jogo: ventoinhas no automatico e modo Acer equilibrado; -Plano tambem volta o plano do Windows
function Reset-DepoisDoJogo([switch]$Plano) {
    if ($Plano) { [void](Set-PlanoNormal) }
    elseif (Get-AcerWmi) { [void](Set-AcerModo EQUILIBRADO); [void](Set-AcerVentoinhas AUTO) }
    else { [void](Set-RefrigeracaoJogo $false) }
    Remove-Item $ArqJogoAtivo -Force -ErrorAction SilentlyContinue
}
# O PC desligou (ou o vigia fechou) com o jogo preparado: volta ao normal. Devolve $true se desfez algo.
function Repair-JogoInterrompido {
    $v = Get-VigiaEstado
    if ($v -and $v.Vivo) { return $false }
    $marca = Test-Path $ArqJogoAtivo
    $velho = [bool]($v -and $v.Ativo -and ($v.Preparado -or $v.Jogo))
    if (-not ($marca -or $velho)) { return $false }
    $plano = $false
    if ($marca) { try { $plano = (Get-Content $ArqJogoAtivo -Raw) -match 'VoltarNormal=1' } catch { } }
    Reset-DepoisDoJogo -Plano:$plano
    try { [void](Set-SpotifyLeve $false) } catch { }
    if ($v -and $v.Ativo) {
        try { $v | Add-Member -NotePropertyName Ativo -NotePropertyValue $false -Force; $v | Add-Member -NotePropertyName Motivo -NotePropertyValue 'interrompido' -Force; $v | Select-Object * -ExcludeProperty Vivo | ConvertTo-Json | Set-Content $ArqVigia -Encoding UTF8 } catch { }
    }
    return $true
}
# Espera = modo automatico. Se o "Preparar automatico" estiver ligado
function Start-Vigia([switch]$Prioridade, [switch]$Temperatura, [switch]$VoltarNormal, [switch]$SpotifyLeve, [switch]$Espera, [switch]$Preparado) {
    $manual = $Prioridade -or $Temperatura -or $VoltarNormal -or $SpotifyLeve -or $Preparado
    if (-not $Espera) { try { if ((Get-Extras).Auto) { $Espera = [switch]$true } } catch { } }
    Stop-Vigia
    $a = '-NoProfile -ExecutionPolicy Bypass -STA -File "' + (Join-Path $PSScriptRoot 'vigia.ps1') + '"'
    if ($Prioridade) { $a += ' -Prioridade' }; if ($Temperatura) { $a += ' -Temperatura' }
    if ($VoltarNormal) { $a += ' -VoltarNormal' }; if ($SpotifyLeve) { $a += ' -SpotifyLeve' }
    if ($Espera) { $a += ' -Espera'; if ($manual) { $a += ' -Preparado' } }
    $psi = New-Object System.Diagnostics.ProcessStartInfo ((Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'), $a)
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true; $psi.WorkingDirectory = $PastaKit
    try { [void][System.Diagnostics.Process]::Start($psi); return $true } catch { return $false }
}

# Aplica/retira o modo leve em todos os processos do Spotify. Devolve @{Qtd
function Set-SpotifyLeve([bool]$Leve) {
    $ps = @(Get-Process -Name 'Spotify' -ErrorAction SilentlyContinue)
    $antes = [int](($ps | Measure-Object WorkingSet64 -Sum).Sum / 1MB)
    $ok = 0
    foreach ($p in $ps) { if (Set-ProcessoLeve $p $Leve) { $ok++ } }
    Start-Sleep -Milliseconds 300
    $depois = [int]((@(Get-Process -Name 'Spotify' -ErrorAction SilentlyContinue) | Measure-Object WorkingSet64 -Sum).Sum / 1MB)
    return [pscustomobject]@{ Qtd = $ok; AntesMB = $antes; DepoisMB = $depois }
}

# Recursos extras
. (Join-Path $PSScriptRoot 'extras.ps1')
. (Join-Path $PSScriptRoot 'computador.ps1')
. (Join-Path $PSScriptRoot 'trabalho.ps1')
. (Join-Path $PSScriptRoot 'jogos.ps1')
. (Join-Path $PSScriptRoot 'gpu.ps1')
. (Join-Path $PSScriptRoot 'recursos.ps1')
. (Join-Path $PSScriptRoot 'ventoinhas.ps1')
. (Join-Path $PSScriptRoot 'impacto.ps1')
