# Lê o hardware do PC e monta o plano de otimização
# Orbis - Copyright (C) 2026 Nícolas Regauer de Souza. Todos os direitos reservados (veja LICENSE)

$ArqComputador = Join-Path $PastaBackup 'computador.json'

# nome da placa de video -> dedicada ou nao, e forca para jogos (1 basica, 2 media, 3 forte)
function Get-TipoGpu([string]$Nome) {
    $n = ($Nome -replace '\((R|TM|C)\)', '' -replace '\s{2,}', ' ').Trim()
    $ded = $n -match 'NVIDIA|GeForce|Quadro|Radeon (RX|Pro|HD 8[5-9]|R[579] M?\d|5[2-6]\d|6[23]\d)|Arc (Pro )?(A\d{3}|B[57]\d0)'
    if ($n -match 'RX Vega (3|6|7|8|9|10|11)\b|Vega \d+ Graphics|Radeon Graphics') { $ded = $false }
    if (-not $ded) { return @{ Dedicada = $false; Classe = 1 } }
    $c = 2
    if ($n -match 'GeForce (GT |MX ?\d|[678]\d\dM?\b|9[1-4]\dM)|Quadro (K|M|P)[1-6]\d\d\b|Radeon (HD|R[57] |5[2-6]\d|6[0-3]\d)|Arc A3') { $c = 1 }
    elseif ($n -match 'RTX ?(20[78]0|30[6-9]0|40[6-9]0|50[6-9]0|[A]?[4-6]000)|RX ?(6[7-9]\d0|7[7-9]\d0|90\d0)|Arc B[57]\d0|Arc A7') { $c = 3 }
    return @{ Dedicada = $true; Classe = $c }
}
function Get-TipoDisco($Barramento, $Midia) {
    if ("$Barramento" -eq 'NVMe') { return 'SSD NVMe' }
    if ("$Barramento" -in 'SD', 'MMC') { return 'eMMC (memória lenta, soldada)' }
    if ("$Midia" -eq 'SSD') { return 'SSD' }
    if ("$Midia" -eq 'HDD') { return 'HD (disco mecânico)' }
    return 'Disco'
}
# muda quando a pasta do Orbis e levada para outro computador
function Get-IdPlaca {
    try { $b = Get-ItemProperty 'HKLM:\HARDWARE\DESCRIPTION\System\BIOS' -ErrorAction Stop; return ("$($b.SystemManufacturer)|$($b.SystemProductName)|$($b.BaseBoardProduct)") } catch { return '' }
}

function Get-PerfilComputador([switch]$Novo) {
    if (-not $Novo -and (Test-Path $ArqComputador)) {
        try { $g = Get-Content $ArqComputador -Raw -Encoding UTF8 | ConvertFrom-Json; if ($g.Versao -eq 2 -and $g.Placa -eq (Get-IdPlaca)) { return $g } } catch { }
    }
    $p = [ordered]@{ Data = (Get-Date).ToString('o'); Versao = 2; Placa = (Get-IdPlaca) }

    # aparelho
    try {
        $cs = Get-CimInstance Win32_ComputerSystem
        $p.Fabricante = ([string]$cs.Manufacturer).Trim(); $p.Modelo = ([string]$cs.Model).Trim()
        $p.Notebook = [bool](@(Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue).Count) -or ($cs.PCSystemType -eq 2)
        $p.RamGB = [Math]::Round($cs.TotalPhysicalMemory / 1GB)
    } catch { }
    # PC montado: a BIOS vem com texto de fabrica
    if ($p.Modelo -match 'O\.E\.M|System Product|Default string|^\s*$') { $p.Fabricante = ''; $p.Modelo = $(if ($p.Notebook) { 'Notebook' } else { 'PC montado' }) }
    if ($p.Fabricante -match 'Acer') { $p.Nome = ($p.Modelo -replace '^Nitro', 'Nitro') }

    # processador
    try {
        $cpu = @(Get-CimInstance Win32_Processor)[0]
        $p.Cpu = ($cpu.Name -replace '\(R\)|\(TM\)|CPU|@.*$|^\d+(th|rd|nd|st) Gen\s*', '' -replace '\s{2,}', ' ').Trim()
        $p.Nucleos = [int]$cpu.NumberOfCores; $p.Threads = [int]$cpu.NumberOfLogicalProcessors
    } catch { }

    # memoria: quantos pentes e se esta em dual-channel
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
            if ($nome -match 'Microsoft Basic|V[ií]deo B[aá]sico') { $p.VideoBasico = $true }
            if ($nome -match 'Microsoft Basic|V[ií]deo B[aá]sico|Remote|Virtual|Parsec|Meta') { continue }
            $ded = (Get-TipoGpu $nome).Dedicada
            $gpus += [pscustomobject]@{ Nome = $nome; Dedicada = $ded; Ok = ($g.Status -eq 'OK' -and $g.ConfigManagerErrorCode -eq 0); Driver = $g.DriverVersion }
        }
        # placa dedicada que o Windows ve com erro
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
        $p.DiscoTipo = Get-TipoDisco $dk.BusType $fis.MediaType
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

    # classe do PC para jogos: 1 = fraco, 2 = medio, 3 = forte
    $classe = $(if ($p.GpuDedicadaOk) { ($boa | ForEach-Object { (Get-TipoGpu $_.Nome).Classe } | Measure-Object -Maximum).Maximum } else { 1 })
    $p.Classe = $classe
    $p.ClasseNome = @('', $(if ($p.GpuDedicadaOk) { 'Básico (placa dedicada de entrada)' } else { 'Básico (placa de vídeo integrada)' }), 'Intermediário', 'Forte')[$classe]

    try { New-Item -ItemType Directory -Force -Path $PastaBackup | Out-Null; ([pscustomobject]$p | ConvertTo-Json -Depth 4) | Set-Content $ArqComputador -Encoding UTF8 } catch { }
    return [pscustomobject]$p
}

