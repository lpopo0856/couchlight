# SPDX-License-Identifier: GPL-3.0-or-later
# Regenerates assets\Couchlight.ico (flat TV face, 16-256 px, PNG-compressed entries).
# Usage: pwsh -NoProfile -File .\assets\make-icon.ps1
Add-Type -AssemblyName System.Drawing
$ErrorActionPreference = 'Stop'
$out = Join-Path $PSScriptRoot 'Couchlight.ico'

function RoundRect([float]$x, [float]$y, [float]$w, [float]$h, [float]$r) {
    $p = [Drawing.Drawing2D.GraphicsPath]::new(); $d = 2 * [Math]::Min($r, [Math]::Min($w, $h) / 2)
    $p.AddArc($x, $y, $d, $d, 180, 90); $p.AddArc($x + $w - $d, $y, $d, $d, 270, 90)
    $p.AddArc($x + $w - $d, $y + $h - $d, $d, $d, 0, 90); $p.AddArc($x, $y + $h - $d, $d, $d, 90, 90)
    $p.CloseFigure(); $p
}

function Render([int]$S) {
    $bmp = [Drawing.Bitmap]::new($S, $S, [Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [Drawing.Graphics]::FromImage($bmp); $g.SmoothingMode = 'AntiAlias'; $g.PixelOffsetMode = 'HighQuality'
    $u = $S / 256.0
    $mint = [Drawing.ColorTranslator]::FromHtml('#7CF0B8'); $ink = [Drawing.ColorTranslator]::FromHtml('#14141A')
    $g.FillPath([Drawing.SolidBrush]::new($mint), (RoundRect 0 0 (256*$u) (256*$u) (60*$u)))
    $pen = [Drawing.Pen]::new($ink, 16*$u); $pen.StartCap = 'Round'; $pen.EndCap = 'Round'
    $g.DrawLine($pen, 128*$u, 82*$u, 92*$u, 42*$u)
    $g.DrawLine($pen, 128*$u, 82*$u, 168*$u, 46*$u)
    $g.FillPath([Drawing.SolidBrush]::new($ink), (RoundRect (36*$u) (80*$u) (184*$u) (132*$u) (34*$u)))
    $g.FillPath([Drawing.SolidBrush]::new($mint), (RoundRect (58*$u) (102*$u) (140*$u) (88*$u) (20*$u)))
    $g.FillEllipse([Drawing.SolidBrush]::new($ink), 92*$u, 128*$u, 22*$u, 26*$u)
    $g.FillEllipse([Drawing.SolidBrush]::new($ink), 142*$u, 128*$u, 22*$u, 26*$u)
    $smile = [Drawing.Pen]::new($ink, 9*$u); $smile.StartCap = 'Round'; $smile.EndCap = 'Round'
    $g.DrawArc($smile, 114*$u, 150*$u, 28*$u, 18*$u, 20, 140)
    $g.Dispose(); $bmp
}

$sizes = 16, 20, 24, 32, 40, 48, 64, 96, 128, 256
$pngs = foreach ($s in $sizes) { $b = Render $s; $ms = [IO.MemoryStream]::new(); $b.Save($ms, [Drawing.Imaging.ImageFormat]::Png); $b.Dispose(); , $ms.ToArray() }
$w = [IO.BinaryWriter]::new([IO.File]::Create($out))
$w.Write([uint16]0); $w.Write([uint16]1); $w.Write([uint16]$sizes.Count); $off = 6 + 16 * $sizes.Count
for ($i = 0; $i -lt $sizes.Count; $i++) {
    $s = $sizes[$i] % 256
    $w.Write([byte]$s); $w.Write([byte]$s); $w.Write([byte]0); $w.Write([byte]0); $w.Write([uint16]1); $w.Write([uint16]32)
    $w.Write([uint32]$pngs[$i].Length); $w.Write([uint32]$off); $off += $pngs[$i].Length
}
foreach ($d in $pngs) { $w.Write($d) }
$w.Close()
"Wrote $out"
