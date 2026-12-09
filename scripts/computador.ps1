# ============================================================
#  RECONHECIMENTO DO COMPUTADOR (so leitura; nao muda nada)
#  Roda na 1a vez que o Otimizador abre e quando voce clica em
#  "Meu computador". Descobre o que o PC tem e calcula a "classe"
#  dele, que o resto do kit usa para recomendar configuracoes
#  (resolucao dos jogos, o que mostrar, o que esconder).
#  Salva em backup\computador.json.
#  Dot-source depois do comum.ps1.
# ============================================================

$ArqComputador = Join-Path $PastaBackup 'computador.json'

function Get-PerfilComputador([switch]$Novo) {
    if (-not $Novo -and (Test-Path $ArqComputador)) {
        try { return (Get-Content $ArqComputador -Raw | ConvertFrom-Json) } catch { }
    }
    $p = [ordered]@{ Data = (Get-Date).ToString('o') }

    # aparelho
    try {
        $cs = Get-CimInstance Win32_ComputerSystem
        $p.Fabricante = ([string]$cs.Manufacturer).Trim(); $p.Modelo = ([string]$cs.Model).Trim()
        $p.Notebook = [bool](@(Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue).Count) -or ($cs.PCSystemType -eq 2)
        $p.RamGB = [Math]::Round($cs.TotalPhysicalMemory / 1GB)
    } catch { }
    if ($p.Fabricante -match 'Acer') { $p.Nome = ($p.Modelo -replace '^Nitro', 'Nitro') }

    # processador
    try {
        $cpu = @(Get-CimInstance Win32_Processor)[0]
        $p.Cpu = ($cpu.Name -replace '\(R\)|\(TM\)|CPU|@.*$|^\d+(th|rd|nd|st) Gen\s*', '' -replace '\s{2,}', ' ').Trim()
        $p.Nucleos = [int]$cpu.NumberOfCores; $p.Threads = [int]$cpu.NumberOfLogicalProcessors
    } catch { }

    # memoria: quantos pentes e se esta em dual-channel (2 canais = placa integrada bem mais rapida)
    try {
        $pentes = @(Get-CimInstance Win32_PhysicalMemory)
        $p.Pentes = $pentes.Count
        $p.RamMHz = [int](@($pentes | ForEach-Object { $_.ConfiguredClockSpeed } | Measure-Object -Minimum).Minimum)
        $canais = @($pentes | ForEach-Object { if ($_.DeviceLocator -match 'Controller(\d)|Channel ?([A-D])|DIMM ?([A-D])') { $_.DeviceLocator -replace '-?DIMM\d$', '' } else { $_.BankLabel } } | Select-Object -Unique)
        $p.DualChannel = ($pentes.Count -ge 2 -and $canais.Count -ge 2)
    } catch { }

    # placas de video: dedicada funcionando? so integrada? dedicada com defeito?
    $gpus = @()
    try {
        foreach ($g in @(Get-CimInstance Win32_VideoController)) {
            $nome = [string]$g.Name
            if ($nome -match 'Microsoft Basic|Remote|Virtual|Parsec|Meta') { continue }
            $ded = $nome -match 'NVIDIA|GeForce|RTX|GTX|Radeon RX|Radeon Pro|Arc A|Arc B'
            $gpus += [pscustomobject]@{ Nome = $nome; Dedicada = $ded; Ok = ($g.Status -eq 'OK' -and $g.ConfigManagerErrorCode -eq 0); Driver = $g.DriverVersion }
        }
        # placa dedicada que o Windows ve com erro (ou so como "adaptador basico")
        foreach ($d in @(Get-PnpDevice -Class Display -PresentOnly -ErrorAction SilentlyContinue)) {
            if ($d.Status -ne 'OK' -and ($d.FriendlyName -match 'NVIDIA|GeForce|Radeon|Basic' -or $d.InstanceId -match 'VEN_10DE|VEN_1002')) {
                $gpus += [pscustomobject]@{ Nome = $(if ($d.InstanceId -match 'VEN_10DE') { 'Placa NVIDIA' } elseif ($d.InstanceId -match 'VEN_1002') { 'Placa AMD' } else { $d.FriendlyName }); Dedicada = $true; Ok = $false; Driver = '' }
            }
        }
    } catch { }
    $p.Gpus = @($gpus)
    $boa = @($gpus | Where-Object { $_.Dedicada -and $_.Ok })
    $p.GpuDedicadaOk = ($boa.Count -gt 0)
    $p.GpuDedicadaDefeito = (@($gpus | Where-Object { $_.Dedicada -and -not $_.Ok }).Count -gt 0)
    $p.GpuPrincipal = $(if ($boa.Count) { $boa[0].Nome } else { @($gpus | Where-Object { $_.Ok } | Select-Object -First 1).Nome })

    # disco do Windows
    try {
        $dk = Get-Partition -DriveLetter ($env:SystemDrive.TrimEnd(':')) | Get-Disk
        $fis = Get-PhysicalDisk | Where-Object { $_.DeviceId -eq [string]$dk.Number } | Select-Object -First 1
        $p.Disco = [string]$dk.FriendlyName
        $p.DiscoTipo = $(if ($dk.BusType -eq 'NVMe') { 'SSD NVMe' } elseif ($fis.MediaType -eq 'SSD') { 'SSD' } elseif ($fis.MediaType -eq 'HDD') { 'HD (disco mecânico)' } else { [string]$fis.MediaType })
        $vol = Get-Volume -DriveLetter ($env:SystemDrive.TrimEnd(':'))
        $p.DiscoGB = [Math]::Round($vol.Size / 1GB); $p.DiscoLivreGB = [Math]::Round($vol.SizeRemaining / 1GB)
    } catch { }

    # tela
    try {
        $vc = @(Get-CimInstance Win32_VideoController | Where-Object { $_.CurrentHorizontalResolution -gt 0 } | Sort-Object CurrentHorizontalResolution -Descending)[0]
        $p.TelaLargura = [int]$vc.CurrentHorizontalResolution; $p.TelaAltura = [int]$vc.CurrentVerticalResolution; $p.TelaHz = [int]$vc.CurrentRefreshRate
    } catch { }

    # Windows e recursos especiais
    try { $os = Get-CimInstance Win32_OperatingSystem; $p.Windows = ($os.Caption -replace 'Microsoft ', '') + ' (build ' + $os.BuildNumber + ')' } catch { }
    $p.AcerVentoinhas = $false
    try { if (Get-CimInstance -Namespace root/WMI -ClassName AcerGamingFunction -ErrorAction Stop) { $p.AcerVentoinhas = $true } } catch { }
    $p.LimiteCarga = $false
    try { $p.LimiteCarga = ($null -ne (Get-Carga80)) } catch { }

    # classe do PC para jogos: 1 = fraco (so placa integrada), 2 = medio, 3 = forte
    $classe = 1
    if ($p.GpuDedicadaOk) {
        $classe = 2
        if ($p.GpuPrincipal -match 'RTX ?(30[6-9]0|40[6-9]0|50\d0)|RX ?(6[7-9]00|7[7-9]00|9\d{3})') { $classe = 3 }
    } elseif ($p.GpuPrincipal -match 'Iris Xe|Arc|Radeon 7[6-9]0M|Radeon 8[0-9]0M') { $classe = 1 }
    $p.Classe = $classe
    $p.ClasseNome = @('', 'Básico (placa de vídeo integrada)', 'Intermediário', 'Forte')[$classe]

    try { New-Item -ItemType Directory -Force -Path $PastaBackup | Out-Null; ([pscustomobject]$p | ConvertTo-Json -Depth 4) | Set-Content $ArqComputador -Encoding UTF8 } catch { }
    return [pscustomobject]$p
}

