# SPDX-License-Identifier: GPL-3.0-or-later
#requires -Version 7.4
# Installer artwork drawn from the Couchlight icon: the mint TV face (#7CF0B8 / #14141A) on its couch.
# Writes dialog.bmp (493x312), banner.bmp (493x58), info.ico and exclamation.ico (32 px) into -OutDir.
# Called by Build-Msi.ps1; run it alone with -Preview to get PNG copies for review.
param([Parameter(Mandatory)][string]$OutDir, [switch]$Preview)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
New-Item -ItemType Directory -Force $OutDir | Out-Null

$Mint  = [Drawing.ColorTranslator]::FromHtml('#7CF0B8')
$Ink   = [Drawing.ColorTranslator]::FromHtml('#14141A')
$Light = [Drawing.ColorTranslator]::FromHtml('#B4F8D6')   # paler mint for soft shapes
$Deep  = [Drawing.ColorTranslator]::FromHtml('#45D995')   # deeper mint for the couch and accents
$Sun   = [Drawing.ColorTranslator]::FromHtml('#FFD866')   # small warm sparkles

function RoundRect([float]$x, [float]$y, [float]$w, [float]$h, [float]$r) {
    $p = [Drawing.Drawing2D.GraphicsPath]::new(); $d = 2 * [Math]::Min($r, [Math]::Min($w, $h) / 2)
    $p.AddArc($x, $y, $d, $d, 180, 90); $p.AddArc($x + $w - $d, $y, $d, $d, 270, 90)
    $p.AddArc($x + $w - $d, $y + $h - $d, $d, $d, 0, 90); $p.AddArc($x, $y + $h - $d, $d, $d, 90, 90)
    $p.CloseFigure(); $p
}
function Brush($c) { [Drawing.SolidBrush]::new($c) }
function RoundPen($c, [float]$w) { $p = [Drawing.Pen]::new($c, $w); $p.StartCap = 'Round'; $p.EndCap = 'Round'; $p }

# The TV face from the icon, in a 256-unit box centred on (cx, cy), rotated by Angle degrees.
# Face: 'smile' (as in the icon), 'wow' (round mouth, for warnings).
function Draw-Tv($g, [float]$cx, [float]$cy, [float]$size, [float]$angle = 0, [string]$face = 'smile', $screen = $Mint) {
    $state = $g.Save()
    $g.TranslateTransform($cx, $cy); $g.RotateTransform($angle)
    $u = $size / 256.0; $g.TranslateTransform(-128 * $u, -128 * $u)
    $pen = RoundPen $Ink (16 * $u)
    $g.DrawLine($pen, 128*$u, 82*$u, 92*$u, 42*$u); $g.DrawLine($pen, 128*$u, 82*$u, 168*$u, 46*$u)
    $g.FillEllipse((Brush $Ink), 84*$u, 34*$u, 16*$u, 16*$u); $g.FillEllipse((Brush $Ink), 160*$u, 38*$u, 16*$u, 16*$u)
    $g.FillPath((Brush $Ink), (RoundRect (36*$u) (80*$u) (184*$u) (132*$u) (34*$u)))
    $g.FillPath((Brush $screen), (RoundRect (58*$u) (102*$u) (140*$u) (88*$u) (20*$u)))
    $g.FillEllipse((Brush $Ink), 92*$u, 128*$u, 22*$u, 26*$u); $g.FillEllipse((Brush $Ink), 142*$u, 128*$u, 22*$u, 26*$u)
    $g.FillEllipse((Brush ([Drawing.Color]::White)), 97*$u, 132*$u, 7*$u, 8*$u); $g.FillEllipse((Brush ([Drawing.Color]::White)), 147*$u, 132*$u, 7*$u, 8*$u)
    if ($face -eq 'wow') { $g.FillEllipse((Brush $Ink), 119*$u, 158*$u, 18*$u, 20*$u) }
    else { $g.DrawArc((RoundPen $Ink (9*$u)), 114*$u, 150*$u, 28*$u, 18*$u, 20, 140) }
    # cheeks
    $blush = [Drawing.Color]::FromArgb(110, 255, 140, 160)
    $g.FillEllipse((Brush $blush), 74*$u, 156*$u, 18*$u, 10*$u); $g.FillEllipse((Brush $blush), 164*$u, 156*$u, 18*$u, 10*$u)
    $g.Restore($state)
}

# Four-point sparkle.
function Draw-Sparkle($g, [float]$x, [float]$y, [float]$r, $color) {
    $p = [Drawing.Drawing2D.GraphicsPath]::new(); $k = $r * 0.28
    $p.AddPolygon([Drawing.PointF[]]@(
        [Drawing.PointF]::new($x, $y - $r), [Drawing.PointF]::new($x + $k, $y - $k), [Drawing.PointF]::new($x + $r, $y),
        [Drawing.PointF]::new($x + $k, $y + $k), [Drawing.PointF]::new($x, $y + $r), [Drawing.PointF]::new($x - $k, $y + $k),
        [Drawing.PointF]::new($x - $r, $y), [Drawing.PointF]::new($x - $k, $y - $k)))
    $g.FillPath((Brush $color), $p)
}

