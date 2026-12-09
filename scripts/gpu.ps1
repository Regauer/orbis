# ============================================================
#  PLACA DE VIDEO - escolhe qual placa cada programa usa
#  (Configuracoes > Sistema > Tela > Elementos graficos), com backup.
#  REGRAS DE SEGURANCA:
#   - So mexe se existir placa DEDICADA FUNCIONANDO e tambem a integrada
#     (notebook hibrido). So integrada ou dedicada com defeito: nao escreve nada.
#   - Nunca instala driver, nunca mexe em clock/voltagem.
#   - Tudo volta com Undo-GpuPreferencias (e no Restaurar tudo).
#  Dot-source depois do comum.ps1 e do computador.ps1.
# ============================================================

$ChaveGpuPref = 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences'
$ArqGpuBackup = Join-Path $PastaKit 'backup\gpu-preferencias.json'

function Get-SituacaoGpu {
    $p = Get-PerfilComputador
    $integrada = @($p.Gpus | Where-Object { -not $_.Dedicada -and $_.Ok })
    $s = [ordered]@{ Perfil = $p; Integrada = $(if ($integrada.Count) { $integrada[0].Nome } else { $null }); Dedicada = $null; Pode = $false; Motivo = '' }
    if ($p.GpuDedicadaOk) { $s.Dedicada = $p.GpuPrincipal }
    if ($p.GpuDedicadaDefeito -and -not $p.GpuDedicadaOk) { $s.Motivo = 'A placa dedicada está com defeito: o kit não manda nada para ela (deixaria jogos sem abrir).' }
    elseif (-not $p.GpuDedicadaOk) { $s.Motivo = 'Este PC só tem a placa integrada: não há o que escolher, e nada é alterado.' }
    elseif (-not $integrada.Count) { $s.Motivo = 'Este PC só tem a placa dedicada: tudo já roda nela.' }
    else { $s.Pode = $true }
    return [pscustomobject]$s
}

function Find-ProgramasTrabalho {
    $pf = @($env:ProgramFiles, ${env:ProgramFiles(x86)}) | Where-Object { $_ }
    $pesados = @(); $leves = @()
    $padroes = @(
        'Blender Foundation\Blender*\blender.exe', 'Blackmagic Design\DaVinci Resolve\Resolve.exe', 'obs-studio\bin\64bit\obs64.exe',
        'Adobe\Adobe Premiere Pro*\Adobe Premiere Pro.exe', 'Adobe\Adobe After Effects*\Support Files\AfterFX.exe', 'Adobe\Adobe Photoshop*\Photoshop.exe',
        'Adobe\Adobe Illustrator*\Support Files\Contents\Windows\Illustrator.exe', 'Autodesk\*\acad.exe', 'SketchUp\SketchUp*\SketchUp.exe'
    )
    foreach ($b in $pf) { foreach ($x in $padroes) { $pesados += @(Get-ChildItem -Path (Join-Path $b $x) -ErrorAction SilentlyContinue | ForEach-Object FullName) } }
    foreach ($x in 'Programs\LM Studio\LM Studio.exe', 'Programs\Ollama\ollama app.exe', 'Programs\Ollama\ollama.exe', 'CapCut\Apps\CapCut.exe', 'Programs\Jan\Jan.exe', 'Programs\GPT4All\bin\chat.exe') {
        $pesados += @(Get-ChildItem -Path (Join-Path $env:LOCALAPPDATA $x) -ErrorAction SilentlyContinue | ForEach-Object FullName)
    }
    # navegadores e Office: na integrada (economiza bateria e esquenta menos)
    foreach ($n in 'chrome.exe', 'msedge.exe', 'firefox.exe', 'brave.exe', 'opera.exe', 'WINWORD.EXE', 'EXCEL.EXE', 'POWERPNT.EXE', 'OUTLOOK.EXE', 'Zoom.exe') {
        foreach ($h in 'HKLM:', 'HKCU:') {
            try { $v = (Get-ItemProperty -Path "$h\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\$n" -ErrorAction Stop).'(default)'; if ($v -and (Test-Path -LiteralPath $v.Trim('"'))) { $leves += $v.Trim('"'); break } } catch { }
        }
    }
    return @{ Pesados = @($pesados | Select-Object -Unique); Leves = @($leves | Select-Object -Unique) }
}
function Find-ExesJogos {
    $l = @()
    foreach ($j in @(Get-MeusJogos)) { if ($j.Exe) { $l += $j.Exe } }
    # executaveis reais de alguns jogos (o .exe do atalho e so um inicializador)
    foreach ($x in @('C:\Riot Games\VALORANT\live\ShooterGame\Binaries\Win64\VALORANT-Win64-Shipping.exe')) { if (Test-Path -LiteralPath $x) { $l += $x } }
    return @($l | Where-Object { $_ -notmatch 'vconsole|launcher' } | Select-Object -Unique)
}

