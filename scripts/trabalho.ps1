# Funções do Modo Trabalho: faxina, atualizações, duplicados, drivers
# Orbis - Copyright (C) 2026 Nícolas Regauer de Souza. Todos os direitos reservados (veja LICENSE)

function Item-T([string]$t, [string]$s = 'ok') { [pscustomobject]@{ T = $t; S = $s } }
function Tamanho-Txt([double]$b) {
    if ($b -ge 1GB) { '{0:N1} GB' -f ($b / 1GB) } elseif ($b -ge 1MB) { '{0:N0} MB' -f ($b / 1MB) } elseif ($b -gt 0) { '{0:N0} KB' -f ($b / 1KB) } else { '0 MB' }
}
# mede o espaco OCUPADO no disco (nao o tamanho anunciado) e nunca entra em atalhos de pasta
function Initialize-OrbisDisco {
    if ('OrbisDisco' -as [type]) { return }
    Add-Type -TypeDefinition @"
using System; using System.IO; using System.Collections.Generic; using System.Runtime.InteropServices;
public static class OrbisDisco {
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)] static extern uint GetCompressedFileSizeW(string f, out uint alto);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)] static extern bool DeleteFileW(string f);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)] static extern bool RemoveDirectoryW(string f);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)] static extern bool SetFileAttributesW(string f, uint a);
    static void Varrer(string raiz, List<FileInfo> arqs, List<DirectoryInfo> dirs) {
        var pilha = new Stack<DirectoryInfo>(); pilha.Push(new DirectoryInfo(raiz));
        while (pilha.Count > 0) {
            FileSystemInfo[] itens;
            try { itens = pilha.Pop().GetFileSystemInfos(); } catch { continue; }
            foreach (var i in itens) {
                if ((i.Attributes & FileAttributes.ReparsePoint) != 0) continue;
                var d = i as DirectoryInfo;
                if (d != null) { dirs.Add(d); pilha.Push(d); } else arqs.Add((FileInfo)i);
            }
        }
    }
    static long Ocupa(FileInfo f) {
        uint alto; uint baixo = GetCompressedFileSizeW(@"\\?\" + f.FullName, out alto);
        if (baixo == 0xFFFFFFFF && Marshal.GetLastWin32Error() != 0) { try { return f.Length; } catch { return 0; } }
        return ((long)alto << 32) + baixo;
    }
    public static long Ocupado(string f) { return Ocupa(new FileInfo(f)); }
    static bool Velho(FileSystemInfo i, int dias) { return dias <= 0 || i.LastWriteTime < DateTime.Now.AddDays(-dias); }
    public static long Medir(string raiz, int dias) {
        var a = new List<FileInfo>(); var d = new List<DirectoryInfo>(); Varrer(raiz, a, d);
        long s = 0; foreach (var f in a) if (Velho(f, dias)) s += Ocupa(f);
        return s;
    }
    public static void Limpar(string raiz, int dias) {
        var a = new List<FileInfo>(); var d = new List<DirectoryInfo>(); Varrer(raiz, a, d);
        foreach (var f in a) {
            if (!Velho(f, dias)) continue;
            string p = @"\\?\" + f.FullName;
            if ((f.Attributes & FileAttributes.ReadOnly) != 0) SetFileAttributesW(p, 128);
            DeleteFileW(p);
        }
        d.Sort((x, y) => y.FullName.Length.CompareTo(x.FullName.Length));
        foreach (var p in d) if (dias <= 0 || p.CreationTime < DateTime.Now.AddDays(-dias)) RemoveDirectoryW(@"\\?\" + p.FullName);
    }
}
"@
}
function Soma-Pasta([string]$p, [int]$dias = 0) {
    if (-not $p -or -not (Test-Path -LiteralPath $p)) { return 0 }
    Initialize-OrbisDisco
    return [OrbisDisco]::Medir((Get-Item -LiteralPath $p -Force).FullName, $dias)
}
# apaga e mede de novo: devolve so o que saiu do disco
function Limpar-Pasta([string]$p, [int]$dias = 0) {
    if (-not $p -or -not (Test-Path -LiteralPath $p)) { return 0 }
    Initialize-OrbisDisco
    $c = (Get-Item -LiteralPath $p -Force).FullName
    $antes = [OrbisDisco]::Medir($c, $dias)
    [OrbisDisco]::Limpar($c, $dias)
    return [Math]::Max(0, $antes - [OrbisDisco]::Medir($c, $dias))
}
# navegadores: so as pastas de CACHE
$Navegadores = @(
    @{ Nome = 'Google Chrome'; Proc = 'chrome'; Base = (Join-Path $env:LOCALAPPDATA 'Google\Chrome\User Data') }
    @{ Nome = 'Microsoft Edge'; Proc = 'msedge'; Base = (Join-Path $env:LOCALAPPDATA 'Microsoft\Edge\User Data') }
    @{ Nome = 'Brave'; Proc = 'brave'; Base = (Join-Path $env:LOCALAPPDATA 'BraveSoftware\Brave-Browser\User Data') }
    @{ Nome = 'Opera'; Proc = 'opera'; Base = (Join-Path $env:LOCALAPPDATA 'Opera Software\Opera Stable') }
    @{ Nome = 'Opera GX'; Proc = 'opera'; Base = (Join-Path $env:LOCALAPPDATA 'Opera Software\Opera GX Stable') }
    @{ Nome = 'Vivaldi'; Proc = 'vivaldi'; Base = (Join-Path $env:LOCALAPPDATA 'Vivaldi\User Data') }
    @{ Nome = 'Firefox'; Proc = 'firefox'; Base = (Join-Path $env:LOCALAPPDATA 'Mozilla\Firefox\Profiles') }
)
function Get-PastasCacheNavegador($n) {
    $b = $n.Base; $r = @()
    if (-not (Test-Path -LiteralPath $b)) { return $r }
    if ($n.Proc -eq 'firefox') {
        foreach ($pf in @(Get-ChildItem -LiteralPath $b -Directory -ErrorAction SilentlyContinue)) { $r += Join-Path $pf.FullName 'cache2' }
        return $r
    }
    $perfis = @(Get-Item -LiteralPath $b) + @(Get-ChildItem -LiteralPath $b -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -eq 'Default' -or $_.Name -like 'Profile *' })
    foreach ($pf in $perfis) {
        foreach ($s in 'Cache', 'Code Cache', 'GPUCache', 'DawnCache', 'DawnGraphiteCache', 'DawnWebGPUCache', 'Service Worker\ScriptCache') { $r += Join-Path $pf.FullName $s }
    }
    foreach ($s in 'GrShaderCache', 'ShaderCache', 'GraphiteDawnCache') { $r += Join-Path $b $s }
    return @($r | Where-Object { Test-Path -LiteralPath $_ })
}