# The couch the TV sits on (Couchlight = couch + moonlight).
function Draw-Couch($g, [float]$cx, [float]$top, [float]$w) {
    $h = $w * 0.36; $x = $cx - $w / 2; $line = [Drawing.Pen]::new($Ink, 2.5); $line.LineJoin = 'Round'
    $parts = @(
        @($Deep,  (RoundRect ($x + $w*0.08) $top ($w*0.84) ($h*0.62) ($h*0.22))),              # back
        @($Light, (RoundRect ($x + $w*0.14) ($top + $h*0.40) ($w*0.72) ($h*0.40) ($h*0.14))),  # cushion
        @($Deep,  (RoundRect $x ($top + $h*0.30) ($w*0.18) ($h*0.66) ($h*0.16))),              # arms
        @($Deep,  (RoundRect ($x + $w*0.82) ($top + $h*0.30) ($w*0.18) ($h*0.66) ($h*0.16))))
    foreach ($p in $parts) { $g.FillPath((Brush $p[0]), $p[1]); $g.DrawPath($line, $p[1]) }
    $g.FillPath((Brush $Ink), (RoundRect ($x + $w*0.12) ($top + $h*0.94) ($w*0.06) ($h*0.16) 2))      # feet
    $g.FillPath((Brush $Ink), (RoundRect ($x + $w*0.82) ($top + $h*0.94) ($w*0.06) ($h*0.16) 2))
}

function New-Canvas([int]$w, [int]$h) {
    $bmp = [Drawing.Bitmap]::new($w, $h, [Drawing.Imaging.PixelFormat]::Format32bppArgb); $g = [Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = 'AntiAlias'; $g.PixelOffsetMode = 'HighQuality'; $g.InterpolationMode = 'HighQualityBicubic'; $g.TextRenderingHint = 'AntiAliasGridFit'
    $bmp, $g
}
function Save-Bmp($bmp, [string]$name) {
    # Windows Installer wants a plain 24-bit bitmap.
    $flat = $bmp.Clone([Drawing.Rectangle]::new(0, 0, $bmp.Width, $bmp.Height), [Drawing.Imaging.PixelFormat]::Format24bppRgb)
    $flat.Save((Join-Path $OutDir $name), [Drawing.Imaging.ImageFormat]::Bmp)
    if ($Preview) { $flat.Save((Join-Path $OutDir ($name -replace '\.bmp$', '.png')), [Drawing.Imaging.ImageFormat]::Png) }
    $flat.Dispose(); $bmp.Dispose()
}

# Welcome and finish pages: the picture fills the left 164 px; Windows Installer draws text on the white part.
$bmp, $g = New-Canvas 493 312
$g.Clear([Drawing.Color]::White)
$g.FillRectangle((Brush $Mint), 0, 0, 164, 312)
$g.SetClip([Drawing.Rectangle]::new(0, 0, 164, 312))
$g.FillEllipse((Brush $Light), -70, -60, 190, 190)
$g.FillEllipse((Brush $Deep), 96, 236, 130, 130)
$g.FillEllipse((Brush $Light), 118, 70, 30, 30)
$g.ResetClip()
foreach ($d in @(@(22, 214, 3), @(140, 40, 2.5), @(30, 30, 2), @(146, 196, 2))) { $g.FillEllipse((Brush $Ink), $d[0], $d[1], $d[2] * 2, $d[2] * 2) }
Draw-Sparkle $g 132 112 9 $Sun
Draw-Sparkle $g 28 120 6 ([Drawing.Color]::White)
Draw-Sparkle $g 120 26 5 ([Drawing.Color]::White)
Draw-Couch $g 82 146 136
Draw-Tv $g 82 126 112 -7
$sf = [Drawing.StringFormat]::new(); $sf.Alignment = 'Center'
$g.DrawString('Couchlight', [Drawing.Font]::new('Segoe UI Black', 15), (Brush $Ink), [Drawing.RectangleF]::new(0, 216, 164, 30), $sf)
$g.DrawString('Games on the couch', [Drawing.Font]::new('Segoe UI Semibold', 8.5), (Brush ([Drawing.Color]::FromArgb(190, $Ink))), [Drawing.RectangleF]::new(0, 246, 164, 20), $sf)
$g.Dispose(); Save-Bmp $bmp 'dialog.bmp'

# Banner of the other pages: Windows Installer writes the title on the left; the mascot peeks in on the right.
$bmp, $g = New-Canvas 493 58
$g.Clear([Drawing.Color]::White)
$g.FillPath((Brush $Mint), (RoundRect 392 -20 140 98 49))
$g.FillEllipse((Brush $Light), 470, -14, 40, 40)
Draw-Sparkle $g 380 16 6 $Sun
Draw-Sparkle $g 372 40 3.5 $Deep
Draw-Tv $g 438 32 56 8
$g.Dispose(); Save-Bmp $bmp 'banner.bmp'

# Dialog icons (information, warning) as the mascot.
function Save-Ico([string]$name, [string]$face, $screen) {
    $entries = foreach ($s in 32, 16) {
        $b, $g = New-Canvas $s $s
        Draw-Tv $g ($s / 2) ($s / 2 + $s * 0.04) ($s * 1.08) 0 $face $screen
        $g.Dispose(); $ms = [IO.MemoryStream]::new(); $b.Save($ms, [Drawing.Imaging.ImageFormat]::Png); $b.Dispose(); , @($s, $ms.ToArray())
    }
    $w = [IO.BinaryWriter]::new([IO.File]::Create((Join-Path $OutDir $name)))
    $w.Write([uint16]0); $w.Write([uint16]1); $w.Write([uint16]$entries.Count); $off = 6 + 16 * $entries.Count
    foreach ($e in $entries) { $w.Write([byte]$e[0]); $w.Write([byte]$e[0]); $w.Write([uint16]0); $w.Write([uint16]1); $w.Write([uint16]32); $w.Write([uint32]$e[1].Length); $w.Write([uint32]$off); $off += $e[1].Length }
    foreach ($e in $entries) { $w.Write($e[1]) }
    $w.Close()
}
Save-Ico 'info.ico' 'smile' $Mint
Save-Ico 'exclamation.ico' 'wow' $Sun
