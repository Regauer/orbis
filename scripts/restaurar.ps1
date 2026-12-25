# Desfaz tudo o que o Orbis mudou
# Orbis - Copyright (C) 2026 Nícolas Regauer de Souza. Todos os direitos reservados (veja LICENSE)

. (Join-Path $PSScriptRoot 'comum.ps1')
Write-Host "===== RESTAURAR =====" -ForegroundColor Cyan

if (-not (Test-Path $PastaBackup)) { Write-Host "Não existe pasta de backup. Nada para restaurar." -ForegroundColor Yellow; return }
if (-not (Confirmar "Desfazer as otimizacoes do kit?")) { Write-Host "Cancelado. Nada foi alterado." -ForegroundColor Yellow; return }
$tudoOk = $true

# 1) plano de energia
Titulo "[1] Plano de energia..."
try {
    $voltou = $false
    if (Test-Path $ArqPlanoOriginal) {
        $orig = (Get-Content $ArqPlanoOriginal -Raw).Trim()
        if ($orig -ne "") { & powercfg -setactive $orig 2>$null | Out-Null; if ($LASTEXITCODE -eq 0) { $voltou = $true; Write-Host ("    Plano original reativado: " + $orig) -ForegroundColor Green } }
    }
    if (-not $voltou) {
        & powercfg -setactive '381b4222-f694-41f0-9685-ff5bb260df2e' 2>$null | Out-Null
        if ($LASTEXITCODE -eq 0) { $voltou = $true; Write-Host "    Plano 'Equilibrado' ativado." -ForegroundColor Green }
    }
    foreach ($arq in @($ArqPlanoKit, $ArqPlanoAntigo)) {
        if ((Test-Path $arq) -and $voltou) {
            $g = (Get-Content $arq -Raw).Trim()
            if ($g -ne "" -and ((& powercfg /list) -join ' ') -match [regex]::Escape($g)) {
                & powercfg -delete $g 2>$null | Out-Null
                if ($LASTEXITCODE -eq 0) { Write-Host ("    Plano do kit removido: " + $g) -ForegroundColor Green }
            }
        }
    }
} catch { Write-Host ("    ERRO: " + $_.Exception.Message) -ForegroundColor Red; $tudoOk = $false }

# 2) registro
Titulo "[2] Configuracoes de jogo do Windows e mouse..."
if (-not $MesmoUsuario) {
    Write-Host "    Pulado (elevado com outra conta). Rode logado na sua conta." -ForegroundColor Yellow; $tudoOk = $false
} elseif (Test-Path $ArqRegistro) {
    foreach ($linha in (Get-Content $ArqRegistro)) {
        if ($linha.Trim() -eq "") { continue }
        $pt = $linha.Split('|')
        if ($pt.Count -lt 4) { continue }
        $path = $pt[0]; $name = $pt[1]; $existia = $pt[2]; $valor = $pt[3]
        $tipo = if ($pt.Count -ge 5 -and $pt[4]) { $pt[4] } else { 'DWord' }
        try {
            if ($existia -eq 'True') {
                if (-not (Test-Path $path)) { New-Item -Path $path -Force | Out-Null }
                $v = if ($tipo -eq 'DWord') { [int]$valor } else { $valor }
                New-ItemProperty -Path $path -Name $name -Value $v -PropertyType $tipo -Force | Out-Null
                Write-Host ("    {0} voltou para {1}" -f $name, $valor) -ForegroundColor Green
            } else {
                Remove-ItemProperty -Path $path -Name $name -ErrorAction SilentlyContinue
                Write-Host ("    {0} removido (não existia antes)" -f $name) -ForegroundColor Green
            }
        } catch { Write-Host ("    ERRO em {0}: {1}" -f $name, $_.Exception.Message) -ForegroundColor Red; $tudoOk = $false }
    }
} else { Write-Host "    Sem backup de registro; nada a fazer." -ForegroundColor DarkGray }