# FAXINA
$PastasErros = @((Join-Path $env:LOCALAPPDATA 'CrashDumps'), (Join-Path $env:ProgramData 'Microsoft\Windows\WER\ReportArchive'),
                 (Join-Path $env:ProgramData 'Microsoft\Windows\WER\ReportQueue'), (Join-Path $env:SystemRoot 'Minidump'), (Join-Path $env:SystemRoot 'LiveKernelReports'))
$PastaDO = Join-Path $env:SystemRoot 'ServiceProfiles\NetworkService\AppData\Local\Microsoft\Windows\DeliveryOptimization\Cache'
$PastaWUDown = Join-Path $env:SystemRoot 'SoftwareDistribution\Download'

function Get-TamanhoLixeira {
    try {
        $sh = New-Object -ComObject Shell.Application; $s = 0; $n = 0
        foreach ($i in @($sh.Namespace(10).Items())) { try { $s += [double]$i.ExtendedProperty('Size'); $n++ } catch { } }
        return @{ B = $s; N = $n }
    } catch { return @{ B = 0; N = 0 } }
}

# Mede o que da para limpar
function Get-ItensFaxina {
    $r = @()
    $tmp = (Soma-Pasta $env:TEMP 1) + (Soma-Pasta (Join-Path $env:SystemRoot 'Temp') 1)
    $r += [pscustomobject]@{ Id = 'Temp'; Nome = 'Arquivos temporários'; Desc = 'sobras de instalações e programas (mais de 1 dia)'; B = $tmp; Aviso = '' }
    $lx = Get-TamanhoLixeira
    $r += [pscustomobject]@{ Id = 'Lixeira'; Nome = 'Lixeira'; Desc = $(if ($lx.N) { '{0} itens; apaga de vez' -f $lx.N } else { 'vazia' }); B = $lx.B; Aviso = '' }
    $nb = 0; $abertos = @(); $achados = @()
    foreach ($n in $Navegadores) {
        $pastas = @(Get-PastasCacheNavegador $n); if (-not $pastas.Count) { continue }
        $achados += $n.Nome
        if (Get-Process -Name $n.Proc -ErrorAction SilentlyContinue) { $abertos += $n.Nome; continue }
        foreach ($p in $pastas) { $nb += Soma-Pasta $p }
    }
    $descN = if ($achados.Count) { 'só o cache: senhas, histórico e abas ficam' } else { 'nenhum navegador encontrado' }
    $r += [pscustomobject]@{ Id = 'Navegadores'; Nome = 'Cache dos navegadores'; Desc = $descN; B = $nb; Aviso = $(if ($abertos.Count) { 'feche ' + ($abertos -join ', ') + ' para limpar' } else { '' }) }
    $er = 0; foreach ($p in $PastasErros) { $er += Soma-Pasta $p 30 }
    $r += [pscustomobject]@{ Id = 'Erros'; Nome = 'Relatórios de erro antigos'; Desc = 'travamentos com mais de 30 dias'; B = $er; Aviso = '' }
    $wu = (Soma-Pasta $PastaDO) + (Soma-Pasta $PastaWUDown 10)
    $r += [pscustomobject]@{ Id = 'Atualizacoes'; Nome = 'Sobras de atualizações'; Desc = 'cópias de downloads do Windows Update; ele pode baixar de novo'; B = $wu; Aviso = '' }
    return $r
}

