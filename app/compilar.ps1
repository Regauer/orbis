# Compila o Orbis.exe com o compilador que já vem no Windows
# Orbis - Copyright (C) 2026 Nícolas Regauer de Souza. Todos os direitos reservados (veja LICENSE)
$pasta = Split-Path -Parent $PSScriptRoot
$csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (-not (Test-Path $csc)) { $csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework\v4.0.30319\csc.exe' }
if (-not (Test-Path $csc)) { Write-Host 'Compilador do .NET Framework 4 não encontrado.' -ForegroundColor Red; exit 1 }
$saida = Join-Path $pasta 'Orbis.exe'
& $csc /nologo /target:winexe /optimize+ "/out:$saida" "/win32icon:$(Join-Path $PSScriptRoot 'otimizador.ico')" "/win32manifest:$(Join-Path $PSScriptRoot 'lancador.manifest')" /r:System.Windows.Forms.dll (Join-Path $PSScriptRoot 'lancador.cs')
if ($LASTEXITCODE -eq 0) { Write-Host "Pronto: $saida" -ForegroundColor Green } else { Write-Host 'A compilação falhou.' -ForegroundColor Red; exit 1 }