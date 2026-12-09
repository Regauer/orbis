# ============================================================
#  RECURSOS EXTRAS DO ORBIS (so leitura ou testes seguros)
#  - Raio-X: por que o PC esta lento AGORA (+ nota de saude)
#  - Placar: teste rapido de CPU e disco, guardado para comparar antes/depois
#  - Teste de aquecimento: detecta perda de velocidade por calor/energia
#  - Arquivos grandes e Reparar o Windows (SFC/DISM, ferramentas da Microsoft)
#  - Integridade: confere se os arquivos do Orbis foram alterados
#  Nada aqui envia dados para fora do computador.
# ============================================================

function It([string]$t, [string]$s = 'ok') { [pscustomobject]@{ T = $t; S = $s } }
function Get-CpuAgora {
    try { $pi = Get-CimInstance Win32_PerfFormattedData_Counters_ProcessorInformation -Filter "Name='_Total'"; return @{ Uso = [int]$pi.PercentProcessorUtility; Ghz = $pi.ProcessorFrequency * $pi.PercentProcessorPerformance / 100000; Perf = [int]$pi.PercentProcessorPerformance } } catch { return @{ Uso = 0; Ghz = 0; Perf = 100 } }
}
function Get-TempAgora {
    try { $a = Get-AcerStatus; if ($a -and $a.TempCPU) { return [double]$a.TempCPU } } catch { }
    try { $z = @(Get-TempZonas); if ($z.Count) { return [double]($z | Measure-Object -Maximum).Maximum } } catch { }
    return $null
}