# Frase com o que saiu e o que ficou, sempre medidos
function Resultado-Faxina([string]$Nome, [double]$Saiu, [double]$Ficou) {
    if ($Ficou -gt 1MB) { return (Item-T ('{0}: {1} liberados; {2} ficaram (em uso)' -f $Nome, (Tamanho-Txt $Saiu), (Tamanho-Txt $Ficou)) 'aviso') }
    if ($Saiu -le 0) { return (Item-T ($Nome + ': já estava limpo') 'info') }
    return (Item-T ('{0}: {1} liberados' -f $Nome, (Tamanho-Txt $Saiu)))
}
function Get-LivreDisco { try { return [double](New-Object IO.DriveInfo ($env:SystemDrive)).AvailableFreeSpace } catch { return 0 } }

function Invoke-Faxina([string[]]$Ids) {
    $res = @(); $total = 0; $livre = Get-LivreDisco
    foreach ($id in $Ids) {
        switch ($id) {
            'Temp' {
                $wt = Join-Path $env:SystemRoot 'Temp'
                $b = (Limpar-Pasta $env:TEMP 1) + (Limpar-Pasta $wt 1); $total += $b
                $res += Resultado-Faxina 'Temporários' $b ((Soma-Pasta $env:TEMP 1) + (Soma-Pasta $wt 1))
            }
            'Lixeira' {
                $lx = Get-TamanhoLixeira
                try { Clear-RecycleBin -Force -ErrorAction Stop } catch { }
                if ((Get-TamanhoLixeira).N -gt 0) {
                    # plano B: a funcao do proprio Windows
                    try { if (-not ('OrbisLixeira' -as [type])) { Add-Type -Name OrbisLixeira -Namespace '' -MemberDefinition '[DllImport("shell32.dll", CharSet=CharSet.Unicode)] public static extern int SHEmptyRecycleBin(IntPtr h, string root, uint flags);' }; [void][OrbisLixeira]::SHEmptyRecycleBin([IntPtr]::Zero, $null, 7) } catch { }
                }
                $dep = Get-TamanhoLixeira; $b = [Math]::Max(0, $lx.B - $dep.B); $total += $b
                if ($dep.N -gt 0) { $res += Item-T ('Lixeira: saíram ' + (Tamanho-Txt $b) + ', mas ' + $dep.N + ' item(ns) ficaram (em uso ou sem permissão)') 'aviso' }
                else { $res += Item-T ('Lixeira vazia: ' + (Tamanho-Txt $b) + ' liberados') }
            }
            'Navegadores' {
                $b = 0; $fica = 0; $pulados = @()
                foreach ($n in $Navegadores) {
                    $pastas = @(Get-PastasCacheNavegador $n); if (-not $pastas.Count) { continue }
                    if (Get-Process -Name $n.Proc -ErrorAction SilentlyContinue) { $pulados += $n.Nome; continue }
                    foreach ($p in $pastas) { $b += Limpar-Pasta $p; $fica += Soma-Pasta $p }
                }
                $total += $b
                if ($b -gt 0 -or -not $pulados.Count) { $res += Resultado-Faxina 'Cache dos navegadores' $b $fica }
                if ($pulados.Count) { $res += Item-T ('Não limpei ' + ($pulados -join ', ') + ' porque estava aberto') 'aviso' }
            }
            'Erros' {
                $b = 0; $fica = 0; foreach ($p in $PastasErros) { $b += Limpar-Pasta $p 30; $fica += Soma-Pasta $p 30 }
                $total += $b; $res += Resultado-Faxina 'Relatórios de erro' $b $fica
            }
            'Atualizacoes' {
                $antes = (Soma-Pasta $PastaDO) + (Soma-Pasta $PastaWUDown 10)
                try { Delete-DeliveryOptimizationCache -Force -ErrorAction Stop } catch { }
                [void](Limpar-Pasta $PastaWUDown 10)
                $fica = (Soma-Pasta $PastaDO) + (Soma-Pasta $PastaWUDown 10)
                $b = [Math]::Max(0, $antes - $fica); $total += $b
                $res += Resultado-Faxina 'Sobras de atualizações' $b $fica
            }
        }
    }
    $agora = Get-LivreDisco
    $topo = @(Item-T $(if ($total -gt 0) { 'Saíram do disco: ' + (Tamanho-Txt $total) + ' (medido antes e depois)' } else { 'Nada foi liberado desta vez' }) 'info')
    if ($livre -gt 0 -and $agora -gt 0) { $topo += Item-T ('Espaço livre em {0} {1:N1} GB → {2:N1} GB' -f $env:SystemDrive, ($livre / 1GB), ($agora / 1GB)) 'info' }
    $res += Item-T 'Cache e temporários voltam a crescer com o uso: é normal' 'info'
    return ($topo + $res)
}
# ATUALIZACOES
function Get-StatusAtualizacoes {
    $r = @{ Pendentes = -1; Lista = @(); UltimaDias = -1; Reiniciar = $false; Erro = '' }
    try {
        $s = New-Object -ComObject Microsoft.Update.Session
        $se = $s.CreateUpdateSearcher()
        try {
            $hist = @($se.QueryHistory(0, 40) | Where-Object { $_.ResultCode -eq 2 -and $_.Operation -eq 1 })
            if ($hist.Count) { $r.UltimaDias = [int]((Get-Date) - ($hist | Sort-Object Date -Descending)[0].Date).TotalDays }
        } catch { }
        $res = $se.Search("IsInstalled=0 and IsHidden=0 and Type='Software'")
        $l = @()
        foreach ($u in $res.Updates) { if (-not $u.BrowseOnly) { $l += [string]$u.Title } }
        $r.Pendentes = $l.Count; $r.Lista = $l
    } catch { $r.Erro = $_.Exception.Message }
    try { $r.Reiniciar = (New-Object -ComObject Microsoft.Update.SystemInfo).RebootRequired } catch { }
    return $r
}
function Get-StatusDrivers {
    $p = $null; try { $p = Get-PerfilComputador } catch { }
    $prob = @()
    foreach ($d in @(Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.Status -in 'Error', 'Degraded' })) {
        $nome = [string]$d.FriendlyName
        if ($d.Class -eq 'Display' -and $p -and $p.GpuDedicadaDefeito) { continue }
        $prob += $(if ($nome) { $nome } else { $d.InstanceId })
    }
    $velhos = @()
    $lim = (Get-Date).AddYears(-3)
    foreach ($d in @(Get-CimInstance Win32_PnPSignedDriver -ErrorAction SilentlyContinue | Where-Object { $_.DeviceClass -in 'DISPLAY', 'NET', 'MEDIA', 'BLUETOOTH' -and $_.DriverDate -and $_.DriverDate -lt $lim -and $_.DriverProviderName -notmatch '^Microsoft' })) {
        $velhos += ('{0} ({1:yyyy})' -f $d.DeviceName, $d.DriverDate)
    }
    return @{ Problemas = @($prob | Select-Object -Unique); Velhos = @($velhos | Select-Object -Unique) }
}
function Get-RelatorioAtualizacoes {
    $r = @()
    $w = Get-StatusAtualizacoes
    if ($w.Erro) { $r += Item-T ('Não consegui consultar o Windows Update (sem internet?): ' + $w.Erro) 'aviso' }
    elseif ($w.Pendentes -eq 0) { $r += Item-T 'Windows em dia: nenhuma atualização esperando' }
    else {
        $r += Item-T ('Windows: {0} atualização(ões) esperando' -f $w.Pendentes) 'aviso'
        foreach ($t in @($w.Lista | Select-Object -First 4)) { $r += Item-T ('   ' + $t) 'info' }
    }
    if ($w.UltimaDias -ge 0) { $r += Item-T ('Última atualização instalada há {0} dia(s)' -f $w.UltimaDias) $(if ($w.UltimaDias -gt 45) { 'aviso' } else { 'info' }) }
    if ($w.Reiniciar) { $r += Item-T 'O Windows está esperando você reiniciar para terminar uma atualização' 'aviso' }
    $d = Get-StatusDrivers
    if ($d.Problemas.Count) { foreach ($x in $d.Problemas) { $r += Item-T ('Driver com problema: ' + $x) 'aviso' } }
    else { $r += Item-T 'Nenhum aparelho com problema de driver' }
    if ($d.Velhos.Count) {
        $r += Item-T ('Drivers com mais de 3 anos: ' + (($d.Velhos | Select-Object -First 3) -join ', ')) 'info'
        $r += Item-T 'Drivers: atualize pelo app do fabricante (MyASUS, Acer Care Center, Lenovo Vantage...) ou pelo Windows Update' 'info'
    }
    return $r
}
# Instala as atualizacoes de PROGRAMA do Windows
function Install-AtualizacoesWindows {
    $r = @()
    try {
        $s = New-Object -ComObject Microsoft.Update.Session
        $res = $s.CreateUpdateSearcher().Search("IsInstalled=0 and IsHidden=0 and Type='Software'")
        $col = New-Object -ComObject Microsoft.Update.UpdateColl
        foreach ($u in $res.Updates) {
            if ($u.BrowseOnly -or $u.Title -match 'NVIDIA|GeForce|Preview|Visualiza') { continue }
            if (-not $u.EulaAccepted) { try { $u.AcceptEula() } catch { } }
            [void]$col.Add($u)
        }
        if ($col.Count -eq 0) { return @(Item-T 'Nada para instalar: o Windows já está em dia') }
        $dl = $s.CreateUpdateDownloader(); $dl.Updates = $col; [void]$dl.Download()
        $ins = $s.CreateUpdateInstaller(); $ins.Updates = $col
        $out = $ins.Install()
        for ($i = 0; $i -lt $col.Count; $i++) {
            $c = $out.GetUpdateResult($i).ResultCode
            $r += Item-T ($col.Item($i).Title) $(if ($c -eq 2) { 'ok' } else { 'aviso' })
        }
        if ($out.RebootRequired) { $r += Item-T 'Reinicie o computador quando puder para terminar' 'aviso' }
        else { $r += Item-T 'Atualizações instaladas' 'info' }
    } catch { $r += Item-T ('Não consegui atualizar: ' + $_.Exception.Message) 'aviso' }
    return $r
}

