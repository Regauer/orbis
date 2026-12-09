# ============================================================
#  MENU do Otimizador Gamer
# ============================================================

. (Join-Path $PSScriptRoot 'comum.ps1')

function Rodar([string]$arq) {
    $c = Join-Path $PSScriptRoot $arq
    if (Test-Path $c) { & $c } else { Write-Host ("Arquivo faltando: " + $arq) -ForegroundColor Red }
    Write-Host ""
    Read-Host "Enter para voltar ao menu" | Out-Null
}

while ($true) {
    Clear-Host
    Write-Host "==============================================" -ForegroundColor Cyan
    Write-Host "            OTIMIZADOR GAMER  v2" -ForegroundColor Cyan
    Write-Host "==============================================" -ForegroundColor Cyan
    try {
        $ativo = (& powercfg /getactivescheme) -join ' '
        $nomePlano = if ($ativo -match '\(([^)]+)\)') { $Matches[1] } else { '?' }
        Write-Host ("  Plano de energia: " + $nomePlano)
        $vid = @(Get-PnpDevice -Class Display -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'OK' } | Select-Object -ExpandProperty FriendlyName)
        Write-Host ("  Vídeo em uso    : " + ($vid -join ', '))
        $temps = @(Get-TempZonas)
        if ($temps.Count -gt 0) { Write-Host ("  Temperatura     : {0} C (sensor ACPI; o NitroSense mostra a da CPU)" -f ($temps | Measure-Object -Maximum).Maximum) }
    } catch { }
    Write-Host ""
    Write-Host "  1) Diagnóstico geral do PC         (só lê, não muda nada)"
    Write-Host "  2) Diagnóstico da GPU NVIDIA       (só lê, não muda nada)"
    Write-Host "  3) OTIMIZAR o Windows para jogos   (reversivel)"
    Write-Host "  4) MODO JOGO - rode antes de jogar (qualquer jogo)"
    Write-Host "  5) Ver jogos instalados"
    Write-Host "  6) Limpeza segura de temporários"
    Write-Host "  7) RESTAURAR tudo como era antes"
    Write-Host "  0) Sair"
    Write-Host ""
    $op = Read-Host "Escolha"
    switch ($op.Trim()) {
        '1' { Rodar 'diagnostico.ps1' }
        '2' { Rodar 'diagnostico-gpu.ps1' }
        '3' { Rodar 'otimizar.ps1' }
        '4' { Rodar 'modo-jogo.ps1' }
        '5' {
            Get-JogosInstalados | Sort-Object Loja, Nome | Format-Table Loja, Nome, Processo -AutoSize | Out-Host
            Write-Host "O MODO JOGO reconhece esses jogos (e Fortnite, CS2, VALORANT, Roblox, Minecraft, LoL, Rocket League, GTA V)."
            Read-Host "Enter para voltar" | Out-Null
        }
        '6' { Rodar 'limpeza.ps1' }
        '7' { Rodar 'restaurar.ps1' }
        '0' { return }
        default { }
    }
}