# ---------------- RAIO-X ----------------
function Get-RaioX {
    $r = @(); $nota = 100
    $pc = $null; try { $pc = Get-PerfilComputador } catch { }
    # processador: quem esta pesando (2 amostras)
    $nc = [Environment]::ProcessorCount
    $top = @(Get-CimInstance Win32_PerfFormattedData_PerfProc_Process -ErrorAction SilentlyContinue | Where-Object { $_.Name -notin '_Total', 'Idle' -and $_.PercentProcessorTime / $nc -gt 15 } | Sort-Object PercentProcessorTime -Descending | Select-Object -First 3)
    foreach ($p in $top) {
        $n = $p.Name -replace '#\d+$', ''; $pc_ = $p.PercentProcessorTime / $nc
        $dica = switch -Regex ($n) { '^(TiWorker|TrustedInstaller|wuauclt|MoUsoCoreWorker)$' { 'é o Windows Update instalando; espere terminar ou reinicie' } '^MsMpEng$' { 'é o antivírus fazendo uma verificação; passa sozinho' } '^SearchIndexer$' { 'é a indexação de busca; passa sozinho' } default { 'feche se não estiver usando' } }
        $r += It ('{0} está usando {1:N0}% do processador: {2}' -f $n, $pc_, $dica) 'aviso'; $nota -= 12
    }
    # memoria
    $os = Get-CimInstance Win32_OperatingSystem
    $livre = $os.FreePhysicalMemory / $os.TotalVisibleMemorySize
    if ($livre -lt 0.15) {
        $g = Get-Process | Group-Object ProcessName | ForEach-Object { [pscustomobject]@{ N = $_.Name; MB = ($_.Group | Measure-Object WorkingSet64 -Sum).Sum / 1MB } } | Sort-Object MB -Descending | Select-Object -First 1
        $r += It ('Memória quase cheia ({0:N0}% livre). O que mais gasta: {1} ({2:N0} MB)' -f ($livre * 100), $g.N, $g.MB) 'aviso'; $nota -= 18
    } else { $r += It ('Memória OK: {0:N0}% livre' -f ($livre * 100)) }
    # disco
    try {
        $v = Get-Volume -DriveLetter ($env:SystemDrive.TrimEnd(':'))
        $gb = $v.SizeRemaining / 1GB
        if ($gb -lt 15 -or $gb / ($v.Size / 1GB) -lt 0.1) { $r += It ('Disco C: quase cheio ({0:N0} GB livres): o Windows fica lento sem espaço. Use "Deixar o PC em dia"' -f $gb) 'aviso'; $nota -= 15 }
        else { $r += It ('Disco C: {0:N0} GB livres' -f $gb) }
        $dsk = Get-CimInstance Win32_PerfFormattedData_PerfDisk_PhysicalDisk -Filter "Name='_Total'" -ErrorAction SilentlyContinue
        if ($dsk -and $dsk.PercentIdleTime -lt 10) { $r += It 'O disco está trabalhando no limite agora (100%): algum programa está lendo/gravando muito' 'aviso'; $nota -= 10 }
    } catch { }
    # temperatura e velocidade
    $t = Get-TempAgora; $c = Get-CpuAgora
    if ($t -and $t -ge 90) { $r += It ('Processador muito quente ({0:N0} °C): ele perde velocidade para se proteger. Limpe as saídas de ar e use uma base' -f $t) 'aviso'; $nota -= 15 }
    elseif ($t) { $r += It ('Temperatura OK: {0:N0} °C' -f $t) }
    if ($c.Uso -gt 50 -and $c.Perf -lt 60) { $r += It ('O processador está segurando a velocidade ({0:N1} GHz com {1}% de uso): calor, bateria ou plano de energia econômico' -f $c.Ghz, $c.Uso) 'aviso'; $nota -= 10 }
    # energia
    try {
        Add-Type -AssemblyName System.Windows.Forms
        $ps = [System.Windows.Forms.SystemInformation]::PowerStatus
        if ($pc -and $pc.Notebook -and [string]$ps.PowerLineStatus -ne 'Online') { $r += It 'Na bateria: o Windows limita o desempenho. Ligue na tomada para o máximo' 'aviso'; $nota -= 8 }
    } catch { }
    try { $pl = (powercfg /getactivescheme) -join ' '; if ($pl -match 'conomia|Power saver') { $r += It 'Plano de energia "Economia" ativo: deixa tudo mais lento' 'aviso'; $nota -= 8 } } catch { }
    # reinicio pendente / ligado ha muito tempo
    $dias = ((Get-Date) - $os.LastBootUpTime).TotalDays
    $pend = $false; try { $pend = (New-Object -ComObject Microsoft.Update.SystemInfo).RebootRequired } catch { }
    if ($pend) { $r += It 'Tem atualização esperando reiniciar: reinicie quando puder' 'aviso'; $nota -= 8 }
    elseif ($dias -gt 7) { $r += It ('Ligado há {0:N0} dias sem reiniciar: reiniciar limpa a memória e termina atualizações' -f $dias) 'aviso'; $nota -= 6 }
    # programas que abrem com o Windows
    try { $ini = @(Get-CimInstance Win32_StartupCommand -ErrorAction Stop).Count; if ($ini -gt 12) { $r += It ("$ini programas abrem junto com o Windows: desligue os que não usa em Inicialização") 'aviso'; $nota -= 6 } } catch { }
    if (-not @($r | Where-Object { $_.S -eq 'aviso' }).Count) { $r = @(It 'Nada de errado agora: o PC está livre para usar') + $r }
    $nota = [Math]::Max(5, $nota)
    $r = @(It ('Saúde do PC agora: {0}/100' -f $nota) $(if ($nota -ge 80) { 'ok' } elseif ($nota -ge 55) { 'info' } else { 'aviso' })) + $r
    return $r
}

