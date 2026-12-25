# Preparar para jogar: aplica as alavancas escolhidas
# Orbis - Copyright (C) 2026 Nícolas Regauer de Souza. Todos os direitos reservados (veja LICENSE)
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
$ramAntes = Get-RamLivreGB; $fechados = @()
function Contar-Fechados($r) {
    if ($r.Fechados.Count) { Resultado ('Fechados: ' + (Lista-Nomes $r.Fechados)) }
    if ($r.Ficaram.Count) { Resultado ('Continuam abertos: ' + (Lista-Nomes $r.Ficaram)) 'aviso' }
}

# 0) ponto de restauracao semanal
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
    if ($perfil -eq 'DESEMPENHO' -and (Get-AcerStatus).Modo -ne 'Desempenho') { Resultado 'O notebook não aceitou o modo Desempenho (confira se está na tomada)' 'aviso' }
    if ($Op.Ventoinhas) { if (Set-AcerVentoinhas MAX) { Resultado 'Ventoinhas no máximo' } else { Resultado 'Não consegui ligar as ventoinhas' 'aviso' } }
    else { [void](Set-AcerVentoinhas AUTO); Resultado 'Ventoinhas no automático' 'info' }
} else {
    $m = Set-RefrigeracaoJogo ($perfil -eq 'DESEMPENHO' -and [bool]$Op.Ventoinhas)
    if ($perfil -eq 'DESEMPENHO' -and $Op.Ventoinhas) {
        if ($m -eq $true) { Resultado 'Modo de máximo desempenho do fabricante ligado' }
        elseif ($m -eq $false) { Resultado 'O notebook não aceitou o modo de máximo desempenho (confira se está na tomada)' 'aviso' }
    }
}

Set-MarcaJogo ([bool]$Op.VoltarNormal)

# 2) ajustes do Windows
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
        $r = Stop-Programas $achados $AppsGentis; $fechados += $r.Processos
        Contar-Fechados $r
    }
}
if ($Op.FecharLaunchers) {
    $l = @(Get-Process -Name $AppsLaunchers -ErrorAction SilentlyContinue)
    # VALORANT/LoL precisam do Riot Client aberto o tempo todo
    if (Get-Process -Name 'VALORANT*', 'League of Legends', 'LeagueClient*' -ErrorAction SilentlyContinue) { $l = @($l | Where-Object { $_.ProcessName -notlike 'Riot*' }) }
    if ($l.Count) {
        $r = Stop-Programas $l; $fechados += $r.Processos
        Contar-Fechados $r
    }
}

# 4) Spotify
$spot = @(Get-Process -Name 'Spotify' -ErrorAction SilentlyContinue)
switch ($Op.Spotify) {
    'FECHAR' { if ($spot.Count) { $r = Stop-Programas $spot; $fechados += $r.Processos; Contar-Fechados $r } }
    'NORMAL' { if ($spot.Count) { [void](Set-SpotifyLeve $false); Resultado 'Spotify normal' 'info' } }
    default {
        if ($spot.Count) { $s = Set-SpotifyLeve $true; if ($s.Qtd) { Resultado 'Spotify leve: o jogo passa na frente dele' } else { Resultado 'Não consegui deixar o Spotify leve' 'aviso' } }
        else { Resultado 'Spotify fica leve se você abrir durante o jogo' 'info' }
    }
}

# 5) rede
if ($Op.LimparDns) { try { & ipconfig /flushdns | Out-Null; if ($LASTEXITCODE -eq 0) { Resultado 'Cache de internet (DNS) limpo' } else { Resultado 'Não consegui limpar o cache de internet' 'aviso' } } catch { } }

# o vigia confere daqui a 1 minuto se algum deles abriu de novo
try { if ($fechados.Count) { Set-Content $ArqFechados $fechados -Encoding UTF8 } else { Remove-Item $ArqFechados -Force -ErrorAction SilentlyContinue } } catch { }

# 6) vigia escondido
$querVigia = $Op.Prioridade -or $Op.Temperatura -or $Op.VoltarNormal -or ($Op.Spotify -eq 'LEVE')
if ($Op.Auto) { }
elseif ($querVigia) {
    $ok = Start-Vigia -Prioridade:([bool]$Op.Prioridade) -Temperatura:([bool]$Op.Temperatura) -VoltarNormal:([bool]$Op.VoltarNormal) -SpotifyLeve:($Op.Spotify -eq 'LEVE')
    if ($ok) { Resultado 'Vigia ligado (ícone perto do relógio)' } else { Resultado 'Não consegui ligar o vigia' 'aviso' }
} elseif ((Get-Extras).Auto) {
    # automatico ligado: o vigia acompanha este jogo e volta tudo ao normal quando ele fechar
    [void](Start-Vigia -Espera -Preparado)
} else { Stop-Vigia }

# 7) memoria: medida antes e depois
try {
    $livre = Get-RamLivreGB
    if ($ramAntes -and ($livre - $ramAntes) -ge 0.1) { Resultado ('Memória livre: {0:N1} → {1:N1} GB (medido)' -f $ramAntes, $livre) } else { Resultado ('Memória livre: {0:N1} GB' -f $livre) 'info' }
} catch { }