# Linhas para a tela "Meu computador": o que foi encontrado + o que o kit vai fazer por causa disso
function Get-ResumoComputador([switch]$Novo) {
    $p = Get-PerfilComputador -Novo:$Novo
    $r = @()
    $nome = $(if ($p.Modelo) { "$($p.Fabricante) $($p.Modelo)" } else { 'Computador' })
    $r += [pscustomobject]@{ T = ('{0}  ·  {1}' -f $nome, $(if ($p.Notebook) { 'notebook' } else { 'computador de mesa' })); S = 'info' }
    $r += [pscustomobject]@{ T = ('Processador: {0} ({1} núcleos)' -f $p.Cpu, $p.Nucleos); S = 'ok' }
    $ram = 'Memória: {0} GB' -f $p.RamGB
    if ($p.Pentes -ge 2) { $ram += $(if ($p.DualChannel) { ' em dual-channel' + $(if (-not $p.GpuDedicadaOk) { ' (ótimo para a placa integrada)' } else { '' }) } else { ' (pentes no mesmo canal)' }) }
    elseif ($p.Pentes -eq 1) { $ram += ' em 1 pente só (com 2 pentes a placa integrada rende bem mais)' }
    $r += [pscustomobject]@{ T = $ram; S = $(if ($p.RamGB -lt 8) { 'aviso' } else { 'ok' }) }
    $gTxt = 'Placa de vídeo: ' + $(if ($p.GpuPrincipal) { $p.GpuPrincipal } else { 'não identificada' })
    if ($p.GpuDedicadaDefeito) { $gTxt += '  ·  a placa dedicada está com defeito; o kit usa só a integrada' }
    $r += [pscustomobject]@{ T = $gTxt; S = $(if ($p.GpuDedicadaDefeito) { 'aviso' } else { 'ok' }) }
    $r += [pscustomobject]@{ T = ('Disco: {0} ({1} GB livres de {2} GB)' -f $p.DiscoTipo, $p.DiscoLivreGB, $p.DiscoGB); S = $(if ($p.DiscoTipo -match 'HD' -or $p.DiscoLivreGB -lt 20) { 'aviso' } else { 'ok' }) }
    $r += [pscustomobject]@{ T = ('Tela: {0}x{1} a {2} Hz' -f $p.TelaLargura, $p.TelaAltura, $p.TelaHz); S = 'ok' }
    $r += [pscustomobject]@{ T = ('Para jogos, seu computador é: ' + $p.ClasseNome); S = 'info' }
    # o que o kit faz com isso
    if ($p.Classe -le 1) { $r += [pscustomobject]@{ T = 'Jogos: o kit vai recomendar resolução baixa (esticada nos de tiro) e gráficos no mínimo'; S = 'info' } }
    elseif ($p.Classe -eq 2) { $r += [pscustomobject]@{ T = 'Jogos: o kit vai recomendar gráficos médios na resolução da tela'; S = 'info' } }
    else { $r += [pscustomobject]@{ T = 'Jogos: dá para usar gráficos altos; o kit foca em FPS estável'; S = 'info' } }
    if ($p.Notebook) { $r += [pscustomobject]@{ T = 'Notebook: jogue sempre NA TOMADA (na bateria o FPS cai pela metade)'; S = 'info' } }
    if ($p.AcerVentoinhas) { $r += [pscustomobject]@{ T = 'Controle das ventoinhas da Acer: disponível'; S = 'ok' } }
    else { $r += [pscustomobject]@{ T = 'Controle de ventoinhas: não disponível neste aparelho (opções escondidas)'; S = 'info' } }
    if ($p.TelaHz -ge 100) { $r += [pscustomobject]@{ T = ('Tela de {0} Hz: nos jogos, limite o FPS perto de {0}' -f $p.TelaHz); S = 'info' } }
    # ---- plano sob medida: o Orbis se adapta ao que este PC tem ----
    if ($p.RamGB -lt 8) { $r += [pscustomobject]@{ T = 'Pouca memória: o Orbis vai priorizar fechar programas em segundo plano e aliviar o navegador (é onde mais ganha)'; S = 'aviso' } }
    elseif ($p.RamGB -ge 16) { $r += [pscustomobject]@{ T = 'Memória de sobra: dá para manter o navegador aberto enquanto joga'; S = 'ok' } }
    if ($p.DiscoTipo -match 'HD') { $r += [pscustomobject]@{ T = 'Disco HD (mecânico): menos programas na inicialização e limpeza fazem muita diferença. Um SSD é a melhor troca para este PC'; S = 'aviso' } }
    if ($p.DiscoLivreGB -lt 20) { $r += [pscustomobject]@{ T = 'Pouco espaço livre: comece pelo "Deixar o PC em dia" na área Trabalho'; S = 'aviso' } }
    if (-not $p.GpuDedicadaOk) { $r += [pscustomobject]@{ T = 'Sem placa de vídeo dedicada funcionando: as opções de GPU ficam desligadas e nada é alterado nelas'; S = 'info' } }
    else { $r += [pscustomobject]@{ T = 'Placa dedicada OK: dá para escolher app por app qual placa usar'; S = 'ok' } }
    if ($p.Nucleos -le 4) { $r += [pscustomobject]@{ T = 'Processador com poucos núcleos: feche o navegador e o Discord antes de jogar para ganhar FPS'; S = 'info' } }
    if ($p.Notebook -and -not $p.AcerVentoinhas) { $r += [pscustomobject]@{ T = 'Notebook: use em superfície dura (não na cama) para não esquentar'; S = 'info' } }
    $r += [pscustomobject]@{ T = 'O Orbis guardou esta análise e ajusta as dicas e as opções ao seu PC. Dá para refazer em Configurações'; S = 'info' }
    return $r
}