# ---------------- PLACAR (antes/depois) ----------------
$ArqPlacar = Join-Path $PastaKit 'backup\placar.csv'
function Invoke-Placar {
    # CPU: quantos calculos SHA-256 em 3 s (1 nucleo) ; disco: gravar e ler 128 MB na pasta do kit
    $sha = [Security.Cryptography.SHA256]::Create(); $buf = New-Object byte[] 4096; $n = 0
    $sw = [Diagnostics.Stopwatch]::StartNew(); while ($sw.ElapsedMilliseconds -lt 3000) { [void]$sha.ComputeHash($buf); $n++ }
    $cpu = [int]($n / 300)
    $arq = Join-Path $PastaKit 'backup\placar-teste.tmp'; $dado = New-Object byte[] (8MB); (New-Object Random).NextBytes($dado)
    $sw.Restart(); $fs = New-Object IO.FileStream $arq, 'Create', 'Write', 'None', 1MB, 'WriteThrough'; for ($i = 0; $i -lt 16; $i++) { $fs.Write($dado, 0, $dado.Length) }; $fs.Close(); $esc = 128 / $sw.Elapsed.TotalSeconds
    $sw.Restart(); $fs = [IO.File]::OpenRead($arq); while ($fs.Read($dado, 0, $dado.Length) -gt 0) { }; $fs.Close(); $lei = 128 / [Math]::Max(0.001, $sw.Elapsed.TotalSeconds)
    Remove-Item $arq -Force -ErrorAction SilentlyContinue
    $nota = [int]($cpu * 0.6 + [Math]::Min($esc, 3000) * 0.05 + [Math]::Min($lei, 6000) * 0.02)
    $ant = $null; if (Test-Path $ArqPlacar) { $ant = @(Import-Csv $ArqPlacar)[-1] }
    [pscustomobject]@{ Data = (Get-Date -Format 'dd/MM/yyyy HH:mm'); Nota = $nota; Cpu = $cpu; Escrita = [int]$esc; Leitura = [int]$lei } | Export-Csv $ArqPlacar -Append -NoTypeInformation -Encoding UTF8
    $r = @(It ('Nota do PC: {0} pontos' -f $nota) 'info')
    $r += It ('Processador: {0} pontos  ·  Disco: grava {1:N0} MB/s, lê {2:N0} MB/s' -f $cpu, $esc, $lei)
    if ($ant) {
        $dif = ($nota - [int]$ant.Nota) / [Math]::Max(1, [int]$ant.Nota) * 100
        $r += It ('Comparado com {0}: {1}{2:N0}%' -f $ant.Data, $(if ($dif -ge 0) { '+' } else { '' }), $dif) $(if ($dif -ge -5) { 'ok' } else { 'aviso' })
        if ($dif -lt -10) { $r += It 'Caiu bastante: rode o Raio-X para ver o motivo (calor, bateria, programa pesado)' 'info' }
    } else { $r += It 'Primeira medição guardada. Rode de novo depois de otimizar para ver a diferença' 'info' }
    $r += It 'Dica: faça o teste sempre na tomada e com os mesmos programas abertos' 'info'
    return $r
}

# ---------------- TESTE DE AQUECIMENTO (throttling) ----------------
function Test-Aquecimento([int]$Segundos = 40) {
    $nc = [Environment]::ProcessorCount
    $pool = [runspacefactory]::CreateRunspacePool(1, $nc); $pool.Open(); $jobs = @()
    $fim = (Get-Date).AddSeconds($Segundos)
    for ($i = 0; $i -lt $nc; $i++) { $p = [powershell]::Create(); $p.RunspacePool = $pool; [void]$p.AddScript({ param($f) $x = 0.0; while ((Get-Date) -lt $f) { for ($k = 0; $k -lt 200000; $k++) { $x = [Math]::Sqrt($x + $k) } } }).AddArgument($fim); $jobs += @{ P = $p; H = $p.BeginInvoke() } }
    $amostras = @()
    while ((Get-Date) -lt $fim) { Start-Sleep -Seconds 2; $c = Get-CpuAgora; $amostras += [pscustomobject]@{ Ghz = $c.Ghz; T = (Get-TempAgora) } }
    foreach ($j in $jobs) { try { [void]$j.P.EndInvoke($j.H) } catch { }; $j.P.Dispose() }; $pool.Close()
    $ini = ($amostras | Select-Object -First 3 | Measure-Object Ghz -Average).Average
    $fin = ($amostras | Select-Object -Last 3 | Measure-Object Ghz -Average).Average
    $tmax = ($amostras | Where-Object { $_.T } | Measure-Object T -Maximum).Maximum
    $queda = $(if ($ini) { ($ini - $fin) / $ini * 100 } else { 0 })
    $r = @(It ('Processador em carga total por {0} s' -f $Segundos) 'info')
    $r += It ('Velocidade: começou em {0:N2} GHz e terminou em {1:N2} GHz (queda de {2:N0}%)' -f $ini, $fin, [Math]::Max(0, $queda)) $(if ($queda -gt 15) { 'aviso' } else { 'ok' })
    if ($tmax) { $r += It ('Temperatura máxima: {0:N0} °C' -f $tmax) $(if ($tmax -ge 95) { 'aviso' } else { 'ok' }) }
    if ($queda -gt 15 -and $tmax -ge 90) { $r += It 'Resultado: perde velocidade por CALOR. Limpe as ventoinhas/saídas de ar, use base com ventilação; se for antigo, troca de pasta térmica (técnico)' 'aviso' }
    elseif ($queda -gt 15) { $r += It 'Resultado: perde velocidade por LIMITE DE ENERGIA (não é calor). Ligue na tomada e use o perfil Desempenho' 'aviso' }
    else { $r += It 'Resultado: segura a velocidade sem perder. Refrigeração em dia' }
    return $r
}

