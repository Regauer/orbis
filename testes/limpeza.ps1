# Confere se a limpeza e o fechamento de programas dizem a verdade
# Orbis - Copyright (C) 2026 Nícolas Regauer de Souza. Todos os direitos reservados (veja LICENSE)
# Usa só uma pasta de mentira criada aqui: nada seu é apagado nem fechado
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'scripts\comum.ps1')
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'scripts\trabalho.ps1')
$base = Join-Path $env:TEMP ('orbis-limpeza-' + $PID); $t = Join-Path $base 'temp'; $fora = Join-Path $base 'importante'
New-Item -ItemType Directory -Force "$t\sub", $fora | Out-Null
$script:falhas = 0
function Ver([string]$nome, [bool]$ok, $extra = '') { if (-not $ok) { $script:falhas++ }; '{0}  {1}  {2}' -f $(if ($ok) { 'ok    ' } else { 'FALHOU' }), $nome, $extra }
function Criar([string]$f, [int]$kb, [int]$dias = 5) { [IO.File]::WriteAllBytes($f, (New-Object byte[] ($kb * 1KB))); [IO.File]::SetLastWriteTime($f, (Get-Date).AddDays(-$dias)) }
$h = $null; $procs = @()
try {
    Criar "$t\velho.tmp" 4096; Criar "$t\sub\velho2.tmp" 2048; Criar "$t\novo.tmp" 1024 0
    Criar "$t\leitura.tmp" 1024; (Get-Item "$t\leitura.tmp").IsReadOnly = $true
    Criar "$fora\foto.jpg" 1024
    & cmd /c mklink /J "$t\atalho" "$fora" | Out-Null
    # arquivo que diz ter 500 MB e ocupa quase nada
    Criar "$t\oco.tmp" 0; & fsutil sparse setflag "$t\oco.tmp" | Out-Null
    $fs = [IO.File]::OpenWrite("$t\oco.tmp"); $fs.SetLength(500MB); $fs.Close(); [IO.File]::SetLastWriteTime("$t\oco.tmp", (Get-Date).AddDays(-5))
    $m = (Soma-Pasta $t 1) / 1MB
    Ver 'mede o que ocupa, não o que o arquivo diz' ($m -gt 6.9 -and $m -lt 8) ('{0:N1} MB' -f $m)
    Criar "$t\preso.tmp" 3072; $h = [IO.File]::Open("$t\preso.tmp", 'Open', 'Read', 'None')
    $env:TEMP = $t; $rTemp = Join-Path $base 'windows'; New-Item -ItemType Directory -Force "$rTemp\Temp" | Out-Null; $env:SystemRoot = $rTemp
    $r = @(Invoke-Faxina 'Temp'); $env:SystemRoot = $env:windir
    $txt = ($r | ForEach-Object { $_.T }) -join ' | '
    Ver 'apagou os velhos, inclusive só-leitura' (-not (Test-Path "$t\velho.tmp") -and -not (Test-Path "$t\sub\velho2.tmp") -and -not (Test-Path "$t\leitura.tmp"))
    Ver 'não tocou no arquivo novo' (Test-Path "$t\novo.tmp")
    Ver 'não entrou no atalho para outra pasta' (Test-Path "$fora\foto.jpg")
    Ver 'avisou do arquivo preso' (@($r | Where-Object { $_.S -eq 'aviso' -and $_.T -match '3 MB ficaram' }).Count -eq 1) $txt
    $h.Close(); $h = $null
    $r2 = @(Invoke-Faxina 'Temp'); Ver 'limpou o resto depois de solto' (@($r2 | Where-Object { $_.S -eq 'aviso' }).Count -eq 0 -and -not (Test-Path "$t\preso.tmp"))
    $r3 = @(Invoke-Faxina 'Temp'); Ver 'com tudo limpo, não inventa número' ($r3[0].T -match 'Nada foi liberado')

    # programas de mentira: um fecha; o outro alguem abre de novo
    Copy-Item "$env:windir\System32\PING.EXE" "$base\OrbisFecha.exe"; Copy-Item "$env:windir\System32\PING.EXE" "$base\OrbisVolta.exe"
    $procs += Start-Process "$base\OrbisFecha.exe" '-n 60 127.0.0.1' -WindowStyle Hidden -PassThru
    $procs += Start-Process "$base\OrbisVolta.exe" '-n 60 127.0.0.1' -WindowStyle Hidden -PassThru
    $guarda = Start-Process powershell -WindowStyle Hidden -PassThru -ArgumentList '-NoProfile', '-Command', "Wait-Process -Id $($procs[1].Id); Start-Process '$base\OrbisVolta.exe' '-n 20 127.0.0.1' -WindowStyle Hidden"
    Start-Sleep 3
    $f = Stop-Programas (Get-Process OrbisFecha, OrbisVolta)
    Ver 'diz que fechou só o que fechou' (($f.Fechados -join ',') -eq 'OrbisFecha') ('fechados: ' + ($f.Fechados -join ', '))
    Ver 'avisa do que voltou sozinho' (($f.Ficaram -join ',') -eq 'OrbisVolta') ('continuam: ' + ($f.Ficaram -join ', '))
} finally {
    if ($h) { $h.Close() }
    Get-Process OrbisFecha, OrbisVolta -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    Start-Sleep 1
    if (Test-Path "$t\atalho") { [IO.Directory]::Delete("$t\atalho") }
    Remove-Item $base -Recurse -Force -ErrorAction SilentlyContinue
}
if ($script:falhas) { "$($script:falhas) teste(s) falharam"; exit 1 } else { 'Limpeza verdadeira: tudo conferido' }
