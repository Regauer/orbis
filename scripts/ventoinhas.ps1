# Controle de ventoinhas por fabricante
# Orbis - Copyright (C) 2026 Nícolas Regauer de Souza. Todos os direitos reservados (veja LICENSE)

$ArqPoliticaOriginal = Join-Path $PastaBackup 'refrigeracao-original.txt'
$ArqModoFabricante = Join-Path $PastaBackup 'modo-fabricante-original.txt'
$GuidSubCpu = '54533251-82be-4824-96c1-47b60b740d00'
$GuidPolitica = '94d3a615-a899-4ac5-ae2b-e4d8f634367f'

$AppsVentoinha = @(
    @{ Nome = 'NitroSense'; Appx = '*NitroSense*' }, @{ Nome = 'PredatorSense'; Appx = '*PredatorSense*' },
    @{ Nome = 'Armoury Crate'; Appx = '*ArmouryCrate*' }, @{ Nome = 'Lenovo Vantage'; Appx = '*LenovoCompanion*' },
    @{ Nome = 'Lenovo Vantage'; Appx = '*LenovoVantage*' }, @{ Nome = 'OMEN Gaming Hub'; Appx = '*OMENCommandCenter*' },
    @{ Nome = 'MSI Center'; Appx = '*MSICenter*' }, @{ Nome = 'Alienware Command Center'; Appx = '*AWCC*' },
    @{ Nome = 'Dell Power Manager'; Appx = '*DellPowerManager*' }
)