# Linhas para a tela "Meu computador"
function Get-ResumoComputador([switch]$Novo) {
    $p = Get-PerfilComputador -Novo:$Novo
    $r = @()
    $nome = $(if ($p.Modelo) { "$($p.Fabricante) $($p.Modelo)".Trim() } else { 'Computador' })
    $r += [pscustomobject]@{ T = ('{0}  ·  {1}' -f $nome, $(if ($p.Notebook) { 'notebook' } else { 'computador de mesa' })); S = 'info' }
    $r += [pscustomobject]@{ T = $(if ($p.Cpu) { 'Processador: {0} ({1} núcleos)' -f $p.Cpu, $p.Nucleos } else { 'Processador: o Windows não informou' }); S = 'ok' }
    $ni = 'o Windows não informou'
    $ram = 'Memória: ' + $(if ($p.RamGB) { '{0} GB' -f $p.RamGB } else { $ni })
    if ($p.Pentes -ge 2) { $ram += $(if ($p.DualChannel) { ' em dual-channel' + $(if (-not $p.GpuDedicadaOk) { ' (ótimo para a placa integrada)' } else { '' }) } else { ' (pentes no mesmo canal)' }) }
    elseif ($p.Pentes -eq 1) { $ram += ' em 1 pente só (com 2 pentes ' + $(if ($p.GpuDedicadaOk) { 'os jogos ficam mais estáveis)' } else { 'a placa integrada rende bem mais)' }) }
    $r += [pscustomobject]@{ T = $ram; S = $(if ($p.RamGB -and $p.RamGB -lt 8) { 'aviso' } else { 'ok' }) }
    $gTxt = 'Placa de vídeo: ' + $(if ($p.GpuPrincipal) { $p.GpuPrincipal } elseif ($p.VideoBasico) { 'sem driver (o Windows está usando o vídeo básico; instale o driver do fabricante)' } else { $ni })
    if ($p.GpuDedicadaDefeito) { $gTxt += '  ·  a placa dedicada está com defeito; o kit usa só a integrada' }
    $r += [pscustomobject]@{ T = $gTxt; S = $(if ($p.GpuDedicadaDefeito -or $p.VideoBasico) { 'aviso' } else { 'ok' }) }
    $r += [pscustomobject]@{ T = $(if ($p.DiscoGB) { 'Disco: {0} ({1} GB livres de {2} GB)' -f $p.DiscoTipo, $p.DiscoLivreGB, $p.DiscoGB } else { 'Disco: ' + $ni }); S = $(if ($p.DiscoTipo -match '^(HD|eMMC)' -or ($p.DiscoGB -and $p.DiscoLivreGB -lt 20)) { 'aviso' } else { 'ok' }) }
    $r += [pscustomobject]@{ T = $(if ($p.TelaLargura) { 'Tela: {0}x{1} a {2} Hz' -f $p.TelaLargura, $p.TelaAltura, $p.TelaHz } else { 'Tela: ' + $ni }); S = 'ok' }
    $r += [pscustomobject]@{ T = ('Para jogos, seu computador é: ' + $p.ClasseNome); S = 'info' }
    # o que o kit faz com isso
    if ($p.Classe -le 1) { $r += [pscustomobject]@{ T = 'Jogos: o kit vai recomendar resolução baixa (esticada nos de tiro) e gráficos no mínimo'; S = 'info' } }
    elseif ($p.Classe -eq 2) { $r += [pscustomobject]@{ T = 'Jogos: o kit vai recomendar gráficos médios na resolução da tela'; S = 'info' } }
    else { $r += [pscustomobject]@{ T = 'Jogos: dá para usar gráficos altos; o kit foca em FPS estável'; S = 'info' } }
    if ($p.Notebook) { $r += [pscustomobject]@{ T = 'Notebook: jogue sempre NA TOMADA (na bateria o FPS cai pela metade)'; S = 'info' } }
    $cv = $null; try { $cv = Get-ControleVentoinha } catch { }
    if ($cv -and $cv.Tipo -eq 'Nenhum') { $cv = $null }
    if ($cv -and $cv.Tipo -eq 'Windows') { $r += [pscustomobject]@{ T = 'Ventoinhas: controladas pelo Windows (dá para escolher a política de refrigeração)'; S = 'info' } }
    elseif ($cv) { $r += [pscustomobject]@{ T = ('Controle das ventoinhas (' + $cv.Tipo + '): disponível'); S = 'ok' } }
    else { $r += [pscustomobject]@{ T = 'Controle de ventoinhas: não disponível neste aparelho (opções escondidas)'; S = 'info' } }
    if ($p.TelaHz -ge 100) { $r += [pscustomobject]@{ T = ('Tela de {0} Hz: nos jogos, limite o FPS perto de {0}' -f $p.TelaHz); S = 'info' } }
    # plano sob medida: o Orbis se adapta ao que este PC tem
    if ($p.RamGB -and $p.RamGB -lt 8) { $r += [pscustomobject]@{ T = 'Pouca memória: o Orbis vai priorizar fechar programas em segundo plano e aliviar o navegador (é onde mais ganha)'; S = 'aviso' } }
    elseif ($p.RamGB -ge 16) { $r += [pscustomobject]@{ T = 'Memória de sobra: dá para manter o navegador aberto enquanto joga'; S = 'ok' } }
    if ($p.DiscoTipo -match '^(HD|eMMC)') { $r += [pscustomobject]@{ T = 'Disco lento: menos programas na inicialização e limpeza fazem muita diferença. Se der para trocar, um SSD é o que mais ajuda este PC'; S = 'aviso' } }
    if ($p.DiscoGB -and $p.DiscoLivreGB -lt 20) { $r += [pscustomobject]@{ T = 'Pouco espaço livre: comece pelo "Deixar o PC em dia" na área Trabalho'; S = 'aviso' } }
    if (-not $p.GpuDedicadaOk) { $r += [pscustomobject]@{ T = 'Sem placa de vídeo dedicada funcionando: as opções de GPU ficam desligadas e nada é alterado nelas'; S = 'info' } }
    else { $r += [pscustomobject]@{ T = 'Placa dedicada OK: dá para escolher app por app qual placa usar'; S = 'ok' } }
    if ($p.Nucleos -and $p.Nucleos -le 4) { $r += [pscustomobject]@{ T = 'Processador com poucos núcleos: feche o navegador e o Discord antes de jogar para ganhar FPS'; S = 'info' } }
    if ($p.Notebook -and -not $p.AcerVentoinhas) { $r += [pscustomobject]@{ T = 'Notebook: use em superfície dura (não na cama) para não esquentar'; S = 'info' } }
    $r += [pscustomobject]@{ T = 'O Orbis guardou esta análise e ajusta as dicas e as opções ao seu PC. Dá para refazer em Configurações'; S = 'info' }
    return $r
}
