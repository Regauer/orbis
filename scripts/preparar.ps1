# ============================================================
#  PREPARAR PARA JOGAR (sem janela, sem perguntas)
#  Chamado pelo hub com as escolhas das alavancas. Devolve uma
#  lista de resultados @{T = texto; S = ok | info | aviso}.
# ============================================================
param([hashtable]$Op)

. (Join-Path $PSScriptRoot 'comum.ps1')
. (Join-Path $PSScriptRoot 'ajustes-windows.ps1')
$global:KitAuto = $true
function Resultado([string]$t, [string]$s = 'ok') { [pscustomobject]@{ T = $t; S = $s } }
function Lista-Nomes($nomes) {
    $u = @($nomes | Select-Object -Unique)
    if ($u.Count -le 3) { return ($u -join ', ') }
    return (($u[0..1] -join ', ') + ' e mais ' + ($u.Count - 2))
}
$jogos = Get-ProcessosDeJogo

# 0) ponto de restauracao semanal (alavanca em "Recursos extras"; nunca no modo automatico)
if (-not $Op.Auto -and (Get-Extras).PontoRestauracao) {
    switch (New-PontoRestauracaoKit) {
        'criado'  { Resultado 'Ponto de restauração do Windows criado' }
        'recente' { Resultado 'Ponto de restauração desta semana já existe' 'info' }
        default   { Resultado 'Não consegui criar o ponto de restauração' 'aviso' }
    }
}

# 1) energia
$perfil = if ($Op.Perfil -eq 'FRESCO') { 'FRESCO' } else { 'DESEMPENHO' }
if (Set-PerfilEnergia $perfil -Silencioso) { Resultado ('Perfil ' + $(if ($perfil -eq 'FRESCO') { 'Fresco' } else { 'Desempenho' }) + ' ativo') }
else { Resultado 'Não consegui ativar o perfil de energia' 'aviso' }
if (Get-AcerWmi) {
    if ($Op.Ventoinhas) { if (Set-AcerVentoinhas MAX) { Resultado 'Ventoinhas no máximo' } else { Resultado 'Não consegui ligar as ventoinhas' 'aviso' } }
    else { [void](Set-AcerVentoinhas AUTO); Resultado 'Ventoinhas no automático' 'info' }
}

# 2) ajustes do Windows (permanentes, com backup)
if ($Op.AjustesWindows) {
    $a = Invoke-AjustesWindows
    if ($a.Erros -eq 0) { Resultado 'Ajustes do Windows para jogos ativos' } else { Resultado ('Ajustes do Windows: ' + $a.Erros + ' não aplicados') 'aviso' }
    if ($a.WifiReiniciado) { Resultado 'Wi-Fi ajustado para menos picos de ping (reconectou)' }
}

# 3) programas em segundo plano
if ($Op.FecharProgramas) {
    $achados = @(Get-Process -Name ($AppsForcar + $AppsGentis) -ErrorAction SilentlyContinue | Where-Object { -not $jogos.Contains($_.ProcessName) })
    if ($achados.Count -eq 0) { Resultado 'Nenhum programa pesado aberto' 'info' }
    else {
        $nomes = @()
        foreach ($p in $achados) {
            $nomes += $(if ($NomesApps.ContainsKey($p.ProcessName)) { $NomesApps[$p.ProcessName] } else { $p.ProcessName })
            if ($AppsGentis -contains $p.ProcessName) { try { [void]$p.CloseMainWindow() } catch { } }
            else { try { Stop-Process -Id $p.Id -Force -ErrorAction Stop } catch { } }
        }
        Resultado ('Fechados: ' + (Lista-Nomes $nomes))
    }
}
if ($Op.FecharLaunchers) {
    $l = @(Get-Process -Name $AppsLaunchers -ErrorAction SilentlyContinue)
    # VALORANT/LoL precisam do Riot Client aberto o tempo todo: fechar derruba a partida
    if (Get-Process -Name 'VALORANT*', 'League of Legends', 'LeagueClient*' -ErrorAction SilentlyContinue) { $l = @($l | Where-Object { $_.ProcessName -notlike 'Riot*' }) }
    if ($l.Count) {
        $nomes = @($l | ForEach-Object { $NomesApps[$_.ProcessName] })
        foreach ($p in $l) { try { Stop-Process -Id $p.Id -Force -ErrorAction Stop } catch { } }
        Resultado ('Launchers fechados: ' + (Lista-Nomes $nomes))
    }
}

# 4) Spotify
$spot = @(Get-Process -Name 'Spotify' -ErrorAction SilentlyContinue)
switch ($Op.Spotify) {
    'FECHAR' { if ($spot.Count) { foreach ($p in $spot) { try { Stop-Process -Id $p.Id -Force -ErrorAction Stop } catch { } }; Resultado 'Spotify fechado' } }
    'NORMAL' { if ($spot.Count) { [void](Set-SpotifyLeve $false); Resultado 'Spotify normal' 'info' } }
    default {
        if ($spot.Count) { $s = Set-SpotifyLeve $true; Resultado ('Spotify leve (RAM {0} → {1} MB)' -f $s.AntesMB, $s.DepoisMB) }
        else { Resultado 'Spotify fica leve se você abrir durante o jogo' 'info' }
    }
}

# 5) rede
if ($Op.LimparDns) { try { & ipconfig /flushdns | Out-Null; Resultado 'Cache de internet (DNS) limpo' } catch { } }

# 6) vigia escondido (no modo automatico quem chamou ja e o vigia)
$querVigia = $Op.Prioridade -or $Op.Temperatura -or $Op.VoltarNormal -or ($Op.Spotify -eq 'LEVE')
if ($Op.Auto) { }
elseif ($querVigia) {
    $ok = Start-Vigia -Prioridade:([bool]$Op.Prioridade) -Temperatura:([bool]$Op.Temperatura) -VoltarNormal:([bool]$Op.VoltarNormal) -SpotifyLeve:($Op.Spotify -eq 'LEVE')
    if ($ok) { Resultado 'Vigia ligado (ícone perto do relógio)' } else { Resultado 'Não consegui ligar o vigia' 'aviso' }
} else { Stop-Vigia }

# 7) memoria
try {
    $livre = (Get-CimInstance Win32_OperatingSystem -Property FreePhysicalMemory).FreePhysicalMemory / 1MB
    Resultado ('RAM livre: {0:N1} GB' -f $livre) 'info'
} catch { }