# ---------------- ARQUIVOS GRANDES ----------------
function Get-ArquivosGrandes([int]$Max = 12) {
    $l = New-Object System.Collections.Generic.List[object]
    foreach ($raiz in (Get-PastasUsuario)) {
        foreach ($f in @(Get-ChildItem -LiteralPath $raiz -Recurse -File -Force -ErrorAction SilentlyContinue | Where-Object { $_.Length -gt 300MB -and -not (([int]$_.Attributes) -band 0x441000) })) { $l.Add($f) }
    }
    $r = @(); $tot = 0
    foreach ($f in @($l | Sort-Object Length -Descending | Select-Object -First $Max)) { $tot += $f.Length; $r += It ('{0}  ·  {1}  ·  {2}' -f $f.Name, (Tamanho-Txt $f.Length), ($f.DirectoryName.Replace($env:USERPROFILE, '~'))) 'info' }
    if (-not $r.Count) { return @(It 'Nenhum arquivo acima de 300 MB nas suas pastas') }
    return @(It ('Os {0} maiores arquivos somam {1}. Apague ou mova para um HD externo/nuvem o que não precisa' -f $r.Count, (Tamanho-Txt $tot)) 'aviso') + $r
}

# ---------------- REPARAR O WINDOWS ----------------
function Invoke-RepararWindows {
    $r = @()
    $d = & DISM.exe /Online /Cleanup-Image /RestoreHealth /NoRestart 2>&1 | Out-String
    $r += $(if ($LASTEXITCODE -eq 0) { It 'DISM: imagem do Windows conferida e reparada' } else { It ('DISM terminou com código {0} (precisa de internet)' -f $LASTEXITCODE) 'aviso' })
    $s = (& sfc.exe /scannow 2>&1 | Out-String) -replace "`0", ''
    if ($s -match 'n(ã|a)o encontrou|did not find') { $r += It 'SFC: nenhum arquivo do Windows corrompido' }
    elseif ($s -match 'reparou|successfully repaired') { $r += It 'SFC: arquivos corrompidos encontrados e REPARADOS' }
    elseif ($s -match 'n(ã|a)o p(ô|o)de|unable to fix') { $r += It 'SFC: achou arquivos com problema que não conseguiu reparar (veja CBS.log)' 'aviso' }
    else { $r += It 'SFC: verificação concluída' 'info' }
    $r += It 'Reinicie o computador para terminar' 'info'
    return $r
}

# ---------------- INTEGRIDADE (contra codigo alterado) ----------------
$ArqAssinaturas = Join-Path $PastaKit 'app\assinaturas.json'
function Get-ArquivosVerificados { @(Get-ChildItem (Join-Path $PastaKit 'scripts') -Filter *.ps1) + @(Get-Item (Join-Path $PastaKit 'app\lancador.cs')) }
function New-Assinaturas {
    $h = [ordered]@{}; foreach ($f in Get-ArquivosVerificados) { $h[$f.Name] = (Get-FileHash $f.FullName -Algorithm SHA256).Hash }
    [pscustomobject]@{ Versao = '1.0'; Data = (Get-Date -Format 'yyyy-MM-dd HH:mm'); Arquivos = $h } | ConvertTo-Json -Depth 4 | Set-Content $ArqAssinaturas -Encoding UTF8
}
function Test-Integridade {
    if (-not (Test-Path $ArqAssinaturas)) { return [pscustomobject]@{ Ok = $false; Alterados = @(); Msg = 'sem lista de assinaturas' } }
    $a = (Get-Content $ArqAssinaturas -Raw | ConvertFrom-Json).Arquivos
    $alt = @()
    foreach ($f in Get-ArquivosVerificados) {
        $esp = $a.($f.Name)
        if (-not $esp) { $alt += "$($f.Name) (novo)"; continue }
        if ((Get-FileHash $f.FullName -Algorithm SHA256).Hash -ne $esp) { $alt += $f.Name }
    }
    [pscustomobject]@{ Ok = (-not $alt.Count); Alterados = $alt; Msg = $(if ($alt.Count) { 'arquivos alterados: ' + ($alt -join ', ') } else { 'todos os arquivos conferem' }) }
}
