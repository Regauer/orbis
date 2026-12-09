param([ValidateSet('DESEMPENHO', 'FRESCO', 'NORMAL')][string]$Perfil = 'DESEMPENHO')

# ============================================================
#  Troca rapida de perfil de energia (usado pelos botoes do hub).
#  DESEMPENHO / FRESCO = plano do kit | NORMAL = plano do Windows
# ============================================================

. (Join-Path $PSScriptRoot 'comum.ps1')
if ($Perfil -eq 'NORMAL') {
    if (Set-PlanoNormal) { "OK: plano normal do Windows ativo." } else { "ERRO: nao consegui ativar o plano normal." }
} else {
    if (Set-PerfilEnergia $Perfil -Silencioso) { "OK: perfil $Perfil ativo." } else { "ERRO: nao consegui ativar o perfil $Perfil." }
}