# 3) inicializacao
Titulo "[3] Programas da inicializacao..."
$chaveAprov = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'
if ($MesmoUsuario -and (Test-Path $ArqInicializacao)) {
    $feitos = @{}
    foreach ($linha in (Get-Content $ArqInicializacao)) {
        $pt = $linha.Split('|'); if ($pt.Count -lt 2 -or $feitos.ContainsKey($pt[0])) { continue }
        $feitos[$pt[0]] = $true
        try {
            if ($pt[1] -eq '') { Remove-ItemProperty -Path $chaveAprov -Name $pt[0] -ErrorAction SilentlyContinue }
            else {
                $b = [byte[]]::new($pt[1].Length / 2)
                for ($i = 0; $i -lt $b.Length; $i++) { $b[$i] = [Convert]::ToByte($pt[1].Substring($i * 2, 2), 16) }
                New-ItemProperty -Path $chaveAprov -Name $pt[0] -Value $b -PropertyType Binary -Force | Out-Null
            }
            Write-Host ("    " + $pt[0] + " voltou a abrir com o Windows") -ForegroundColor Green
        } catch { Write-Host ("    ERRO em " + $pt[0]) -ForegroundColor Red; $tudoOk = $false }
    }
} else { Write-Host "    Nada a fazer." -ForegroundColor DarkGray }

# 3b) NitroSense e antivirus
Titulo "[3b] NitroSense e antivirus..."
if (Get-AcerWmi) {
    $okA = (Set-AcerModo EQUILIBRADO) -and (Set-AcerVentoinhas AUTO)
    if ($okA) { Write-Host "    Modo Acer Equilibrado + ventoinhas automáticas." -ForegroundColor Green } else { Write-Host "    Não consegui voltar o modo da Acer (abra o NitroSense e escolha Padrão)." -ForegroundColor Yellow }
}
$arqDef = Join-Path $PastaBackup 'defender-exclusoes.txt'
if (Test-Path $arqDef) {
    foreach ($p in (Get-Content $arqDef | Where-Object { $_.Trim() } | Select-Object -Unique)) {
        try { Remove-MpPreference -ExclusionPath $p -ErrorAction Stop; Write-Host ("    Antivirus volta a verificar: " + $p) -ForegroundColor Green }
        catch { Write-Host ("    ERRO ao remover exclusao " + $p) -ForegroundColor Red; $tudoOk = $false }
    }
} else { Write-Host "    Nenhuma exclusao de antivirus feita pelo kit." -ForegroundColor DarkGray }

# 3c) Wi-Fi
$arqW = Join-Path $PastaBackup 'wifi-original.txt'
if (Test-Path $arqW) {
    Titulo "[3c] Wi-Fi..."
    try {
        $wifi = Get-NetAdapter -Physical -ErrorAction Stop | Where-Object { $_.NdisPhysicalMedium -eq 9 -or $_.InterfaceDescription -match 'Wi-?Fi|Wireless' } | Select-Object -First 1
        $vistos = @{}
        foreach ($l in (Get-Content $arqW | Where-Object { $_ -match '\|' })) {
            $pt = $l -split '\|', 2
            if ($vistos[$pt[0]]) { continue }; $vistos[$pt[0]] = $true
            if ($pt[0] -eq '#Energia') {
                $pw = Get-CimInstance -Namespace root/wmi -ClassName MSPower_DeviceEnable -ErrorAction Stop | Where-Object { $_.InstanceName -like ($wifi.PnPDeviceID + '_*') } | Select-Object -First 1
                if ($pw) { Set-CimInstance -InputObject $pw -Property @{ Enable = ($pt[1] -match '^(True|Enabled)$') } -ErrorAction Stop }
            }
            else { Set-NetAdapterAdvancedProperty -Name $wifi.Name -RegistryKeyword $pt[0] -RegistryValue $pt[1] -NoRestart -ErrorAction Stop }
        }
        Restart-NetAdapter -Name $wifi.Name -ErrorAction Stop
        Write-Host "    Wi-Fi voltou como era antes (reconecta em segundos)." -ForegroundColor Green
    } catch { Write-Host ("    ERRO no Wi-Fi: " + $_.Exception.Message) -ForegroundColor Red; $tudoOk = $false }
}

