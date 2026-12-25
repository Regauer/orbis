# Finge ser vários computadores e confere se o Orbis se adapta a cada um
# Orbis - Copyright (C) 2026 Nícolas Regauer de Souza. Todos os direitos reservados (veja LICENSE)
# Nada do PC de verdade é mudado: peças, energia e ventoinhas são simuladas aqui
param([string]$So = '')
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'scripts\comum.ps1')
$tmp = Join-Path $env:TEMP ('orbis-sim-' + $PID); New-Item -ItemType Directory -Force $tmp | Out-Null
Get-Variable | Where-Object { $_.Value -is [string] -and $_.Value.StartsWith("$PastaBackup\") } | ForEach-Object { Set-Variable $_.Name ($_.Value.Replace($PastaBackup, $tmp)) }
$PastaBackup = $tmp

# Nome, fabricante, modelo, notebook, cpu, nucleos, ram, pentes, placas (! = com defeito), barramento, midia, GB livres, tela, controle => esperado: classe, dedicada, controle
$pcs = @(
    @('ASUS antigo (i3, HD)', 'ASUSTeK COMPUTER INC.', 'X550CA', 1, 'Intel(R) Core(TM) i3-3217U CPU @ 1.80GHz', 2, 4, 1, 'Intel(R) HD Graphics 4000', 'SATA', 'HDD', 90, '1366x768@60', 'nada', 1, $false, 'Windows'),
    @('ASUS antigo com GeForce', 'ASUSTeK COMPUTER INC.', 'X555LB', 1, 'Intel(R) Core(TM) i5-5200U CPU @ 2.20GHz', 2, 8, 2, 'Intel(R) HD Graphics 5500;NVIDIA GeForce 940M', 'SATA', 'HDD', 200, '1366x768@60', 'nada', 1, $true, 'Windows'),
    @('ASUS Vivobook', 'ASUSTeK COMPUTER INC.', 'VivoBook X515EA', 1, '11th Gen Intel(R) Core(TM) i5-1135G7 @ 2.40GHz', 4, 8, 1, 'Intel(R) Iris(R) Xe Graphics', 'NVMe', 'SSD', 120, '1920x1080@60', 'asus-vivo', 1, $false, 'Asus'),
    @('ASUS TUF', 'ASUSTeK COMPUTER INC.', 'ASUS TUF Gaming F15', 1, 'Intel(R) Core(TM) i7-12700H', 14, 16, 2, 'Intel(R) Iris(R) Xe Graphics;NVIDIA GeForce RTX 3060 Laptop GPU', 'NVMe', 'SSD', 300, '1920x1080@144', 'asus-rog', 3, $true, 'Asus'),
    @('Lenovo Legion', 'LENOVO', '82JU', 1, 'AMD Ryzen 7 5800H with Radeon Graphics', 8, 16, 2, 'AMD Radeon(TM) Graphics;NVIDIA GeForce RTX 3070 Laptop GPU', 'NVMe', 'SSD', 400, '2560x1440@165', 'lenovo', 3, $true, 'Lenovo'),
    @('Lenovo IdeaPad simples', 'LENOVO', '81WD', 1, 'AMD Ryzen 5 7520U with Radeon Graphics', 4, 8, 1, 'AMD Radeon(TM) 610M', 'NVMe', 'SSD', 150, '1920x1080@60', 'nada', 1, $false, 'Windows'),
    @('Acer Nitro', 'Acer', 'Nitro AN515-57', 1, '11th Gen Intel(R) Core(TM) i5-11400H @ 2.70GHz', 6, 16, 2, 'Intel(R) UHD Graphics;NVIDIA GeForce GTX 1650', 'NVMe', 'SSD', 600, '1920x1080@144', 'acer', 2, $true, 'Acer'),
    @('Acer Nitro com placa ruim', 'Acer', 'Nitro AN515-57', 1, '11th Gen Intel(R) Core(TM) i5-11400H @ 2.70GHz', 6, 16, 2, 'Intel(R) UHD Graphics;!NVIDIA GeForce GTX 1650', 'NVMe', 'SSD', 600, '1920x1080@144', 'acer', 1, $false, 'Acer'),
    @('Dell simples', 'Dell Inc.', 'Inspiron 3583', 1, 'Intel(R) Core(TM) i5-8265U CPU @ 1.60GHz', 4, 8, 1, 'Intel(R) UHD Graphics 620', 'SATA', 'SSD', 60, '1366x768@60', 'nada', 1, $false, 'Windows'),
    @('HP com AMD antiga', 'HP', 'HP 246 G6', 1, 'Intel(R) Core(TM) i5-7200U CPU @ 2.50GHz', 2, 8, 1, 'Intel(R) HD Graphics 620;AMD Radeon (TM) R5 M330', 'SATA', 'HDD', 30, '1366x768@60', 'nada', 1, $true, 'Windows'),
    @('Notebook eMMC', 'Positivo', 'Motion Q232A', 1, 'Intel(R) Atom(TM) x5-Z8350 CPU @ 1.44GHz', 4, 2, 1, 'Intel(R) HD Graphics', 'SD', 'Unspecified', 5, '1366x768@60', 'sem-politica', 1, $false, 'Nenhum'),
    @('PC montado forte', 'System manufacturer', 'System Product Name', 0, 'AMD Ryzen 7 7800X3D 8-Core Processor', 8, 32, 2, 'NVIDIA GeForce RTX 4070;AMD Radeon(TM) Graphics', 'NVMe', 'SSD', 900, '2560x1440@240', 'nada', 3, $true, 'Windows'),
    @('PC montado Intel Arc', 'Default string', 'Default string', 0, 'Intel(R) Core(TM) i5-12400F', 6, 16, 2, 'Intel(R) Arc(TM) A750 Graphics', 'NVMe', 'SSD', 300, '1920x1080@165', 'nada', 3, $true, 'Windows'),
    @('PC com GT 710', 'Gigabyte Technology Co., Ltd.', 'H61M-S1', 0, 'Intel(R) Core(TM) i5-3470 CPU @ 3.20GHz', 4, 8, 2, 'NVIDIA GeForce GT 710', 'SATA', 'HDD', 100, '1920x1080@75', 'nada', 1, $true, 'Windows'),
    @('PC com Vega integrada', 'To Be Filled By O.E.M.', 'To Be Filled By O.E.M.', 0, 'AMD Ryzen 5 3400G with Radeon Vega Graphics', 4, 16, 2, 'AMD Radeon(TM) RX Vega 11 Graphics', 'SATA', 'SSD', 100, '1920x1080@75', 'nada', 1, $false, 'Windows'),
    @('Recém-formatado sem driver', 'HP', 'HP ProBook 440', 1, 'Intel(R) Core(TM) i5-10210U CPU @ 1.60GHz', 4, 8, 1, 'Microsoft Basic Display Adapter', 'NVMe', 'SSD', 200, '1024x768@64', 'nada', 1, $false, 'Windows'),
    @('Máquina que não informa nada', '', '', 0, '', 0, 0, 0, '', '', '', 0, '', 'sem-politica', 1, $false, 'Nenhum')
)

function Get-CimInstance {
    [CmdletBinding()] param([Parameter(Position = 0)]$ClassName, $Namespace, $Filter, $Property)
    $q = $script:pc; $erro = 'Classe inválida (simulado)'
    if ($q.Vazio) { throw $erro }
    switch -Regex ($ClassName) {
        'AcerGamingFunction' { if ($q.Controle -eq 'acer') { return [pscustomobject]@{ S = 'acer' } } else { throw $erro } }
        'LENOVO_GAMEZONE' { if ($q.Controle -eq 'lenovo') { return [pscustomobject]@{ S = 'lenovo' } } else { throw $erro } }
        'AsusAtkWmi' { if ($q.Controle -like 'asus*') { return [pscustomobject]@{ S = 'asus' } } else { throw $erro } }
        'Win32_ComputerSystem' { return [pscustomobject]@{ Manufacturer = $q.Fab; Model = $q.Modelo; PCSystemType = $(if ($q.Note) { 2 } else { 1 }); TotalPhysicalMemory = $q.Ram * 1GB } }
        'Win32_Battery' { if ($q.Note) { return [pscustomobject]@{ Name = 'bateria' } } else { return } }
        'Win32_Processor' { return [pscustomobject]@{ Name = $q.Cpu; NumberOfCores = $q.Nuc; NumberOfLogicalProcessors = $q.Nuc * 2 } }
        'Win32_PhysicalMemory' { return @(1..$q.Pentes | ForEach-Object { [pscustomobject]@{ ConfiguredClockSpeed = 2666; DeviceLocator = "ChannelA-DIMM$_"; BankLabel = "BANK $_" } }) }
        'Win32_VideoController' {
            $m = [regex]::Match($q.Tela, '(\d+)x(\d+)@(\d+)'); $i = 0
            return @($q.Placas | ForEach-Object { $ruim = $_[0] -eq '!'; [pscustomobject]@{ Name = $_.TrimStart('!'); Status = $(if ($ruim) { 'Error' } else { 'OK' }); ConfigManagerErrorCode = $(if ($ruim) { 43 } else { 0 }); DriverVersion = '1.0'
                CurrentHorizontalResolution = $(if ($i -eq 0) { [int]$m.Groups[1].Value } else { 0 }); CurrentVerticalResolution = [int]$m.Groups[2].Value; CurrentRefreshRate = [int]$m.Groups[3].Value }; $i++ })
        }
        'Win32_OperatingSystem' { return [pscustomobject]@{ Caption = 'Microsoft Windows 10 Home'; BuildNumber = 19045; FreePhysicalMemory = 1GB / 1KB; TotalVisibleMemorySize = $q.Ram * 1GB / 1KB } }
        default { throw "não simulado: $ClassName" }
    }
}
function Get-PnpDevice { }
function Get-AppxPackage { }
function Get-Partition { [CmdletBinding()] param($DriveLetter) if ($script:pc.Vazio) { throw 'sem dados' }; [pscustomobject]@{ P = 1 } }
function Get-Disk { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true)]$x) process { [pscustomobject]@{ Number = 0; FriendlyName = 'DISCO'; BusType = $script:pc.Bus } } }
function Get-PhysicalDisk { [pscustomobject]@{ DeviceId = '0'; MediaType = $script:pc.Midia } }
function Get-Volume { [CmdletBinding()] param($DriveLetter) [pscustomobject]@{ Size = 1000GB; SizeRemaining = $script:pc.Livre * 1GB } }
function Get-IdPlaca { "$($script:pc.Fab)|$($script:pc.Modelo)" }
function Get-Carga80 { $null }
function powercfg {
    $global:LASTEXITCODE = 0; $a = @($args)
    if ($a[0] -eq '/qh') { if ($script:pc.Controle -ne 'sem-politica' -and -not $script:pc.Vazio) { return ('    Valor atual: 0x{0:x8}' -f $script:hw.Politica) } else { return } }
    if ($a[0] -eq '/setacvalueindex') { $script:hw.Politica = [int]$a[4] }
}
function Invoke-CimMethod {
    [CmdletBinding()] param($InputObject, $MethodName, $Arguments)
    $h = $script:hw
    $idAsus = $(if ($script:pc.Controle -eq 'asus-vivo') { 0x00110019 } else { 0x00120075 })
    switch ($MethodName) {
        'DSTS' { return [pscustomobject]@{ device_status = $(if ([int]$Arguments.Device_ID -eq $idAsus) { [uint32](0x10000 -bor $h.Asus) } else { [uint32]0 }) } }
        'DEVS' { if (-not $h.Teimoso) { $h.Asus = [int]$Arguments.Control_status }; return [pscustomobject]@{ result = 1 } }
        'GetSmartFanMode' { return [pscustomobject]@{ Data = $h.Lenovo } }
        'SetSmartFanMode' { if (-not $h.Teimoso) { $h.Lenovo = [int]$Arguments.Data }; return }
        'GetGamingFanBehavior' { return [pscustomobject]@{ gmOutput = [uint64]($h.AcerFan -shl 8) } }
        'GetGamingMiscSetting' { return [pscustomobject]@{ gmOutput = [uint64]($h.AcerModo -shl 8) } }
        'GetGamingSysInfo' { return [pscustomobject]@{ gmOutput = [uint64](2000 -shl 8) } }
        'SetGamingFanBehavior' { if (-not $h.Teimoso) { $h.AcerFan = [int](($Arguments.gmInput -shr 16) -band 0xFF) }; return [pscustomobject]@{ gmOutput = [uint64]0 } }
        'SetGamingFanSpeed' { return [pscustomobject]@{ gmOutput = [uint64]0 } }
        'SetGamingMiscSetting' { if (-not $h.Teimoso) { $h.AcerModo = [int](($Arguments.gmInput -shr 8) -band 0xFF) }; return [pscustomobject]@{ gmOutput = [uint64]0 } }
    }
    throw "não simulado: $MethodName"
}

