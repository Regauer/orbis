# Desenha o icone do Otimizador: fundo branco, planeta preto e um foguete
# que vem de tras, passa pela frente e sobe para o canto superior direito.
# Gera app\otimizador.ico (16..256) e app\otimizador.png (256).
param([string]$Saida = $PSScriptRoot, [switch]$Fundo)
Add-Type -AssemblyName System.Drawing
$ErrorActionPreference = 'Stop'

function Novo-Desenho([int]$S) {
    $bmp = New-Object Drawing.Bitmap $S, $S, ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = 'AntiAlias'; $g.PixelOffsetMode = 'HighQuality'; $g.CompositingQuality = 'HighQuality'
    $g.Clear([Drawing.Color]::Transparent)
    $k = $S / 256.0
    $g.ScaleTransform($k, $k)
    $preto = [Drawing.Color]::FromArgb(255, 17, 17, 20)
    $branco = [Drawing.Color]::White
    $pequeno = ($S -le 32)

    # fundo: quadrado branco arredondado
    $r = 58; $gp = New-Object Drawing.Drawing2D.GraphicsPath
    $gp.AddArc(0, 0, 2 * $r, 2 * $r, 180, 90); $gp.AddArc(256 - 2 * $r, 0, 2 * $r, 2 * $r, 270, 90)
    $gp.AddArc(256 - 2 * $r, 256 - 2 * $r, 2 * $r, 2 * $r, 0, 90); $gp.AddArc(0, 256 - 2 * $r, 2 * $r, 2 * $r, 90, 90); $gp.CloseFigure()
    $g.FillPath((New-Object Drawing.SolidBrush $branco), $gp)
    $g.DrawPath((New-Object Drawing.Pen ([Drawing.Color]::FromArgb(40, 0, 0, 0)), 2), $gp)

    # planeta
    $cx = 106; $cy = 152; $pr = 60
    # orbita: elipse inclinada em volta do planeta
    $rx = 100; $ry = 32; $ang = -26
    $esp = $(if ($pequeno) { 14 } else { 9 })
    function Ponto([double]$t) {
        $a = $t * [Math]::PI / 180; $ca = [Math]::Cos($ang * [Math]::PI / 180); $sa = [Math]::Sin($ang * [Math]::PI / 180)
        $x = $rx * [Math]::Cos($a); $y = $ry * [Math]::Sin($a)
        New-Object Drawing.PointF ([float]($cx + $x * $ca - $y * $sa)), ([float]($cy + $x * $sa + $y * $ca))
    }
    function Arco([double]$de, [double]$ate) { $l = @(); for ($t = $de; $t -le $ate; $t += 2) { $l += Ponto $t }; [Drawing.PointF[]]$l }

    # parte de tras (sai por tras do planeta, lado esquerdo de cima)
    $penP = New-Object Drawing.Pen $preto, $esp; $penP.StartCap = 'Round'; $penP.EndCap = 'Round'; $penP.LineJoin = 'Round'
    $g.DrawLines($penP, (Arco 200 262))
    # planeta por cima da parte de tras
    $g.FillEllipse((New-Object Drawing.SolidBrush $preto), $cx - $pr, $cy - $pr, 2 * $pr, 2 * $pr)
    # parte da frente: passa na frente do planeta (borda branca) e sobe em curva ate o foguete
    $l = @(); for ($tt = 196; $tt -ge 0; $tt -= 2) { $l += Ponto $tt }
    $a0 = $l[-1]
    $alvo = New-Object Drawing.PointF 192, 72
    $gpT = New-Object Drawing.Drawing2D.GraphicsPath
    $gpT.AddLines([Drawing.PointF[]]$l)
    $gpT.AddBezier($a0, (New-Object Drawing.PointF ($a0.X + 4), ($a0.Y - 26)), (New-Object Drawing.PointF ($alvo.X - 16), ($alvo.Y + 18)), $alvo)
    $penB = New-Object Drawing.Pen $branco, ($esp + $(if ($pequeno) { 10 } else { 14 })); $penB.StartCap = 'Round'; $penB.EndCap = 'Round'; $penB.LineJoin = 'Round'
    $g.DrawPath($penB, $gpT); $g.DrawPath($penP, $gpT)

    # foguete na ponta, subindo para o canto superior direito
    $st = $g.Save()
    $g.TranslateTransform(($alvo.X + 4), ($alvo.Y - 4)); $g.RotateTransform(-45)
    $esc = $(if ($pequeno) { 1.75 } else { 1.45 }); $g.ScaleTransform($esc, $esc)
    $corpo = New-Object Drawing.Drawing2D.GraphicsPath
    $corpo.AddBezier(-6, -9, 8, -13, 22, -8, 32, 0); $corpo.AddBezier(32, 0, 22, 8, 8, 13, -6, 9); $corpo.CloseFigure()
    $aleta1 = [Drawing.PointF[]]@((New-Object Drawing.PointF -2, -8), (New-Object Drawing.PointF -14, -20), (New-Object Drawing.PointF -12, -6))
    $aleta2 = [Drawing.PointF[]]@((New-Object Drawing.PointF -2, 8), (New-Object Drawing.PointF -14, 20), (New-Object Drawing.PointF -12, 6))
    # contorno branco para o foguete se destacar da orbita
    $penC = New-Object Drawing.Pen $branco, 7; $penC.LineJoin = 'Round'
    $g.DrawPath($penC, $corpo); $g.DrawPolygon($penC, $aleta1); $g.DrawPolygon($penC, $aleta2)
    $bP = New-Object Drawing.SolidBrush $preto
    $g.FillPolygon($bP, $aleta1); $g.FillPolygon($bP, $aleta2); $g.FillPath($bP, $corpo)
    $g.FillRectangle($bP, -12, -6, 8, 12)
    if (-not $pequeno) { $g.FillEllipse((New-Object Drawing.SolidBrush $branco), 9, -4.5, 9, 9) }
    $g.Restore($st)
    $g.Dispose()
    return $bmp
}