# STATUS RAPIDO
function Get-StatusTrabalho {
    $r = @{}
    try { $v = Get-Volume -DriveLetter ($env:SystemDrive.TrimEnd(':')); $r.LivreGB = $v.SizeRemaining / 1GB; $r.TotalGB = $v.Size / 1GB } catch { }
    try { $r.Lixo = (@(Get-ItensFaxina) | Measure-Object B -Sum).Sum } catch { }
    try { $d = Get-StatusDrivers; $r.DriversProb = $d.Problemas.Count; $r.DriversVelhos = $d.Velhos.Count } catch { }
    try { $os = Get-CimInstance Win32_OperatingSystem -Property FreePhysicalMemory, TotalVisibleMemorySize; $r.RamUso = 1 - ($os.FreePhysicalMemory / $os.TotalVisibleMemorySize) } catch { }
    return $r
}

# ARQUIVOS DUPLICADOS
function Get-PastasUsuario {
    $l = @()
    foreach ($k in 'Desktop', 'MyDocuments', 'MyPictures', 'MyVideos', 'MyMusic') { try { $l += [Environment]::GetFolderPath($k) } catch { } }
    $l += Join-Path $env:USERPROFILE 'Downloads'
    return @($l | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -Unique)
}
function Get-HashParcial([string]$f, [int]$n = 65536) {
    $fs = $null
    try {
        $fs = [IO.File]::Open($f, 'Open', 'Read', 'ReadWrite')
        $buf = New-Object byte[] ([Math]::Min($n, $fs.Length)); [void]$fs.Read($buf, 0, $buf.Length)
        return [BitConverter]::ToString((New-Object Security.Cryptography.SHA1Managed).ComputeHash($buf))
    } catch { return $null } finally { if ($fs) { $fs.Dispose() } }
}
function Find-Duplicados([int]$MinKB = 100, [int]$MaxArquivos = 40000) {
    $pular = 0x1000 -bor 0x4 -bor 0x400000 -bor 0x40000
    $porTam = @{}; $n = 0
    # varre pasta por pasta: uma pasta protegida e pulada sem parar o resto
    $pilha = New-Object System.Collections.Stack
    foreach ($raiz in Get-PastasUsuario) { $pilha.Push((New-Object IO.DirectoryInfo $raiz)) }
    while ($pilha.Count -and $n -lt $MaxArquivos) {
        $d = $pilha.Pop()
        if ($d.Name -in 'node_modules', '.git', 'AppData', '$RECYCLE.BIN') { continue }
        try { foreach ($s in $d.GetDirectories()) { if (-not (([int]$s.Attributes) -band 0x400)) { $pilha.Push($s) } } } catch { continue }
        try { $arqs = $d.GetFiles() } catch { continue }
        foreach ($i in $arqs) {
            if ($i.Length -lt $MinKB * 1KB -or (([int]$i.Attributes) -band $pular)) { continue }
            if (-not $porTam.ContainsKey($i.Length)) { $porTam[$i.Length] = New-Object System.Collections.Generic.List[object] }
            $porTam[$i.Length].Add($i); $n++
            if ($n -ge $MaxArquivos) { break }
        }
    }
    $grupos = @()
    foreach ($lista in $porTam.Values) {
        if ($lista.Count -lt 2) { continue }
        $porParc = @{}
        foreach ($i in $lista) { $h = Get-HashParcial $i.FullName; if ($h) { if (-not $porParc[$h]) { $porParc[$h] = @() }; $porParc[$h] += $i } }
        foreach ($cand in $porParc.Values) {
            if ($cand.Count -lt 2) { continue }
            $porHash = @{}
            foreach ($i in $cand) { try { $h = (Get-FileHash -LiteralPath $i.FullName -Algorithm SHA256 -ErrorAction Stop).Hash; if (-not $porHash[$h]) { $porHash[$h] = @() }; $porHash[$h] += $i } catch { } }
            foreach ($g in $porHash.Values) {
                if ($g.Count -lt 2) { continue }
                $ord = @($g | Sort-Object CreationTime, { $_.FullName.Length })
                $grupos += [pscustomobject]@{ Nome = $ord[0].Name; Tam = $ord[0].Length; Fica = $ord[0].FullName; Copias = @($ord | Select-Object -Skip 1 | ForEach-Object { $_.FullName }); Sobra = $ord[0].Length * ($ord.Count - 1) }
            }
        }
    }
    return @($grupos | Sort-Object Sobra -Descending)
}
# Manda as copias para a LIXEIRA
function Remove-Duplicados([string[]]$Caminhos) {
    Add-Type -AssemblyName Microsoft.VisualBasic
    $ok = 0; $b = 0; $falhas = 0
    foreach ($c in $Caminhos) {
        try {
            $t = (Get-Item -LiteralPath $c -ErrorAction Stop).Length
            [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile($c, 'OnlyErrorDialogs', 'SendToRecycleBin')
            if (Test-Path -LiteralPath $c) { $falhas++; continue }
            $ok++; $b += $t
        } catch { $falhas++ }
    }
    $r = @(Item-T ('{0} cópia(s) na Lixeira: {1} liberados quando esvaziar a Lixeira' -f $ok, (Tamanho-Txt $b)))
    if ($falhas) { $r += Item-T ('{0} arquivo(s) não foram movidos (em uso ou protegidos)' -f $falhas) 'aviso' }
    $r += Item-T 'Mudou de ideia? Abra a Lixeira e clique em Restaurar' 'info'
    return $r
}

# NAVEGADORES
function Get-RelatorioNavegadores {
    $r = @()
    $os = Get-CimInstance Win32_OperatingSystem -Property TotalVisibleMemorySize
    $totalMB = $os.TotalVisibleMemorySize / 1KB
    $vistos = @{}
    foreach ($n in $Navegadores) {
        if ($vistos[$n.Proc]) { continue }; $vistos[$n.Proc] = $true
        $ps = @(Get-Process -Name $n.Proc -ErrorAction SilentlyContinue)
        if (-not $ps.Count) { continue }
        $mb = ($ps | Measure-Object WorkingSet64 -Sum).Sum / 1MB
        $nome = $(if ($n.Proc -eq 'opera') { 'Opera' } else { $n.Nome })
        $r += Item-T ('{0}: {1:N0} MB de RAM ({2:N0}% da memória) em {3} processos' -f $nome, $mb, ($mb / $totalMB * 100), $ps.Count) $(if ($mb -gt 0.3 * $totalMB) { 'aviso' } else { 'ok' })
    }
    if (-not $r.Count) { $r += Item-T 'Nenhum navegador aberto agora. Abra o seu e clique de novo para medir.' 'info' }
    $r += Item-T 'Abas paradas gastam RAM. Chrome: Configurações > Desempenho > Economia de memória. Edge: Configurações > Sistema e desempenho > Eficiência' 'info'
    $r += Item-T 'Extensões pesam em todas as abas: remova as que não usa' 'info'
    $r += Item-T 'Chrome e Edge: desligue "continuar rodando em segundo plano" ao fechar' 'info'
    return $r
}
function Open-DesempenhoNavegador {
    # abre a pagina de desempenho do navegador mais usado agora
    foreach ($x in @(@('chrome', 'chrome://settings/performance'), @('msedge', 'edge://settings/system'), @('brave', 'brave://settings/performance'))) {
        if (Get-Process -Name $x[0] -ErrorAction SilentlyContinue) { try { Start-Process $x[0] $x[1]; return } catch { } }
    }
    foreach ($x in @(@('chrome', 'chrome://settings/performance'), @('msedge', 'edge://settings/system'))) { try { Start-Process $x[0] $x[1] -ErrorAction Stop; return } catch { } }
}

# telas de detalhe
function Get-RelatorioDrivers {
    $r = @()
    $p = $null; try { $p = Get-PerfilComputador } catch { }
    $prob = @(Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.Status -in 'Error', 'Degraded', 'Unknown' })
    foreach ($d in $prob) {
        $n = $(if ($d.FriendlyName) { $d.FriendlyName } else { $d.InstanceId })
        if ($d.Class -eq 'Display' -and $p -and $p.GpuDedicadaDefeito) { $r += Item-T ($n + ': placa de vídeo com defeito de hardware (não tem driver que resolva)') 'info'; continue }
        $r += Item-T ('Com problema: ' + $n) 'aviso'
    }
    $lim = (Get-Date).AddYears(-3)
    $todos = @(Get-CimInstance Win32_PnPSignedDriver -ErrorAction SilentlyContinue | Where-Object { $_.DriverDate -and $_.DeviceName -and $_.DriverDate.Year -ge 2000 -and $_.DriverProviderName -notmatch '^Microsoft' -and $_.DeviceClass -in 'DISPLAY', 'NET', 'MEDIA', 'BLUETOOTH', 'HDC', 'SCSIADAPTER', 'CAMERA', 'IMAGE', 'BIOMETRIC' })
    $velhos = @($todos | Where-Object { $_.DriverDate -lt $lim } | Sort-Object DriverDate | Group-Object DeviceName | ForEach-Object { $_.Group[0] })
    foreach ($d in ($velhos | Select-Object -First 10)) { $r += Item-T ('{0}  ·  {1:dd/MM/yyyy}  ·  {2}' -f $d.DeviceName, $d.DriverDate, $d.DriverProviderName) 'aviso' }
    if ($velhos.Count -gt 10) { $r += Item-T ('… e mais {0}' -f ($velhos.Count - 10)) 'info' }
    if (-not $prob.Count -and -not $velhos.Count) { $r += Item-T 'Todos os drivers principais estão em dia (menos de 3 anos) e funcionando' }
    $r += Item-T ('Conferidos: {0} drivers de vídeo, rede, áudio, Bluetooth, câmera e disco' -f $todos.Count) 'info'
    $r += Item-T 'Para atualizar: "Abrir atualizador" (assistente do fabricante ou atualizações opcionais do Windows)' 'info'
    return $r
}
function Open-AtualizadorDrivers {
    $dsa = @('C:\Program Files (x86)\Intel\Driver and Support Assistant\DSATray.exe', 'C:\Program Files\Intel\Driver and Support Assistant\DSATray.exe') | Where-Object { Test-Path $_ } | Select-Object -First 1
    if ($dsa) { Start-Process 'https://www.intel.com.br/content/www/br/pt/support/intel-driver-support-assistant.html' } else { Start-Process 'ms-settings:windowsupdate-optionalupdates' }
}
function Get-TopProcessos([string]$Por = 'RAM') {
    $r = @()
    if ($Por -eq 'RAM') {
        $os = Get-CimInstance Win32_OperatingSystem -Property FreePhysicalMemory, TotalVisibleMemorySize
        $r += Item-T ('Memória: {0:N1} GB livres de {1:N1} GB' -f ($os.FreePhysicalMemory / 1MB), ($os.TotalVisibleMemorySize / 1MB)) 'info'
        $g = Get-Process | Group-Object ProcessName | ForEach-Object { [pscustomobject]@{ N = $_.Name; MB = ($_.Group | Measure-Object WorkingSet64 -Sum).Sum / 1MB; Q = $_.Count } } | Sort-Object MB -Descending | Select-Object -First 8
        foreach ($x in $g) { $r += Item-T ('{0}  ·  {1:N0} MB{2}' -f $x.N, $x.MB, $(if ($x.Q -gt 1) { "  ($($x.Q) processos)" } else { '' })) $(if ($x.MB -gt 1500) { 'aviso' } else { 'ok' }) }
        $r += Item-T 'Fechar o que não está usando libera memória na hora' 'info'
    } else {
        $nc = [Environment]::ProcessorCount
        $l = @(Get-CimInstance Win32_PerfFormattedData_PerfProc_Process -ErrorAction SilentlyContinue | Where-Object { $_.Name -notin '_Total', 'Idle' } | Sort-Object PercentProcessorTime -Descending | Select-Object -First 8)
        try { $z = @(Get-TempZonas); if ($z.Count) { $r += Item-T ('Temperatura agora: {0:N0} °C' -f ($z | Measure-Object -Maximum).Maximum) 'info' } } catch { }
        foreach ($x in $l) { $pc = $x.PercentProcessorTime / $nc; if ($pc -lt 0.5) { continue }; $r += Item-T ('{0}  ·  {1:N1}% da CPU' -f ($x.Name -replace '#\d+$', ''), $pc) $(if ($pc -gt 25) { 'aviso' } else { 'ok' }) }
        if ($r.Count -le 1) { $r += Item-T 'Nada pesando no processador agora' }
        $r += Item-T 'Acima de 85 °C jogando: use o perfil Desempenho (ventoinhas no máximo) e uma base com ventilação' 'info'
    }
    return $r
}
function Get-RelatorioEnergia {
    $r = @()
    try { $pl = (powercfg /getactivescheme) -replace '^.*\(|\).*$', ''; $r += Item-T ('Plano de energia do Windows: ' + $pl) 'info' } catch { }
    try { $r += Item-T ('Perfil do kit: ' + (Get-PerfilAtual)) 'ok' } catch { }
    try { $ac = Get-AcerStatus; if ($ac) { $r += Item-T ('Modo Acer: {0}  ·  ventoinhas {1} / {2} rpm' -f $ac.Modo, $ac.RpmCPU, $ac.RpmGPU) 'info' } } catch { }
    try { $p = [System.Windows.Forms.SystemInformation]::PowerStatus; $r += Item-T $(if ([string]$p.PowerLineStatus -eq 'Online') { 'Na tomada: desempenho total liberado' } else { 'Na bateria: o Windows segura o desempenho; para jogar, ligue na tomada' }) $(if ([string]$p.PowerLineStatus -eq 'Online') { 'ok' } else { 'aviso' }) } catch { }
    $r += Item-T 'Desempenho = jogar  ·  Fresco = mais frio e silencioso  ·  Normal = dia a dia' 'info'
    return $r
}

