param([Parameter(Mandatory = $true)][string]$Ini)

# ============================================================
#  Ajuste do Fortnite (GameUserSettings.ini) - chamado pelo otimizar.ps1
#  Faz backup antes. Tela cheia, VSync off e 1280x720 mantendo a
#  mesma carga 3D (o HUD fica mais leve para a placa integrada).
# ============================================================

. (Join-Path $PSScriptRoot 'comum.ps1')

function Get-IniVal([string]$texto, [string]$chave) {
    $m = [regex]::Match($texto, '(?m)^' + [regex]::Escape($chave) + '=([^\r\n]*)')
    if ($m.Success) { return $m.Groups[1].Value }
    return $null
}
function Set-IniVal([string]$texto, [string]$chave, [string]$valor) {
    [regex]$rx = '(?m)^(' + [regex]::Escape($chave) + ')=[^\r\n]*'
    return $rx.Replace($texto, ('${1}=' + $valor), 1)
}

try {
    New-Item -ItemType Directory -Force -Path $PastaBackup | Out-Null
    if (-not (Test-Path $ArqIniOriginal)) { Copy-Item -Path $Ini -Destination $ArqIniOriginal -Force }
    $copiaData = Join-Path $PastaBackup ("GameUserSettings.ini." + (Get-Date -Format "yyyyMMdd-HHmmss"))
    Copy-Item -Path $Ini -Destination $copiaData -Force
    Log ("    Backup salvo em: " + $copiaData)

    $bytes = [System.IO.File]::ReadAllBytes($Ini)
    $offset = 0
    if ($bytes.Length -ge 2 -and $bytes[0] -eq 0xFF -and $bytes[1] -eq 0xFE) { $enc = [System.Text.Encoding]::Unicode; $offset = 2 }
    elseif ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) { $enc = New-Object System.Text.UTF8Encoding($false); $offset = 3 }
    else { $enc = [System.Text.Encoding]::GetEncoding(28591) }
    $texto = $enc.GetString($bytes, $offset, $bytes.Length - $offset)
    $original = $texto

    $w = Get-IniVal $texto 'ResolutionSizeX'
    $h = Get-IniVal $texto 'ResolutionSizeY'
    $q = Get-IniVal $texto 'sg.ResolutionQuality'
    Log ("    Atual: {0}x{1}, resolucao 3D {2}%" -f $w, $h, $q)

    foreach ($k in @('FullscreenMode', 'LastConfirmedFullscreenMode', 'PreferredFullscreenMode')) { $texto = Set-IniVal $texto $k '0' }
    $texto = Set-IniVal $texto 'bUseVSync' 'False'
    $texto = Set-IniVal $texto 'bShowFPS' 'True'

    if ($w -and $h -and $q) {
        $wi = [int]$w; $hi = [int]$h; $qd = [double]$q
        if ($wi -gt 1280 -and [math]::Abs(($wi / $hi) - (16 / 9)) -lt 0.02) {
            $novaQ = [int][math]::Floor($qd * $wi / 1280)
            if ($novaQ -gt 100) { $novaQ = 100 }
            if ($novaQ -lt 25) { $novaQ = 25 }
            $dw = [int][math]::Floor(1280 * $novaQ / 100)
            $dh = [int][math]::Floor(720 * $novaQ / 100)
            $texto = Set-IniVal $texto 'ResolutionSizeX' '1280'
            $texto = Set-IniVal $texto 'ResolutionSizeY' '720'
            $texto = Set-IniVal $texto 'LastUserConfirmedResolutionSizeX' '1280'
            $texto = Set-IniVal $texto 'LastUserConfirmedResolutionSizeY' '720'
            $texto = Set-IniVal $texto 'sg.ResolutionQuality' ([string]$novaQ)
            $texto = Set-IniVal $texto 'NeverUpscaledResolutionQuality' ([string]$novaQ + '.000000')
            $texto = Set-IniVal $texto 'DesiredScreenWidth' ([string]$dw)
            $texto = Set-IniVal $texto 'DesiredScreenHeight' ([string]$dh)
            $texto = Set-IniVal $texto 'LastUserConfirmedDesiredScreenWidth' ([string]$dw)
            $texto = Set-IniVal $texto 'LastUserConfirmedDesiredScreenHeight' ([string]$dh)
            Log ("    Novo: 1280x720 tela cheia, resolucao 3D {0}% (~{1}x{2})" -f $novaQ, $dw, $dh) "Green"
        } else {
            Log "    Resolucao mantida (ja esta em 1280 ou menos, ou nao e 16:9)." "Gray"
        }
    }

    if ($texto -ne $original) {
        $item = Get-Item $Ini
        $ro = $item.IsReadOnly
        if ($ro) { $item.IsReadOnly = $false }
        $corpo = $enc.GetBytes($texto)
        $saida = New-Object byte[] ($offset + $corpo.Length)
        if ($offset -gt 0) { [Array]::Copy($bytes, 0, $saida, 0, $offset) }
        [Array]::Copy($corpo, 0, $saida, $offset, $corpo.Length)
        [System.IO.File]::WriteAllBytes($Ini, $saida)
        if ($ro) { (Get-Item $Ini).IsReadOnly = $true }
        Log "    GameUserSettings.ini atualizado." "Green"
    } else {
        Log "    Nada a mudar - o Fortnite ja estava ajustado." "Gray"
    }
    Log "    Dica: no jogo use Modo de Renderizacao 'Desempenho' - e o mais leve para placa integrada." "DarkGray"
} catch {
    Log ("    ERRO no Fortnite: " + $_.Exception.Message) "Red"
}
