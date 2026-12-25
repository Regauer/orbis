# Funções de impacto alto (com aviso), internet, tempo de ligar e modo trabalho
# Orbis - Copyright (C) 2026 Nícolas Regauer de Souza. Todos os direitos reservados (veja LICENSE)

$ArqHibernacao = Join-Path $PastaBackup 'hibernacao-original.txt'
$ArqBusca      = Join-Path $PastaBackup 'busca-original.txt'
$ArqCompacto   = Join-Path $PastaBackup 'compacto-ligado.txt'
$ArqDns        = Join-Path $PastaBackup 'dns-original.json'
$ArqAppsFora   = Join-Path $PastaBackup 'apps-removidos.txt'
$ChaveIntegridade = 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity'

# Leitura do estado real
function Get-IntegridadeMemoria {
    $r = @{ Rodando = $false; Pedida = $false; Travada = $false; AntiCheat = $false }
    try { $r.Rodando = @((Get-CimInstance -Namespace root/Microsoft/Windows/DeviceGuard -ClassName Win32_DeviceGuard -ErrorAction Stop).SecurityServicesRunning) -contains 2 } catch { }
    try { $k = Get-ItemProperty $ChaveIntegridade -ErrorAction Stop; $r.Pedida = ($k.Enabled -eq 1); $r.Travada = ($k.Locked -eq 1) } catch { }
    try { if ($null -ne (Get-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeviceGuard' -ErrorAction Stop).HypervisorEnforcedCodeIntegrity) { $r.Travada = $true } } catch { }
    $r.AntiCheat = [bool](Get-Service -Name 'vgc', 'FACEITService' -ErrorAction SilentlyContinue)
    return $r
}
function Get-TamanhoHibernacao { try { return [double](Get-Item (Join-Path $env:SystemDrive '\hiberfil.sys') -Force -ErrorAction Stop).Length } catch { return 0 } }
function Test-WindowsCompactado {
    Initialize-OrbisDisco
    $n = 0; $c = 0
    foreach ($f in @(Get-ChildItem (Join-Path $env:SystemRoot 'System32') -Filter *.exe -ErrorAction SilentlyContinue | Where-Object { $_.Length -gt 200KB } | Select-Object -First 30)) { $n++; if ([OrbisDisco]::Ocupado($f.FullName) -lt $f.Length * 0.9) { $c++ } }
    return ($n -gt 0 -and $c / $n -gt 0.5)
}
function Get-ServicoBusca {
    try { $k = Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\WSearch' -ErrorAction Stop; return @{ Existe = $true; Inicio = [int]$k.Start; Atraso = [int]$k.DelayedAutostart } } catch { return @{ Existe = $false; Inicio = 4; Atraso = 0 } }
}

# limite de velocidade do plano do dia a dia (na tomada). Abaixo de 100% o turbo inteiro desliga
$GuidMaxCpu = 'bc5038f7-23e0-4960-96da-33abaf5935ec'; $GuidTurbo = 'be337238-0d82-4146-a960-4f3749d470c7'
$ArqVelocidade = Join-Path $PastaBackup 'velocidade-original.txt'
function Get-PlanoDiario {
    $a = Get-PlanoAtivo; if ($a -and $a -ne (Get-PlanoKit)) { return $a }
    if (Test-Path $ArqPlanoOriginal) { return (Get-Content $ArqPlanoOriginal -Raw).Trim() }
    return '381b4222-f694-41f0-9685-ff5bb260df2e'
}
function Get-ValorPlano([string]$Plano, [string]$Guid) {
    $v = @([regex]::Matches(((& powercfg /qh $Plano $GuidSubCpu $Guid 2>$null) -join "`n"), '(?m):\s*0x([0-9a-fA-F]{8})\s*$'))
    if ($v.Count -lt 2) { return $null }
    return [Convert]::ToInt32($v[$v.Count - 2].Groups[1].Value, 16)
}
function Get-Velocidade { $p = Get-PlanoDiario; return @{ Plano = $p; Max = (Get-ValorPlano $p $GuidMaxCpu); Turbo = (Get-ValorPlano $p $GuidTurbo) } }
function Test-VelocidadePresa { $v = Get-Velocidade; return (($null -ne $v.Max -and $v.Max -lt 100) -or ($null -ne $v.Turbo -and $v.Turbo -eq 0)) }
function Measure-Nucleo {
    $sha = [Security.Cryptography.SHA256]::Create(); $b = New-Object byte[] 65536; $m = 0
    foreach ($v in 1..3) { $n = 0; $s = [Diagnostics.Stopwatch]::StartNew(); while ($s.ElapsedMilliseconds -lt 400) { [void]$sha.ComputeHash($b); $n++ }; $m = [Math]::Max($m, $n) }
    return $m
}

# Lista da tela
$RiscosImpacto = @{
    Velocidade  = @('baixo', 'em dia quente o processador chega ao limite de temperatura e reduz a velocidade sozinho; é só desligar aqui')
    Integridade = @('alto', 'um vírus consegue se instalar mais fundo no Windows, ou um jogo com anti-cheat não abre até você ligar de novo')
    Hibernacao  = @('baixo', 'o PC desliga sem bateria enquanto estava suspenso e você perde o que não salvou')
    Compactar   = @('médio', 'o PC fica mais lento para abrir programas; dá para desfazer, mas leva outros 10 a 30 minutos')
    Busca       = @('baixo', 'a busca não acha textos dentro dos arquivos até você ligar de novo')
    Componentes = @('alto', 'se uma atualização já instalada der problema, não dá mais para remover só ela')
    Apps        = @('médio', 'você perde projetos ou anotações que só existiam dentro do app')
}
function Novo-Impacto($Id, $Nome, $Ganho, $Risco, $Tipo, $Ligado, $Motivo, $Reinicia = $false, $Nota = '') {
    $n = $RiscosImpacto[$Id]; $nivel = $n[0]
    if ($Id -eq 'Hibernacao' -and $Risco -match 'bateria|disco lento') { $nivel = 'médio' }
    [pscustomobject]@{ Id = $Id; Nome = $Nome; Nivel = $nivel; Pior = $n[1]; Ganho = $Ganho; Risco = $Risco; Tipo = $Tipo; Ligado = [bool]$Ligado; Motivo = $Motivo; Reinicia = $Reinicia; Nota = $Nota }
}
function Get-Impactos {
    $p = Get-PerfilComputador
    $vel = Get-Velocidade; $presa = Test-VelocidadePresa
    Novo-Impacto 'Velocidade' 'Destravar a velocidade no dia a dia' $(if ($presa) { 'o plano do Windows limita o processador e desliga o turbo; soltar pode deixar o PC bem mais rápido' } else { 'processador com turbo no dia a dia' }) $(if ($p.Notebook) { 'esquenta mais e a ventoinha aparece mais; na bateria nada muda' } else { 'gasta um pouco mais de energia e esquenta mais' }) 'alavanca' (-not $presa) $(if (-not $presa -and -not (Test-Path $ArqVelocidade)) { 'já está solta neste PC: não há o que ganhar' } else { '' })
    $m = Get-IntegridadeMemoria
    $mot = $(if ($m.Travada) { 'controlada pela BIOS ou pela empresa: o Orbis não mexe' } elseif (-not $m.Rodando -and -not $m.Pedida -and -not (Test-RegGuardado $ChaveIntegridade 'Enabled')) { 'já está desligada neste PC: não há o que ganhar' } else { '' })
    $nota = $(if ($m.Rodando -and -not $m.Pedida) { 'Desligada: vale depois de reiniciar.' } elseif (-not $m.Rodando -and $m.Pedida) { 'Ligada de novo: vale depois de reiniciar.' } else { '' })
    Novo-Impacto 'Integridade' 'Desligar a Integridade da Memória' 'cerca de 3 a 5% a mais de FPS em testes publicados; alguns jogos não mudam' ('o Windows fica menos protegido contra vírus que atacam drivers' + $(if ($m.AntiCheat) { '; o anti-cheat deste PC (VALORANT/FACEIT) pode pedir ela ligada' } else { '' })) 'alavanca' (-not $m.Pedida) $mot $true $nota
    $h = Get-TamanhoHibernacao; $foi = Test-Path $ArqHibernacao
    Novo-Impacto 'Hibernacao' 'Desligar a hibernação' $(if ($h) { 'libera ' + (Tamanho-Txt $h) + ' do disco na hora' } else { 'espaço no disco' }) ('some a opção Hibernar e a Inicialização Rápida' + $(if ($p.DiscoTipo -match '^(HD|eMMC)') { ': neste disco lento o PC vai demorar mais para ligar' } elseif ($p.Notebook) { '; se a bateria acabar com o notebook suspenso, o que não foi salvo se perde' } else { '' })) 'alavanca' ($h -eq 0) $(if ($h -eq 0 -and -not $foi) { 'já está desligada neste PC: não há o que ganhar' } else { '' })
    $c = Test-WindowsCompactado; $cheio = ($p.DiscoGB -and ($p.DiscoGB -le 256 -or $p.DiscoLivreGB -lt 40))
    Novo-Impacto 'Compactar' 'Compactar o Windows' 'costuma liberar de 2 a 3 GB' 'leva de 10 a 30 minutos; em processador fraco, abrir programas do Windows pode ficar um pouco mais lento' 'alavanca' $c $(if (-not $c -and -not $cheio) { 'seu disco tem espaço de sobra: não compensa' } elseif ($c -and -not (Test-Path $ArqCompacto)) { 'o próprio Windows já fez isso neste PC' } else { '' })
    $b = Get-ServicoBusca; $fraco = ($p.DiscoTipo -match '^(HD|eMMC)' -or ($p.RamGB -and $p.RamGB -lt 8))
    Novo-Impacto 'Busca' 'Desligar o índice da busca' 'o disco para de trabalhar sozinho em segundo plano' 'procurar arquivos e e-mails do Outlook fica bem mais lento' 'alavanca' ($b.Inicio -eq 4) $(if (-not $b.Existe) { 'este Windows não tem' } elseif ($b.Inicio -eq 4 -and -not (Test-Path $ArqBusca)) { 'já está desligado neste PC' } elseif ($b.Inicio -ne 4 -and -not $fraco) { 'só ajuda em HD ou com pouca memória; seu PC dá conta' } else { '' })
    Novo-Impacto 'Componentes' 'Apagar versões antigas das atualizações' 'costuma liberar alguns GB; o Orbis mostra quanto saiu' 'não dá para desfazer: as atualizações já instaladas não podem mais ser removidas; leva de 5 a 30 minutos' 'acao' $false ''
    $n = @(Get-AppsDeFabrica).Count
    Novo-Impacto 'Apps' 'Remover apps que vieram com o Windows' 'tira do PC o que você não usa; você escolhe quais' 'o que estava salvo dentro do app removido se perde; dá para instalar de novo pela Loja' 'acao' $false $(if (-not $n) { 'nenhum app desses neste PC' } else { '' }) $false "$n encontrados"
}
function Test-RegGuardado([string]$Path, [string]$Nome) { (Test-Path $ArqRegistro) -and ([string](Get-Content $ArqRegistro -Raw)).Contains("$Path|$Nome|") }

# Aplicar e desfazer
function Set-Impacto([string]$Id, [bool]$Ligar) {
    $livre = Get-LivreDisco; $r = @()
    if ($Ligar -and $Id -notin 'Hibernacao', 'Velocidade') { try { if ((New-PontoRestauracaoKit) -eq 'criado') { $r += Item-T 'Ponto de restauração criado antes de mexer' 'info' } } catch { } }
    switch ($Id) {
        'Velocidade' {
            $v = Get-Velocidade; $n = Measure-Nucleo
            if ($Ligar) {
                if (-not (Test-Path $ArqVelocidade)) { New-Item -ItemType Directory -Force $PastaBackup | Out-Null; Set-Content $ArqVelocidade ("$($v.Plano)|$($v.Max)|$($v.Turbo)") -Encoding ASCII }
                $alvo = @($v.Plano, 100, $(if ($v.Turbo -eq 0) { 2 } else { $v.Turbo }))
            } elseif (Test-Path $ArqVelocidade) { $alvo = (Get-Content $ArqVelocidade | Select-Object -First 1) -split '\|' } else { return @(Item-T 'O Orbis não mudou a velocidade deste PC' 'info') }
            if ("$($alvo[1])" -ne '') { & powercfg /setacvalueindex $alvo[0] $GuidSubCpu $GuidMaxCpu $alvo[1] 2>$null | Out-Null }
            if ("$($alvo[2])" -ne '') { & powercfg /setacvalueindex $alvo[0] $GuidSubCpu $GuidTurbo $alvo[2] 2>$null | Out-Null }
            if ((Get-PlanoAtivo) -eq $alvo[0]) { & powercfg /setactive $alvo[0] 2>$null | Out-Null }
            Start-Sleep -Milliseconds 800
            $ok = ("$(Get-ValorPlano $alvo[0] $GuidMaxCpu)" -eq "$($alvo[1])")
            if ($ok) { if (-not $Ligar) { Remove-Item $ArqVelocidade -Force -ErrorAction SilentlyContinue }; $r += Item-T $(if ($Ligar) { 'Velocidade solta no plano do dia a dia' } else { 'Velocidade de volta ao que era' }) } else { $r += Item-T 'O Windows não aceitou a mudança' 'aviso' }
            if ($ok -and (Get-PlanoAtivo) -eq $alvo[0]) {
                $d = [int](((Measure-Nucleo) / [Math]::Max(1, $n) - 1) * 100)
                $r += Item-T $(if ([Math]::Abs($d) -le 5) { 'Velocidade medida: igual a antes' } else { 'Velocidade medida agora: {0}{1}%' -f $(if ($d -gt 0) { '+' } else { '' }), $d }) 'info'
            }
        }
        'Integridade' {
            if ((Get-IntegridadeMemoria).Travada) { return @(Item-T 'Controlada pela BIOS ou pela empresa: nada foi mudado' 'aviso') }
            try { if ($Ligar) { Set-RegComBackup $ChaveIntegridade 'Enabled' 0 'DWord' } elseif (Test-RegGuardado $ChaveIntegridade 'Enabled') { Undo-RegComBackup $ChaveIntegridade 'Enabled' } else { Set-ItemProperty $ChaveIntegridade -Name Enabled -Value 1 -Type DWord -ErrorAction Stop } } catch { }
            if ((Get-IntegridadeMemoria).Pedida -eq (-not $Ligar)) { $r += Item-T $(if ($Ligar) { 'Integridade da Memória marcada para desligar' } else { 'Integridade da Memória marcada para ligar' }); $r += Item-T 'Reinicie o PC para valer. Até lá nada muda' 'aviso' }
            else { $r += Item-T 'O Windows não aceitou a mudança: ficou como estava' 'aviso' }
        }
        'Hibernacao' {
            $antes = Get-TamanhoHibernacao
            if ($Ligar) {
                $tipo = 2; try { $tipo = [int](Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Power' -ErrorAction Stop).HiberFileType } catch { }
                if ($antes) { New-Item -ItemType Directory -Force $PastaBackup | Out-Null; Set-Content $ArqHibernacao $tipo -Encoding ASCII }
                & powercfg /hibernate off 2>$null | Out-Null
                if ((Get-TamanhoHibernacao) -eq 0) { $r += Item-T ('Hibernação desligada: ' + (Tamanho-Txt $antes) + ' liberados') } else { Remove-Item $ArqHibernacao -Force -ErrorAction SilentlyContinue; $r += Item-T 'O Windows não aceitou: a hibernação continua ligada' 'aviso' }
            } else {
                & powercfg /hibernate on 2>$null | Out-Null
                $t = 2; try { $t = [int](Get-Content $ArqHibernacao -ErrorAction Stop) } catch { }
                if ($t -eq 1) { & powercfg /hibernate /type reduced 2>$null | Out-Null }
                if ((Get-TamanhoHibernacao) -gt 0) { Remove-Item $ArqHibernacao -Force -ErrorAction SilentlyContinue; $r += Item-T 'Hibernação ligada de novo' } else { $r += Item-T 'O Windows não conseguiu ligar a hibernação de novo' 'aviso' }
            }
        }
        'Compactar' {
            & compact.exe $(if ($Ligar) { '/compactos:always' } else { '/compactos:never' }) 2>$null | Out-Null
            if ((Test-WindowsCompactado) -eq $Ligar) { if ($Ligar) { Set-Content $ArqCompacto 'sim' -Encoding ASCII } else { Remove-Item $ArqCompacto -Force -ErrorAction SilentlyContinue }; $r += Item-T $(if ($Ligar) { 'Windows compactado' } else { 'Windows de volta ao tamanho normal' }) }
            else { $r += Item-T 'O Windows não terminou a mudança' 'aviso' }
        }
        'Busca' {
            if ($Ligar) {
                $b = Get-ServicoBusca; if ($b.Inicio -ne 4) { New-Item -ItemType Directory -Force $PastaBackup | Out-Null; Set-Content $ArqBusca ("$($b.Inicio)|$($b.Atraso)") -Encoding ASCII }
                & sc.exe config WSearch start= disabled | Out-Null; Stop-Service WSearch -Force -ErrorAction SilentlyContinue
            } else {
                $o = '2|1'; try { $o = (Get-Content $ArqBusca -ErrorAction Stop | Select-Object -First 1) } catch { }
                $x = $o -split '\|'; & sc.exe config WSearch start= $(if ($x[0] -eq '3') { 'demand' } elseif ($x[1] -eq '1') { 'delayed-auto' } else { 'auto' }) | Out-Null
                Start-Service WSearch -ErrorAction SilentlyContinue
            }
            $fora = ((Get-ServicoBusca).Inicio -eq 4)
            if ($fora -eq $Ligar) { if (-not $Ligar) { Remove-Item $ArqBusca -Force -ErrorAction SilentlyContinue }; $r += Item-T $(if ($Ligar) { 'Índice da busca desligado' } else { 'Índice da busca ligado; ele se refaz sozinho aos poucos' }) } else { $r += Item-T 'O Windows não aceitou a mudança' 'aviso' }
        }
        'Componentes' {
            & dism.exe /Online /Cleanup-Image /StartComponentCleanup /ResetBase /Quiet /NoRestart | Out-Null
            $cod = $LASTEXITCODE
            if ($cod -eq 0 -or $cod -eq 3010) { $r += Item-T 'O Windows terminou a limpeza das versões antigas' } else { $r += Item-T ('O Windows não terminou (código {0}). Reinicie o PC e tente de novo' -f $cod) 'aviso' }
        }
    }
    if ($Id -in 'Hibernacao', 'Compactar', 'Componentes') { $r += Item-T ('Espaço livre: {0:N1} GB → {1:N1} GB' -f ($livre / 1GB), ((Get-LivreDisco) / 1GB)) 'info' }
    return $r
}
function Undo-Impactos {
    if (Test-Path $ArqVelocidade) { Set-Impacto 'Velocidade' $false }
    if (Test-Path $ArqHibernacao) { Set-Impacto 'Hibernacao' $false }
    if (Test-Path $ArqBusca) { Set-Impacto 'Busca' $false }
    if (Test-Path $ArqCompacto) { Set-Impacto 'Compactar' $false }
    if (Test-Path $ArqDns) { Undo-Dns }
}

# Apps de fabrica
$NomesFabrica = [ordered]@{
    'Microsoft.BingNews' = 'Notícias'; 'Microsoft.BingWeather' = 'Clima'; 'Microsoft.MicrosoftSolitaireCollection' = 'Paciência'; 'Microsoft.GetHelp' = 'Obter Ajuda'; 'Microsoft.Getstarted' = 'Dicas'
    'Microsoft.WindowsFeedbackHub' = 'Hub de Comentários'; 'Microsoft.Todos' = 'Microsoft To Do'; 'Microsoft.PowerAutomateDesktop' = 'Power Automate'; 'Clipchamp.Clipchamp' = 'Clipchamp (vídeos)'
    'Microsoft.YourPhone' = 'Vincular ao Celular'; 'MicrosoftWindows.Client.WebExperience' = 'Widgets'; 'Microsoft.MicrosoftOfficeHub' = 'Atalho do Microsoft 365'; 'Microsoft.SkypeApp' = 'Skype'
    'Microsoft.MixedReality.Portal' = 'Realidade Misturada'; 'Microsoft.Microsoft3DViewer' = 'Visualizador 3D'; 'Microsoft.Print3D' = 'Print 3D'; 'Microsoft.WindowsMaps' = 'Mapas'; 'Microsoft.People' = 'Pessoas'
    'Microsoft.549981C3F5F10' = 'Cortana'; 'Microsoft.Copilot' = 'Copilot'; 'MicrosoftTeams' = 'Teams pessoal'; 'Microsoft.ZuneVideo' = 'Filmes e TV'
    'king.com.CandyCrushSaga' = 'Candy Crush'; 'king.com.CandyCrushSodaSaga' = 'Candy Crush Soda'; 'Disney.37853FC22B2CE' = 'Disney+'; '7EE7776C.LinkedInforWindows' = 'LinkedIn'
}
function Get-AppsDeFabrica {
    $tem = @(Get-AppxPackage -ErrorAction SilentlyContinue | Where-Object { $_.Name })
    foreach ($k in $NomesFabrica.Keys) { foreach ($a in @($tem | Where-Object { $_.Name -eq $k } | Select-Object -First 1)) { [pscustomobject]@{ Id = $k; Nome = $NomesFabrica[$k] } } }
}
function Remove-AppsDeFabrica([string[]]$Ids) {
    foreach ($id in $Ids) {
        if (-not $NomesFabrica.Contains($id)) { continue }
        try { Get-AppxPackage -Name $id | Remove-AppxPackage -ErrorAction Stop } catch { }
        if (Get-AppxPackage -Name $id) { Item-T ($NomesFabrica[$id] + ': o Windows não deixou remover') 'aviso' }
        else { Add-Content $ArqAppsFora ($id + '|' + $NomesFabrica[$id]) -Encoding UTF8; Item-T ($NomesFabrica[$id] + ' removido') }
    }
    Item-T 'Quer algum de volta? Procure o nome dele na Microsoft Store' 'info'
}

# Internet: o servidor que responde mais rapido daqui
$ServidoresDns = [ordered]@{ 'Cloudflare' = @('1.1.1.1', '1.0.0.1', '2606:4700:4700::1111', '2606:4700:4700::1001'); 'Google' = @('8.8.8.8', '8.8.4.4', '2001:4860:4860::8888', '2001:4860:4860::8844'); 'Quad9' = @('9.9.9.9', '149.112.112.112', '2620:fe::fe', '2620:fe::9') }
function Measure-Dns([string]$Servidor) {
    $t = @(); $erros = 0
    foreach ($volta in 0, 1, 2) { foreach ($s in 'google.com', 'youtube.com', 'microsoft.com', 'wikipedia.org', 'uol.com.br', 'mercadolivre.com.br') {
        $sw = [Diagnostics.Stopwatch]::StartNew()
        try { [void](Resolve-DnsName $s -Server $Servidor -Type A -DnsOnly -NoHostsFile -QuickTimeout -ErrorAction Stop); if ($volta) { $t += $sw.Elapsed.TotalMilliseconds } } catch { $erros++ }
        if ($erros -ge 4) { return $null }
    } }
    $t = @($t | Sort-Object); if ($t.Count -lt 6) { return $null }
    return $t[[int]($t.Count / 2)]
}
function Get-PlacaInternet {
    $rota = Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Sort-Object { $_.RouteMetric + $_.InterfaceMetric } | Select-Object -First 1
    if (-not $rota) { return $null }
    return (Get-NetAdapter -InterfaceIndex $rota.ifIndex -ErrorAction SilentlyContinue)
}
function Get-DnsManual($Guid) {
    $l = @()
    foreach ($v in 'Tcpip', 'Tcpip6') { try { $l += @(((Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Services\$v\Parameters\Interfaces\$Guid" -ErrorAction Stop).NameServer) -split '[, ]' | Where-Object { $_ }) } catch { } }
    return $l
}
function Set-DnsRapido {
    $pl = Get-PlacaInternet
    if (-not $pl) { return @(Item-T 'Sem internet agora: não dá para medir' 'aviso') }
    if ((Get-CimInstance Win32_ComputerSystem).PartOfDomain -or -not $pl.HardwareInterface) { return @(Item-T 'Rede de empresa ou VPN ligada: não mexo, para você não perder acesso' 'aviso') }
    $r = @(); $atual = @((Get-DnsClientServerAddress -InterfaceIndex $pl.ifIndex -AddressFamily IPv4).ServerAddresses)[0]
    $ma = $(if ($atual) { Measure-Dns $atual } else { $null })
    $r += Item-T $(if ($ma) { 'O seu, hoje: {0:N0} ms para achar um site' -f $ma } else { 'O seu servidor de hoje não respondeu ao teste' }) 'info'
    $melhor = $null; $mm = [double]::MaxValue
    foreach ($n in $ServidoresDns.Keys) { $m = Measure-Dns $ServidoresDns[$n][0]; if ($m) { $r += Item-T ('{0}: {1:N0} ms' -f $n, $m) 'info'; if ($m -lt $mm) { $mm = $m; $melhor = $n } } }
    if (-not $melhor) { return ($r + (Item-T 'Nenhum outro servidor respondeu: nada foi mudado' 'aviso')) }
    if ($ServidoresDns[$melhor] -contains $atual) { return ($r + (Item-T ('Você já usa o mais rápido (' + $melhor + ')'))) }
    if ($ma -and ($ma - $mm -lt 5 -or $mm -gt $ma * 0.8)) { return ($r + (Item-T 'A diferença é pequena demais para sentir: deixei o seu')) }
    if (-not (Test-Path $ArqDns)) { New-Item -ItemType Directory -Force $PastaBackup | Out-Null; [pscustomobject]@{ Guid = $pl.InterfaceGuid; Manual = @(Get-DnsManual $pl.InterfaceGuid) } | ConvertTo-Json | Set-Content $ArqDns -Encoding UTF8 }
    $v6 = @((Get-DnsClientServerAddress -InterfaceIndex $pl.ifIndex -AddressFamily IPv6).ServerAddresses | Where-Object { $_ -notlike 'fec0:*' }).Count -gt 0
    try { Set-DnsClientServerAddress -InterfaceIndex $pl.ifIndex -ServerAddresses @($ServidoresDns[$melhor] | Where-Object { $v6 -or $_ -notmatch ':' }) -ErrorAction Stop } catch { }
    & ipconfig /flushdns | Out-Null
    $novo = @((Get-DnsClientServerAddress -InterfaceIndex $pl.ifIndex -AddressFamily IPv4).ServerAddresses)[0]
    $abre = $false; try { $abre = [bool](Resolve-DnsName 'microsoft.com' -Type A -DnsOnly -ErrorAction Stop) } catch { }
    if ($ServidoresDns[$melhor] -contains $novo -and $abre) { $r += Item-T ('Agora usando {0}: {1:N0} ms' -f $melhor, $mm) }
    else { $r += @(Undo-Dns); $r += Item-T 'Não funcionou nesta rede: voltei o que era' 'aviso' }
    $r += Item-T 'Os sites começam a abrir mais rápido. Download, FPS e ping nos jogos não mudam' 'info'
    return $r
}
function Undo-Dns {
    if (-not (Test-Path $ArqDns)) { return (Item-T 'O Orbis não mudou o servidor de internet deste PC' 'info') }
    try {
        $o = Get-Content $ArqDns -Raw -Encoding UTF8 | ConvertFrom-Json
        $pl = Get-NetAdapter -ErrorAction Stop | Where-Object { $_.InterfaceGuid -eq $o.Guid } | Select-Object -First 1
        if (-not $pl) { return (Item-T 'A placa de rede daquela mudança não está ligada agora' 'aviso') }
        $man = @($o.Manual | Where-Object { $_ })
        if ($man.Count) { Set-DnsClientServerAddress -InterfaceIndex $pl.ifIndex -ServerAddresses $man -ErrorAction Stop } else { Set-DnsClientServerAddress -InterfaceIndex $pl.ifIndex -ResetServerAddresses -ErrorAction Stop }
        if ((@(Get-DnsManual $o.Guid) -join ',') -ne ($man -join ',')) { return (Item-T 'Não consegui voltar o servidor de internet' 'aviso') }
        Remove-Item $ArqDns -Force -ErrorAction SilentlyContinue
        return (Item-T 'Servidor de internet de volta ao que era')
    } catch { return (Item-T 'Não consegui voltar o servidor de internet' 'aviso') }
}

# Tempo de ligar, anotado pelo proprio Windows
function Get-TempoDeLigar {
    $log = 'Microsoft-Windows-Diagnostics-Performance/Operational'
    $campo = { param($e, $n) $x = [xml]$e.ToXml(); [string](@($x.Event.EventData.Data | Where-Object { $_.Name -eq $n })[0].'#text') }
    $l = @(Get-WinEvent -FilterHashtable @{ LogName = $log; Id = 100 } -MaxEvents 6 -ErrorAction SilentlyContinue)
    if (-not $l.Count) { return @(Item-T 'O Windows ainda não anotou nenhuma medição neste PC. Reinicie e volte aqui' 'info') }
    $s = @($l | ForEach-Object { [double](& $campo $_ 'BootTime') / 1000 })
    $r = @(Item-T ('Da última vez, o PC levou {0:N0} segundos até ficar pronto' -f $s[0]) $(if ($s[0] -gt 90) { 'aviso' } else { 'ok' }))
    for ($i = 1; $i -lt $s.Count; $i++) { $r += Item-T ('{0:dd/MM HH:mm}: {1:N0} s' -f $l[$i].TimeCreated, $s[$i]) 'info' }
    $app = @{}
    foreach ($e in @(Get-WinEvent -FilterHashtable @{ LogName = $log; Id = 101; StartTime = (Get-Date).AddDays(-30) } -MaxEvents 60 -ErrorAction SilentlyContinue)) {
        $n = (& $campo $e 'FriendlyName'); if (-not $n) { $n = (& $campo $e 'Name') }; $v = [double](& $campo $e 'TotalTime') / 1000
        if ($n -and $v -gt [double]$app[$n]) { $app[$n] = $v }
    }
    if ($app.Count) { $r += Item-T 'O que demorou para abrir logo depois de ligar, nos últimos 30 dias:' 'info'; foreach ($x in @($app.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 5)) { $r += Item-T ('{0}: {1:N0} s' -f $x.Key, $x.Value) 'aviso' } }
    $r += Item-T 'Para melhorar, desligue em Inicialização o que você não usa e volte aqui depois de reiniciar' 'info'
    return $r
}

# Um clique antes de trabalhar
function Set-ModoTrabalho {
    $jogos = Get-ProcessosDeJogo
    $ab = @([Diagnostics.Process]::GetProcesses() | Where-Object { $jogos.Contains($_.ProcessName) })
    if ($ab.Count) { return @(Item-T 'Tem um jogo aberto. Feche o jogo e clique de novo: nada foi mudado' 'aviso') }
    $r = @(); $ram = Get-RamLivreGB
    Stop-Vigia -Restaurar
    [void](Set-PlanoNormal)
    $r += $(if (Test-PerfilAplicado 'NORMAL') { Item-T 'Energia normal e refrigeração no automático' } else { Item-T 'A energia não voltou toda ao normal' 'aviso' })
    $l = @(Get-Process -Name $AppsLaunchers -ErrorAction SilentlyContinue)
    if ($l.Count) {
        $f = Stop-Programas $l
        if ($f.Fechados.Count) { $r += Item-T ('Fechados: ' + ($f.Fechados -join ', ')) }
        if ($f.Ficaram.Count) { $r += Item-T ('Continuam abertos: ' + ($f.Ficaram -join ', ')) 'aviso' }
    } else { $r += Item-T 'Nenhum programa de jogos aberto' 'info' }
    if ((Get-Extras).Auto) { [void](Start-Vigia -Espera) }
    $dep = Get-RamLivreGB
    $r += Item-T $(if ($dep - $ram -ge 0.1) { 'Memória livre: {0:N1} → {1:N1} GB (medido)' -f $ram, $dep } else { 'Memória livre: {0:N1} GB' -f $dep }) 'info'
    return $r
}