function Get-AppVentoinha {
    foreach ($a in $AppsVentoinha) {
        $p = Get-AppxPackage -Name $a.Appx -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($p) { return [pscustomobject]@{ Nome = $a.Nome; Abrir = ('shell:AppsFolder\' + $p.PackageFamilyName + '!App') } }
    }
    return $null
}

function Get-LenovoGameZone { try { Get-CimInstance -Namespace root/WMI -ClassName LENOVO_GAMEZONE_DATA -ErrorAction Stop | Select-Object -First 1 } catch { $null } }
function Get-AsusAtk { try { Get-CimInstance -Namespace root/WMI -ClassName AsusAtkWmi_WMNB -ErrorAction Stop | Select-Object -First 1 } catch { $null } }

# ASUS: a politica termica fica em um destes dispositivos, conforme o modelo
function Get-AsusDispositivoTermico($atk) {
    foreach ($id in 0x00120075, 0x00110019) {
        try {
            $r = [uint32](Invoke-CimMethod -InputObject $atk -MethodName DSTS -Arguments @{ Device_ID = [uint32]$id } -ErrorAction Stop).device_status
            if ($r -band 0x10000) { return @{ Id = $id; Atual = [int]($r -band 0xFF) } }
        } catch { }
    }
    return $null
}

# codigo de cada nivel, na ordem Silencioso, Equilibrado, Turbo
function Get-AsusCodigos([int]$Id) { if ($Id -eq 0x00110019) { return @(1, 0, 2) } else { return @(2, 0, 1) } }

function Get-PoliticaRefrigeracao {
    $q = (& powercfg /qh SCHEME_CURRENT $GuidSubCpu $GuidPolitica 2>$null) -join "`n"
    # 1a linha "...: 0x0000000N" = valor na tomada
    $m = [regex]::Match($q, '(?m):\s*0x([0-9a-fA-F]{8})\s*$')
    if ($m.Success) { return [Convert]::ToInt32($m.Groups[1].Value, 16) }
    return $null
}

# Descobre o que este PC oferece. Niveis = nomes mostrados nos botoes
function Get-ControleVentoinha {
    $app = Get-AppVentoinha
    if (Get-AcerWmi) {
        $st = Get-AcerStatus; $i = 0
        if ($st.Ventoinha -eq 'Maximo') { $i = 3 } elseif ($st.Ventoinha -eq 'Personalizado') { $n = 50; try { $n = [int](Get-Content (Join-Path $PastaBackup 'ventoinha-nivel.txt') -ErrorAction Stop) } catch { }; $i = $(if ($n -ge 70) { 2 } else { 1 }) }
        return [pscustomobject]@{ Tipo = 'Acer'; Niveis = @('Auto', '50%', '70%', 'Máximo'); Atual = $i; App = $app; Dica = 'Nível fixo das ventoinhas. No Auto o notebook decide.' }
    }
    $lz = Get-LenovoGameZone
    if ($lz) {
        $m = 2; try { $m = [int](Invoke-CimMethod -InputObject $lz -MethodName GetSmartFanMode -ErrorAction Stop).Data } catch { }
        return [pscustomobject]@{ Tipo = 'Lenovo'; Niveis = @('Silencioso', 'Equilibrado', 'Desempenho'); Atual = [Math]::Max(0, [Math]::Min(2, $m - 1)); App = $app; Dica = 'Modo de refrigeração da Lenovo (o mesmo do Fn+Q).' }
    }
    $atk = Get-AsusAtk
    if ($atk) {
        $d = Get-AsusDispositivoTermico $atk
        if ($d) {
            $i = [Array]::IndexOf((Get-AsusCodigos $d.Id), $d.Atual); if ($i -lt 0) { $i = 1 }
            return [pscustomobject]@{ Tipo = 'Asus'; Niveis = @('Silencioso', 'Equilibrado', 'Turbo'); Atual = $i; App = $app; Dica = 'Modo de refrigeração da ASUS (o mesmo do Fn+F5).' }
        }
    }
    $pol = Get-PoliticaRefrigeracao
    if ($null -ne $pol) {
        return [pscustomobject]@{ Tipo = 'Windows'; Niveis = @('Silenciosa', 'Ventoinha primeiro'); Atual = $(if ($pol -eq 1) { 1 } else { 0 }); App = $app; Dica = 'Política de refrigeração do Windows: "ventoinha primeiro" liga a ventoinha antes de reduzir a velocidade do processador.' }
    }
    return [pscustomobject]@{ Tipo = 'Nenhum'; Niveis = @(); Atual = 0; App = $app; Dica = '' }
}

function Set-NivelVentoinha([string]$Tipo, [int]$Indice) {
    switch ($Tipo) {
        'Acer' {
            if ($Indice -eq 0) { return (Set-AcerVentoinhas AUTO) }
            if ($Indice -eq 3) { return (Set-AcerVentoinhas MAX) }
            return (Set-AcerVentoinhaNivel $(if ($Indice -eq 1) { 50 } else { 70 }))
        }
        'Lenovo' {
            $lz = Get-LenovoGameZone; if (-not $lz) { return $false }
            try { [void](Invoke-CimMethod -InputObject $lz -MethodName SetSmartFanMode -Arguments @{ Data = [uint32]($Indice + 1) } -ErrorAction Stop); Start-Sleep -Milliseconds 300; return ([int](Invoke-CimMethod -InputObject $lz -MethodName GetSmartFanMode -ErrorAction Stop).Data -eq ($Indice + 1)) } catch { return $false }
        }
        'Asus' {
            $atk = Get-AsusAtk; if (-not $atk) { return $false }
            $d = Get-AsusDispositivoTermico $atk; if (-not $d) { return $false }
            $v = (Get-AsusCodigos $d.Id)[$Indice]
            try { [void](Invoke-CimMethod -InputObject $atk -MethodName DEVS -Arguments @{ Device_ID = [uint32]$d.Id; Control_status = [uint32]$v } -ErrorAction Stop); Start-Sleep -Milliseconds 300; return ((Get-AsusDispositivoTermico $atk).Atual -eq $v) } catch { return $false }
        }
        'Windows' {
            $atual = Get-PoliticaRefrigeracao
            if (-not (Test-Path $ArqPoliticaOriginal) -and $null -ne $atual) { New-Item -ItemType Directory -Force -Path $PastaBackup | Out-Null; Set-Content $ArqPoliticaOriginal $atual -Encoding ASCII }
            & powercfg /setacvalueindex SCHEME_CURRENT $GuidSubCpu $GuidPolitica $Indice 2>$null | Out-Null
            & powercfg /setdcvalueindex SCHEME_CURRENT $GuidSubCpu $GuidPolitica $Indice 2>$null | Out-Null
            & powercfg /setactive SCHEME_CURRENT 2>$null | Out-Null
            return ((Get-PoliticaRefrigeracao) -eq $Indice)
        }
    }
    return $false
}

# ASUS e Lenovo: modo mais forte durante o jogo e, no fim, o modo que a pessoa usava
# Devolve $null quando o PC nao tem esse controle
function Set-RefrigeracaoJogo([bool]$Jogo) {
    if (Get-AcerWmi) { return $null }
    if (-not $Jogo -and -not (Test-Path $ArqModoFabricante)) { return $null }
    $c = Get-ControleVentoinha
    if ($c.Tipo -notin 'Asus', 'Lenovo') { return $null }
    if ($Jogo) {
        if (-not (Test-Path $ArqModoFabricante)) { New-Item -ItemType Directory -Force -Path $PastaBackup | Out-Null; Set-Content $ArqModoFabricante $c.Atual -Encoding ASCII }
        return (Set-NivelVentoinha $c.Tipo 2)
    }
    $n = 1; try { $n = [Math]::Max(0, [Math]::Min(2, [int](Get-Content $ArqModoFabricante -ErrorAction Stop))) } catch { }
    $ok = Set-NivelVentoinha $c.Tipo $n
    if ($ok) { Remove-Item $ArqModoFabricante -Force -ErrorAction SilentlyContinue }
    return $ok
}
# Confere no aparelho se o perfil pegou mesmo
function Test-PerfilAplicado([string]$Perfil) {
    if ((Get-PerfilAtual) -ne $Perfil) { return $false }
    if (Get-AcerWmi) {
        $s = Get-AcerStatus
        if ($Perfil -eq 'DESEMPENHO') { return ($s.Modo -eq 'Desempenho' -and $s.Ventoinha -eq 'Maximo') }
        return ($s.Modo -eq 'Equilibrado' -and $s.Ventoinha -eq 'Auto')
    }
    $c = Get-ControleVentoinha
    if ($Perfil -eq 'DESEMPENHO' -and $c.Tipo -in 'Asus', 'Lenovo') { return ($c.Atual -eq 2) }
    return $true
}

# Usado pelo Restaurar e pelo "ao sair, voltar ao normal"
function Reset-Ventoinhas {
    if (Get-AcerWmi) { [void](Set-AcerVentoinhas AUTO) }
    elseif (Test-Path $ArqModoFabricante) { [void](Set-RefrigeracaoJogo $false) }
    elseif (Get-LenovoGameZone) { [void](Set-NivelVentoinha 'Lenovo' 1) }
    elseif (Get-AsusAtk) { [void](Set-NivelVentoinha 'Asus' 1) }
    if (Test-Path $ArqPoliticaOriginal) {
        $v = [int](Get-Content $ArqPoliticaOriginal)
        & powercfg /setacvalueindex SCHEME_CURRENT $GuidSubCpu $GuidPolitica $v 2>$null | Out-Null
        & powercfg /setdcvalueindex SCHEME_CURRENT $GuidSubCpu $GuidPolitica $v 2>$null | Out-Null
        & powercfg /setactive SCHEME_CURRENT 2>$null | Out-Null
        Remove-Item $ArqPoliticaOriginal -Force -ErrorAction SilentlyContinue
    }
}