# DRIVERS pelo Windows Update
function Get-AtualizacoesDrivers {
    $p = $null; try { $p = Get-PerfilComputador } catch { }
    $eqApo = Test-Path (Join-Path $env:ProgramFiles 'EqualizerAPO')
    $l = @()
    $s = New-Object -ComObject Microsoft.Update.Session
    $se = $s.CreateUpdateSearcher(); $se.Online = $true
    $res = $se.Search("IsInstalled=0 and Type='Driver'")
    foreach ($u in $res.Updates) {
        $tit = [string]$u.Title; $fab = [string]$u.DriverManufacturer; $mod = [string]$u.DriverModel; $cls = [string]$u.DriverClass
        $bloq = $false; $motivo = ''; $aviso = ''
        if ("$tit $fab $mod" -match 'NVIDIA|GeForce') { $bloq = $true; $motivo = 'bloqueado: placa NVIDIA com defeito (instalar travaria o PC)' }
        elseif ($cls -match 'Display' -and $p -and $p.GpuDedicadaDefeito) { $bloq = $true; $motivo = 'bloqueado: placa de vídeo com defeito' }
        elseif ($u.IsHidden) { continue }
        if (-not $bloq -and $eqApo -and "$tit $mod" -match 'AudioProcessingObject|APO|Audio') { $aviso = 'áudio: pode soltar o fone do Equalizer APO/Peace (marque de novo no Device Selector depois)' }
        $l += [pscustomobject]@{ Id = [string]$u.Identity.UpdateID; Nome = $(if ($mod) { $mod } else { $tit }); Fab = $fab; Titulo = $tit
                                 Data = $(try { $u.DriverVerDate.ToString('dd/MM/yyyy') } catch { '' }); Bloqueado = $bloq; Motivo = $motivo; Aviso = $aviso }
    }
    return $l
}
function Install-AtualizacoesDrivers([string[]]$Ids) {
    $r = @()
    try {
        $s = New-Object -ComObject Microsoft.Update.Session
        $se = $s.CreateUpdateSearcher(); $se.Online = $true
        $res = $se.Search("IsInstalled=0 and Type='Driver'")
        $col = New-Object -ComObject Microsoft.Update.UpdateColl
        foreach ($u in $res.Updates) {
            if ($Ids -notcontains [string]$u.Identity.UpdateID) { continue }
            if ("$($u.Title) $($u.DriverManufacturer) $($u.DriverModel)" -match 'NVIDIA|GeForce') { continue }
            if (-not $u.EulaAccepted) { try { $u.AcceptEula() } catch { } }
            [void]$col.Add($u)
        }
        if ($col.Count -eq 0) { return @(Item-T 'Nada para instalar' 'info') }
        try { Checkpoint-Computer -Description ('Otimizador Gamer - antes de drivers ' + (Get-Date -Format 'dd/MM')) -RestorePointType DEVICE_DRIVER_INSTALL -ErrorAction Stop; $r += Item-T 'Ponto de restauração criado antes (para voltar se algo der errado)' 'info' } catch { $r += Item-T 'Não deu para criar ponto de restauração agora (o Windows só deixa 1 por dia)' 'info' }
        $dl = $s.CreateUpdateDownloader(); $dl.Updates = $col; [void]$dl.Download()
        $ins = $s.CreateUpdateInstaller(); $ins.Updates = $col; $out = $ins.Install()
        for ($i = 0; $i -lt $col.Count; $i++) {
            $c = $out.GetUpdateResult($i).ResultCode
            $r += Item-T ($col.Item($i).Title + $(if ($c -eq 2) { ': instalado' } else { ': não instalou (código ' + $c + ')' })) $(if ($c -eq 2) { 'ok' } else { 'aviso' })
        }
        if ($out.RebootRequired) { $r += Item-T 'Reinicie o computador para terminar' 'aviso' }
    } catch { $r += Item-T ('Não consegui instalar: ' + $_.Exception.Message) 'aviso' }
    return $r
}
