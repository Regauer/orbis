# ============================================================
#  LIMPEZA SEGURA - apaga so arquivos temporarios com mais de
#  2 dias (pastas TEMP). Nao mexe em cache de shaders dos jogos
#  (apagar isso causa travadinhas), nem em Downloads/Documentos.
# ============================================================

. (Join-Path $PSScriptRoot 'comum.ps1')
Write-Host "===== LIMPEZA SEGURA =====" -ForegroundColor Cyan

$pastas = @((Join-Path $LocalApp 'Temp'), "$env:SystemRoot\Temp") | Select-Object -Unique
$limite = (Get-Date).AddDays(-2)
$alvos = @()
foreach ($p in $pastas) {
    if (Test-Path $p) {
        $alvos += @(Get-ChildItem -Path $p -Recurse -File -Force -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime -lt $limite })
    }
}
$total = ($alvos | Measure-Object Length -Sum).Sum
Write-Host "Onde: pastas de arquivos temporários do Windows e do usuário"
Write-Host ("Arquivos temporários com mais de 2 dias: {0} ({1:N0} MB)" -f $alvos.Count, ($total / 1MB))
if ($alvos.Count -eq 0) { Write-Host "Nada para limpar: já está tudo em dia." -ForegroundColor Green; return }
if (-not (Confirmar "Apagar esses arquivos temporários?")) { Write-Host "Nada apagado." -ForegroundColor Yellow; return }

$ok = 0; $liberado = 0
foreach ($a in $alvos) {
    try { $tam = $a.Length; Remove-Item -LiteralPath $a.FullName -Force -ErrorAction Stop; $ok++; $liberado += $tam } catch { }   # em uso: pula
}
Write-Host ("Apagados {0} arquivos, {1:N0} MB liberados. (os que estavam em uso foram pulados)" -f $ok, ($liberado / 1MB)) -ForegroundColor Green
