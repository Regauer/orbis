# Prepara o logo (app\logo\logo-original.png: desenho em fundo preto):
#  - logo-escuro.png : fundo transparente, partes brancas e azuis (para fundo escuro)
#  - logo-claro.png  : igual, mas o branco vira quase preto (para fundo claro)
#  - otimizador.png / otimizador.ico : icone do app (quadrado preto arredondado + logo)
param([string]$Pasta = $PSScriptRoot)
Add-Type -AssemblyName System.Drawing
if (-not ('LogoUtil' -as [type])) {
    Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices;
public static class LogoUtil {
    // fundo preto -> transparente; cor = cor / alfa (mantem o anti-serrilhado)
    public static Bitmap Recortar(Bitmap src, bool claro, out Rectangle caixa) {
        int w = src.Width, h = src.Height;
        Bitmap b32 = new Bitmap(w, h, PixelFormat.Format32bppArgb);
        using (Graphics g = Graphics.FromImage(b32)) g.DrawImage(src, 0, 0, w, h);
        BitmapData d = b32.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
        byte[] px = new byte[d.Stride * h]; Marshal.Copy(d.Scan0, px, 0, px.Length);
        int x0 = w, y0 = h, x1 = 0, y1 = 0;
        for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) {
            int i = y * d.Stride + x * 4;
            int bl = px[i], gr = px[i + 1], rd = px[i + 2];
            int m = Math.Max(rd, Math.Max(gr, bl));
            int a = m < 18 ? 0 : Math.Min(255, (m - 18) * 255 / 220);
            if (a == 0) { px[i] = px[i + 1] = px[i + 2] = px[i + 3] = 0; continue; }
            double k = 255.0 / Math.Max(m, 1);
            int r2 = Math.Min(255, (int)(rd * k)), g2 = Math.Min(255, (int)(gr * k)), b2 = Math.Min(255, (int)(bl * k));
            bool branco = Math.Abs(r2 - b2) < 40 && Math.Abs(g2 - b2) < 40;
            if (branco) { if (claro) { r2 = 17; g2 = 17; b2 = 20; } else { r2 = g2 = b2 = 255; } }
            px[i] = (byte)b2; px[i + 1] = (byte)g2; px[i + 2] = (byte)r2; px[i + 3] = (byte)a;
            if (a > 60) { if (x < x0) x0 = x; if (y < y0) y0 = y; if (x > x1) x1 = x; if (y > y1) y1 = y; }
        }
        Marshal.Copy(px, 0, d.Scan0, px.Length); b32.UnlockBits(d);
        caixa = Rectangle.FromLTRB(x0, y0, x1 + 1, y1 + 1);
        return b32;
    }
}
'@
}
function Salvar-Quadrado($bmp, $caixa, [int]$tam, [double]$margem, [string]$arq) {
    $lado = [Math]::Max($caixa.Width, $caixa.Height) * (1 + 2 * $margem)
    $cx = $caixa.X + $caixa.Width / 2; $cy = $caixa.Y + $caixa.Height / 2
    $o = New-Object Drawing.Bitmap $tam, $tam, ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [Drawing.Graphics]::FromImage($o); $g.InterpolationMode = 'HighQualityBicubic'; $g.PixelOffsetMode = 'HighQuality'; $g.SmoothingMode = 'AntiAlias'
    $g.DrawImage($bmp, (New-Object Drawing.RectangleF 0, 0, $tam, $tam), (New-Object Drawing.RectangleF ([float]($cx - $lado / 2)), ([float]($cy - $lado / 2)), ([float]$lado), ([float]$lado)), 'Pixel')
    $g.Dispose(); if ($arq) { $o.Save($arq, [Drawing.Imaging.ImageFormat]::Png) }; return $o
}
$orig = New-Object Drawing.Bitmap (Join-Path $Pasta 'logo\logo-original.png')
$cx = [Drawing.Rectangle]::Empty
$esc = [LogoUtil]::Recortar($orig, $false, [ref]$cx)
$cla = [LogoUtil]::Recortar($orig, $true, [ref]$cx)
[void](Salvar-Quadrado $esc $cx 512 0.04 (Join-Path $Pasta 'logo\logo-escuro.png'))
[void](Salvar-Quadrado $cla $cx 512 0.04 (Join-Path $Pasta 'logo\logo-claro.png'))

function Icone([int]$s) {
    $b = New-Object Drawing.Bitmap $s, $s, ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [Drawing.Graphics]::FromImage($b); $g.SmoothingMode = 'AntiAlias'; $g.InterpolationMode = 'HighQualityBicubic'; $g.PixelOffsetMode = 'HighQuality'
    $r = [Math]::Max(2, [int]($s * 0.225)); $gp = New-Object Drawing.Drawing2D.GraphicsPath
    $gp.AddArc(0, 0, 2 * $r, 2 * $r, 180, 90); $gp.AddArc($s - 2 * $r - 1, 0, 2 * $r, 2 * $r, 270, 90)
    $gp.AddArc($s - 2 * $r - 1, $s - 2 * $r - 1, 2 * $r, 2 * $r, 0, 90); $gp.AddArc(0, $s - 2 * $r - 1, 2 * $r, 2 * $r, 90, 90); $gp.CloseFigure()
    $br = New-Object Drawing.Drawing2D.LinearGradientBrush ((New-Object Drawing.Point 0, 0), (New-Object Drawing.Point 0, $s), ([Drawing.Color]::FromArgb(255, 22, 24, 32)), ([Drawing.Color]::FromArgb(255, 4, 4, 6)))
    $g.FillPath($br, $gp)
    $m = $(if ($s -le 24) { 0.0 } else { 0.10 })
    $l = Salvar-Quadrado $esc $cx $s $m $null
    $g.DrawImage($l, 0, 0, $s, $s); $l.Dispose(); $g.Dispose()
    return $b
}
$tams = 16, 20, 24, 32, 40, 48, 64, 96, 128, 256
$dados = @()
foreach ($s in $tams) {
    $b = Icone $s
    if ($s -eq 256) {
        $ms = New-Object IO.MemoryStream; $b.Save($ms, [Drawing.Imaging.ImageFormat]::Png); $dados += , $ms.ToArray()
        $b.Save((Join-Path $Pasta 'otimizador.png'), [Drawing.Imaging.ImageFormat]::Png)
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
$fs = [IO.File]::Create((Join-Path $Pasta 'otimizador.ico')); $w = New-Object IO.BinaryWriter $fs
$w.Write([uint16]0); $w.Write([uint16]1); $w.Write([uint16]$tams.Count)
$off = 6 + 16 * $tams.Count
for ($i = 0; $i -lt $tams.Count; $i++) {
    $s = $tams[$i]; $d = $dados[$i]
    $w.Write([byte]($s % 256)); $w.Write([byte]($s % 256)); $w.Write([byte]0); $w.Write([byte]0)
    $w.Write([uint16]1); $w.Write([uint16]32); $w.Write([uint32]$d.Length); $w.Write([uint32]$off); $off += $d.Length
}
foreach ($d in $dados) { $w.Write($d) }
$w.Close(); $orig.Dispose()
'ok'