$tams = 16, 20, 24, 32, 40, 48, 64, 96, 128, 256
$dados = @()
foreach ($s in $tams) {
    $b = Novo-Desenho $s
    if ($s -eq 256) {
        $ms = New-Object IO.MemoryStream; $b.Save($ms, [Drawing.Imaging.ImageFormat]::Png); $dados += , $ms.ToArray()
        $b.Save((Join-Path $Saida 'otimizador.png'), [Drawing.Imaging.ImageFormat]::Png)
    } else {
        $ms = New-Object IO.MemoryStream; $bw = New-Object IO.BinaryWriter $ms
        $mask = [int]([Math]::Ceiling($s / 32.0) * 4) * $s
        $bw.Write([uint32]40); $bw.Write([int32]$s); $bw.Write([int32]($s * 2)); $bw.Write([uint16]1); $bw.Write([uint16]32)
        $bw.Write([uint32]0); $bw.Write([uint32]($s * $s * 4 + $mask)); $bw.Write([int32]0); $bw.Write([int32]0); $bw.Write([uint32]0); $bw.Write([uint32]0)
        for ($y = $s - 1; $y -ge 0; $y--) { for ($x = 0; $x -lt $s; $x++) { $c = $b.GetPixel($x, $y); $bw.Write([byte]$c.B); $bw.Write([byte]$c.G); $bw.Write([byte]$c.R); $bw.Write([byte]$c.A) } }
        $bw.Write((New-Object byte[] $mask)); $bw.Flush(); $dados += , $ms.ToArray()
    }
    $b.Dispose()
}
$fs = [IO.File]::Create((Join-Path $Saida 'otimizador.ico')); $w = New-Object IO.BinaryWriter $fs
$w.Write([uint16]0); $w.Write([uint16]1); $w.Write([uint16]$tams.Count)
$off = 6 + 16 * $tams.Count
for ($i = 0; $i -lt $tams.Count; $i++) {
    $s = $tams[$i]; $d = $dados[$i]
    $w.Write([byte]($s % 256)); $w.Write([byte]($s % 256)); $w.Write([byte]0); $w.Write([byte]0)
    $w.Write([uint16]1); $w.Write([uint16]32); $w.Write([uint32]$d.Length); $w.Write([uint32]$off); $off += $d.Length
}
foreach ($d in $dados) { $w.Write($d) }
$w.Close()
'ok'