# 3d) recursos extras e VALORANT
Titulo "[3d] Recursos extras..."
try {
    if (Get-ScheduledTask -TaskName $NomeTarefaVigia -ErrorAction SilentlyContinue) {
        Unregister-ScheduledTask -TaskName $NomeTarefaVigia -Confirm:$false -ErrorAction Stop
        Write-Host "    Preparar automático desligado." -ForegroundColor Green
    }
    if ((Get-Carga80) -eq $true) { if (Set-Carga80 $false) { Write-Host "    Limite de carga 80% desligado (volta a carregar até 100%)." -ForegroundColor Green } else { Write-Host "    ERRO ao desligar o limite de carga." -ForegroundColor Red; $tudoOk = $false } }
    if (Test-Path $ArqExtras) { Remove-Item $ArqExtras -Force; Write-Host "    Alavancas extras voltaram para desligado." -ForegroundColor Green }
} catch { Write-Host ("    ERRO: " + $_.Exception.Message) -ForegroundColor Red; $tudoOk = $false }
if ((Test-Path (Join-Path $PastaBackup 'valorant')) -or (Test-Path (Join-Path $PastaBackup 'escala-tela.json')) -or (Test-Path (Join-Path $PastaBackup 'valorant-sistema.txt'))) {
    if (Get-Process -Name 'VALORANT-Win64-Shipping' -ErrorAction SilentlyContinue) {
        Write-Host "    O VALORANT esta ABERTO. Feche o jogo e rode o Restaurar de novo para esta parte." -ForegroundColor Yellow; $tudoOk = $false
    } else {
        foreach ($r in @(& (Join-Path $PSScriptRoot 'valorant.ps1') -Restaurar)) { Write-Host ("    " + $r.T) -ForegroundColor $(if ($r.S -eq 'aviso') { 'Yellow' } else { 'Green' }) }
    }
}
if (Test-Path (Join-Path $PastaBackup 'gpu-preferencias.json')) {
    foreach ($r in @(Undo-GpuPreferencias)) { Write-Host ("    " + $r.T) -ForegroundColor $(if ($r.S -eq 'aviso') { 'Yellow' } else { 'Green' }); if ($r.S -eq 'aviso') { $tudoOk = $false } }
}

# 4) Fortnite
Titulo "[4] Configuracao do Fortnite..."
$ini = Join-Path $LocalApp 'FortniteGame\Saved\Config\WindowsClient\GameUserSettings.ini'
if (-not (Test-Path $ArqIniOriginal)) {
    Write-Host "    Sem backup do Fortnite; nada a fazer." -ForegroundColor DarkGray
} elseif (Get-Process -Name 'Fortnite*' -ErrorAction SilentlyContinue) {
    Write-Host "    O Fortnite esta ABERTO. Feche o jogo e rode o Restaurar de novo para esta parte." -ForegroundColor Yellow; $tudoOk = $false
} elseif (Confirmar "    Voltar o Fortnite para a configuracao de antes do kit?") {
    try {
        if (Test-Path $ini) { $it = Get-Item $ini; if ($it.IsReadOnly) { $it.IsReadOnly = $false } }
        Copy-Item -Path $ArqIniOriginal -Destination $ini -Force
        Write-Host "    GameUserSettings.ini restaurado." -ForegroundColor Green
    } catch { Write-Host ("    ERRO: " + $_.Exception.Message) -ForegroundColor Red; $tudoOk = $false }
} else { Write-Host "    Fortnite mantido como esta." -ForegroundColor Gray }

# 4b) funcoes de impacto alto e internet
Titulo "[4b] Funções de impacto alto..."
foreach ($r in @(Undo-Impactos)) { Write-Host ("    " + $r.T) -ForegroundColor $(if ($r.S -eq 'aviso') { 'Yellow' } else { 'Green' }); if ($r.S -eq 'aviso') { $tudoOk = $false } }

# 5) arquiva o backup
if ($tudoOk) {
    try {
        $novoNome = "backup-restaurado-" + (Get-Date -Format "yyyyMMdd-HHmmss")
        Rename-Item -Path $PastaBackup -NewName $novoNome -ErrorAction Stop
        Write-Host ""; Write-Host ("Backup arquivado como: " + $novoNome) -ForegroundColor Gray
    } catch { }
} else {
    Write-Host ""; Write-Host "Alguma parte ficou pendente; o backup foi MANTIDO para você rodar o Restaurar de novo." -ForegroundColor Yellow
}
# refrigeracao: volta a politica do Windows e o modo do fabricante ao normal
try { Reset-Ventoinhas; Write-Host "    Refrigeração de volta ao normal." -ForegroundColor Green } catch { }
Write-Host ""
Write-Host "===== RESTAURAÇÃO CONCLUÍDA =====" -ForegroundColor Green
