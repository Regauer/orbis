# Troca o perfil de energia
# Orbis - Copyright (C) 2026 Nícolas Regauer de Souza. Todos os direitos reservados (veja LICENSE)
param([ValidateSet('DESEMPENHO', 'FRESCO', 'NORMAL')][string]$Perfil = 'DESEMPENHO')


. (Join-Path $PSScriptRoot 'comum.ps1')
if ($Perfil -eq 'NORMAL') {
    if (Set-PlanoNormal) { "OK: plano normal do Windows ativo." } else { "ERRO: nao consegui ativar o plano normal." }
} else {
    if (Set-PerfilEnergia $Perfil -Silencioso) { "OK: perfil $Perfil ativo." } else { "ERRO: nao consegui ativar o perfil $Perfil." }
}
