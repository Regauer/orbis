# ============================================================
#  AJUSTES EXTRAS - opcionais, risco baixo, todos reversiveis
#  pelo "Restaurar tudo". Cada um pergunta antes.
# ============================================================

. (Join-Path $PSScriptRoot 'comum.ps1')
$ArqDefender = Join-Path $PastaBackup 'defender-exclusoes.txt'
New-Item -ItemType Directory -Force -Path $PastaBackup | Out-Null

Log ""
Log ("===== AJUSTES EXTRAS - " + (Get-Date -Format "yyyy-MM-dd HH:mm:ss") + " =====") "Cyan"
Write-Host "Cada ajuste explica o que faz e o risco. Responda S ou Enter (pula)." -ForegroundColor Yellow

# ---------- 1) prioridade alta ----------
Titulo "[1] Prioridade ALTA para os jogos  (risco: baixo)"
Write-Host "    O Windows passa a abrir Fortnite, Roblox e CS2 sempre em prioridade Alta:"
Write-Host "    quando a CPU estiver disputada, o jogo vem primeiro. Funciona mesmo com anti-cheat,"
Write-Host "    porque e o próprio Windows que aplica ao abrir o jogo (não mexe no jogo)."
Write-Host "    Risco: se a CPU estiver no limite, o Discord pode picotar um pouco. Nunca usa 'Tempo real'."
if (Confirmar "    Aplicar?") {
    $ifeo = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options'
    foreach ($exe in @('FortniteClient-Win64-Shipping.exe', 'RobloxPlayerBeta.exe', 'cs2.exe')) {
        try { Set-RegComBackup "$ifeo\$exe\PerfOptions" 'CpuPriorityClass' 3 'DWord'; Log ("    OK   " + $exe + " -> prioridade Alta") "Green" }
        catch { Log ("    ERRO em " + $exe + ": " + $_.Exception.Message) "Red" }
    }
    Log "    Vale a partir da proxima vez que abrir o jogo." "DarkGray"
}

# ---------- 2) agendador multimidia ----------
Titulo "[2] Agendador de jogos do Windows  (risco: muito baixo)"
Write-Host "    Ajusta o agendador multimidia (MMCSS) do Windows: reserva menos CPU para tarefas"
Write-Host "    de fundo (20% -> 10%), marca a categoria 'Games' com prioridade alta e tira o"
Write-Host "    limite de rede para multimidia. São valores oficiais do próprio Windows."
if (Confirmar "    Aplicar?") {
    try {
        $sp = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'
        Set-RegComBackup $sp 'SystemResponsiveness' 10 'DWord'
        Set-RegComBackup $sp 'NetworkThrottlingIndex' ([int]-1) 'DWord'   # 0xFFFFFFFF = sem limite
        $g = "$sp\Tasks\Games"
        Set-RegComBackup $g 'GPU Priority' 8 'DWord'
        Set-RegComBackup $g 'Priority' 6 'DWord'
        Set-RegComBackup $g 'Scheduling Category' 'High' 'String'
        Set-RegComBackup $g 'SFIO Priority' 'High' 'String'
        Log "    OK   Agendador ajustado para jogos (vale depois de reiniciar)" "Green"
    } catch { Log ("    ERRO: " + $_.Exception.Message) "Red" }
}

# ---------- 3) antivirus x pasta do jogo ----------
Titulo "[3] Antivirus nao escaneia a pasta do Fortnite  (risco: baixo)"
Write-Host "    O Fortnite lê arquivos enormes enquanto você joga. O Windows Defender escaneando"
Write-Host "    esses arquivos pode causar travadinhas ao carregar mapa/skins."
Write-Host "    Risco: arquivos DENTRO dessa pasta não são verificados. Os arquivos do Fortnite vem"
Write-Host "    da Epic e são checados por ela; o resto do PC continua protegido normalmente."
$pastas = @(Get-JogosInstalados | Where-Object { $_.Nome -match '^Fortnite' -and $_.Pasta -and (Test-Path $_.Pasta) } | Select-Object -ExpandProperty Pasta -Unique)
if ($pastas.Count -eq 0) {
    Write-Host "    Fortnite não encontrado; pulado." -ForegroundColor DarkGray
} else {
    Write-Host ("    Pasta: " + ($pastas -join ' ; '))
    if (Confirmar "    Aplicar?") {
        foreach ($p in $pastas) {
            try {
                $ja = @((Get-MpPreference).ExclusionPath) -contains $p
                if (-not $ja) { Add-MpPreference -ExclusionPath $p -ErrorAction Stop; Add-Content -Path $ArqDefender -Value $p -Encoding UTF8 }
                Log ("    OK   Exclusao no Defender: " + $p) "Green"
            } catch { Log ("    ERRO: " + $_.Exception.Message) "Red" }
        }
    }
}

# ---------- o que NAO foi feito, de proposito ----------
Titulo "O que este kit NAO faz (e por que)"
Write-Host "    - Desligar a 'Integridade da Memória': o seu i5 de 11a geração tem suporte de hardware"
Write-Host "      (MBEC) que deixa essa protecao barata; o ganho seria pequeno e a seguranca cai muito."
Write-Host "    - 'Win32PrioritySeparation', 'timer resolution', desligar serviços: no Windows 11"
Write-Host "      não dão ganho medível ou podem quebrar coisas."
Write-Host "    - Overclock/undervolt/voltagem/BIOS: nunca."
Log ""
Log "===== AJUSTES EXTRAS CONCLUIDOS (desfazer: Restaurar tudo) =====" "Cyan"