function Save-GpuPref([string]$exe, [string]$valor) {
    if (-not (Test-Path $ChaveGpuPref)) { New-Item -Path $ChaveGpuPref -Force | Out-Null }
    $bk = @{}; if (Test-Path $ArqGpuBackup) { try { (Get-Content $ArqGpuBackup -Raw | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $bk[$_.Name] = $_.Value } } catch { } }
    if (-not $bk.ContainsKey($exe)) {
        $antes = (Get-ItemProperty -Path $ChaveGpuPref -Name $exe -ErrorAction SilentlyContinue).$exe
        $bk[$exe] = $(if ($null -ne $antes) { [string]$antes } else { '<nada>' })
        $bk | ConvertTo-Json | Set-Content -Path $ArqGpuBackup -Encoding UTF8
    }
    Set-ItemProperty -Path $ChaveGpuPref -Name $exe -Value $valor -Type String
}

# Area = Jogos | Trabalho
function Set-GpuPreferencias([string]$Area) {
    $s = Get-SituacaoGpu
    $r = @()
    if (-not $s.Pode) { return @([pscustomobject]@{ T = $s.Motivo; S = 'info' }, [pscustomobject]@{ T = 'Nada foi alterado.'; S = 'ok' }) }
    if ($Area -eq 'Jogos') {
        $exes = Find-ExesJogos
        foreach ($e in $exes) { try { Save-GpuPref $e 'GpuPreference=2;'; $r += [pscustomobject]@{ T = ('{0} → placa dedicada' -f [IO.Path]::GetFileNameWithoutExtension($e)); S = 'ok' } } catch { } }
        if (-not $exes.Count) { $r += [pscustomobject]@{ T = 'Nenhum jogo encontrado para configurar'; S = 'info' } }
        $r += [pscustomobject]@{ T = 'Jogue na tomada: na bateria a placa dedicada perde força'; S = 'info' }
    } else {
        $pr = Find-ProgramasTrabalho
        foreach ($e in $pr.Pesados) { try { Save-GpuPref $e 'GpuPreference=2;'; $r += [pscustomobject]@{ T = ('{0} → placa dedicada (pesado: vídeo, 3D ou IA)' -f [IO.Path]::GetFileNameWithoutExtension($e)); S = 'ok' } } catch { } }
        if ($s.Perfil.Notebook) {
            foreach ($e in $pr.Leves) { try { Save-GpuPref $e 'GpuPreference=1;'; $r += [pscustomobject]@{ T = ('{0} → placa integrada (mais bateria, menos calor)' -f [IO.Path]::GetFileNameWithoutExtension($e)); S = 'ok' } } catch { } }
        }
        if (-not $r.Count) { $r += [pscustomobject]@{ T = 'Nenhum programa conhecido para configurar'; S = 'info' } }
    }
    $r += [pscustomobject]@{ T = 'Vale na próxima vez que cada programa abrir. Para desfazer: Voltar como era.'; S = 'info' }
    return $r
}
function Undo-GpuPreferencias {
    if (-not (Test-Path $ArqGpuBackup)) { return @([pscustomobject]@{ T = 'Nada para desfazer na placa de vídeo'; S = 'info' }) }
    $n = 0
    try {
        (Get-Content $ArqGpuBackup -Raw | ConvertFrom-Json).PSObject.Properties | ForEach-Object {
            if ($_.Value -eq '<nada>') { Remove-ItemProperty -Path $ChaveGpuPref -Name $_.Name -ErrorAction SilentlyContinue }
            else { Set-ItemProperty -Path $ChaveGpuPref -Name $_.Name -Value $_.Value -Type String }
            $n++
        }
        Remove-Item $ArqGpuBackup -Force
    } catch { return @([pscustomobject]@{ T = 'Não consegui desfazer: ' + $_.Exception.Message; S = 'aviso' }) }
    return @([pscustomobject]@{ T = ('Placa de vídeo: {0} programa(s) voltaram a ser escolhidos pelo Windows' -f $n); S = 'ok' })
}
function Get-RelatorioGpu([string]$Area) {
    $s = Get-SituacaoGpu
    $r = @()
    if ($s.Integrada) { $r += [pscustomobject]@{ T = 'Integrada: ' + $s.Integrada; S = 'ok' } }
    if ($s.Dedicada) { $r += [pscustomobject]@{ T = 'Dedicada: ' + $s.Dedicada; S = 'ok' } }
    if ($s.Perfil.GpuDedicadaDefeito) { $r += [pscustomobject]@{ T = 'Placa dedicada com defeito (o Windows não consegue usá-la)'; S = 'aviso' } }
    if (-not $s.Pode) { $r += [pscustomobject]@{ T = $s.Motivo; S = 'info' }; return $r }
    if ($Area -eq 'Jogos') { $r += [pscustomobject]@{ T = ('{0} jogo(s) podem ser mandados para a placa dedicada' -f @(Find-ExesJogos).Count); S = 'info' } }
    else {
        $pr = Find-ProgramasTrabalho
        $r += [pscustomobject]@{ T = ('{0} programa(s) pesados (vídeo, 3D, IA local) → placa dedicada' -f $pr.Pesados.Count); S = 'info' }
        if ($s.Perfil.Notebook) { $r += [pscustomobject]@{ T = ('{0} programa(s) leves (navegador, Office) → integrada, para durar mais a bateria' -f $pr.Leves.Count); S = 'info' } }
    }
    if (Test-Path $ArqGpuBackup) { $r += [pscustomobject]@{ T = 'Já aplicado antes (dá para desfazer)'; S = 'info' } }
    return $r
}