# funcoes de impacto: so a leitura e simulada, nada e aplicado
function Get-IntegridadeMemoria { @{ Rodando = -not $script:pc.Vazio; Pedida = -not $script:pc.Vazio; Travada = ($script:pc.Fab -like 'Dell*'); AntiCheat = $false } }
function Get-TamanhoHibernacao { if ($script:pc.Note) { $script:pc.Ram * 0.4GB } else { 0 } }
function Test-WindowsCompactado { $false }
function Get-ServicoBusca { @{ Existe = -not $script:pc.Vazio; Inicio = 2; Atraso = 1 } }
function Get-Velocidade { @{ Plano = 'p'; Max = $(if ($script:pc.Vazio) { $null } elseif ($script:pc.Fab -eq 'Acer') { 98 } else { 100 }); Turbo = $(if ($script:pc.Vazio) { $null } else { 2 }) } }
function Get-AppsDeFabrica { }

$falhas = 0
try {
    foreach ($l in $pcs) {
        if ($So -and $l[0] -notlike "*$So*") { continue }
        $script:pc = @{ Fab = $l[1]; Modelo = $l[2]; Note = [bool]$l[3]; Cpu = $l[4]; Nuc = $l[5]; Ram = $l[6]; Pentes = $l[7]; Placas = @($l[8] -split ';' | Where-Object { $_ }); Bus = $l[9]; Midia = $l[10]; Livre = $l[11]; Tela = $l[12]; Controle = $l[13]; Vazio = (-not $l[4]) }
        $script:hw = @{ Politica = 0; Asus = 2; Lenovo = 1; AcerFan = 0x41; AcerModo = 1; Teimoso = $false }
        $script:AcerWmi = $null; Get-ChildItem $tmp -File | Remove-Item -Force
        $err = @(); $p = $null; $r = @(); $c = $null
        try { $r = @(Get-ResumoComputador -Novo); $p = Get-PerfilComputador; $c = Get-ControleVentoinha } catch { $err += 'quebrou: ' + $_.Exception.Message }
        if ($p) {
            if ($p.Classe -ne $l[14]) { $err += "classe $($p.Classe), esperava $($l[14])" }
            if ($p.GpuDedicadaOk -ne $l[15]) { $err += "dedicada $($p.GpuDedicadaOk), esperava $($l[15])" }
        }
        if ($c.Tipo -ne $l[16]) { $err += "controle $($c.Tipo), esperava $($l[16])" }
        # cada botao precisa mudar o aparelho; e, se ele recusar, o Orbis tem de dizer que nao deu
        for ($i = 0; $i -lt $c.Niveis.Count; $i++) {
            if (-not (Set-NivelVentoinha $c.Tipo $i)) { $err += "botão $($c.Niveis[$i]) falhou" }
        }
        if ($c.Tipo -in 'Asus', 'Lenovo') {
            $script:hw.Asus = 2; $script:hw.Lenovo = 1; $antes = (Get-ControleVentoinha).Atual
            $script:hw.Asus = $(if ($script:pc.Controle -eq 'asus-vivo') { 1 } else { 2 }); $antes = (Get-ControleVentoinha).Atual
            if ((Set-RefrigeracaoJogo $true) -ne $true -or (Get-ControleVentoinha).Atual -ne 2) { $err += 'modo de jogo não ligou' }
            if ((Set-RefrigeracaoJogo $false) -ne $true -or (Get-ControleVentoinha).Atual -ne $antes) { $err += 'não voltou ao modo de antes' }
            $script:hw.Teimoso = $true; if (Set-NivelVentoinha $c.Tipo 2) { $err += 'disse que mudou sem mudar' }
        } elseif ($c.Tipo -eq 'Acer') {
            [void](Set-AcerVentoinhas AUTO); $script:hw.Teimoso = $true
            if (Set-AcerVentoinhas MAX) { $err += 'disse que ligou as ventoinhas sem ligar' }
            if (Set-AcerModo DESEMPENHO) { $err += 'disse que mudou o modo sem mudar' }
        } elseif ($null -ne (Set-RefrigeracaoJogo $true)) { $err += 'tentou um controle que este PC não tem' }
        # impacto alto: so oferece o que serve para este PC
        $im = @{}; try { foreach ($i in Get-Impactos) { $im[$i.Id] = $i } } catch { $err += 'impacto quebrou: ' + $_.Exception.Message }
        if ($im.Count -ne 7) { $err += "impacto com $($im.Count) itens" }
        $lento = $script:pc.Midia -eq 'HDD' -or $script:pc.Bus -eq 'SD' -or ($script:pc.Ram -and $script:pc.Ram -lt 8)
        $quer = @{ Busca = [bool]$lento; Compactar = ($script:pc.Livre -lt 40 -and -not $script:pc.Vazio); Integridade = (-not $script:pc.Vazio -and $script:pc.Fab -notlike 'Dell*'); Hibernacao = [bool]$script:pc.Note; Velocidade = ($script:pc.Fab -eq 'Acer') }
        foreach ($q in $quer.Keys) { if ((-not $im[$q].Motivo) -ne $quer[$q]) { $err += "$q oferecido errado: $($im[$q].Motivo)" } }
        foreach ($i in $im.Values) { if (-not $i.Risco -or -not $i.Ganho -or -not $i.Pior -or $i.Nivel -notin 'baixo', 'médio', 'alto') { $err += "$($i.Id) sem explicar risco e ganho" } }
        $op = Get-OpcoesPreparar
        if ($script:pc.Ram -and ($op.Spotify -eq 'FECHAR') -ne ($script:pc.Ram -lt 8)) { $err += 'Spotify não seguiu a memória' }
        $t = @($r | ForEach-Object { $_.T }) -join "`n"
        if ($t -match 'O\.E\.M|Default string|Unspecified|: disponível' -and $c.Tipo -in 'Windows', 'Nenhum') { $err += 'texto errado na ficha' }
        '{0}  {1,-30} {2} · {3} · {4}' -f $(if ($err.Count) { 'FALHOU' } else { 'ok    ' }), $l[0], $p.ClasseNome, $p.DiscoTipo, $c.Tipo
        foreach ($e in $err) { "          - $e" }
        if ($err.Count) { $falhas++ }
        if ($So) { $r | ForEach-Object { "          [$($_.S)] $($_.T)" } }
    }
} finally { Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue }
if ($falhas) { "$falhas computador(es) com problema"; exit 1 } else { 'Tudo certo em todos os computadores simulados' }
