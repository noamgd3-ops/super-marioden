# Generates placeholder PNG store assets so MSIX builds don't fail.
# Replace these with real art before Store submission.
#
# Usage: pwsh msix/generate-placeholder-assets.ps1

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing

$assets = @{
    "StoreLogo.png"         = @(50,  50)
    "Square44x44Logo.png"   = @(44,  44)
    "Square150x150Logo.png" = @(150, 150)
    "Wide310x150Logo.png"   = @(310, 150)
    "Square310x310Logo.png" = @(310, 310)
    "SplashScreen.png"      = @(620, 300)
}

$outDir = "msix/Assets"
New-Item -ItemType Directory -Force -Path $outDir | Out-Null

foreach ($file in $assets.GetEnumerator()) {
    $w, $h = $file.Value
    $bmp = New-Object System.Drawing.Bitmap($w, $h)
    $g = [System.Drawing.Graphics]::FromImage($bmp)

    # Blue background
    $g.Clear([System.Drawing.Color]::FromArgb(37, 99, 235))

    # White "M" text centered
    $fontSize = [Math]::Min($w, $h) * 0.5
    $font = New-Object System.Drawing.Font("Arial", $fontSize, [System.Drawing.FontStyle]::Bold)
    $brush = [System.Drawing.Brushes]::White
    $sf = New-Object System.Drawing.StringFormat
    $sf.Alignment = [System.Drawing.StringAlignment]::Center
    $sf.LineAlignment = [System.Drawing.StringAlignment]::Center
    $rect = New-Object System.Drawing.RectangleF(0, 0, $w, $h)
    $g.DrawString("M", $font, $brush, $rect, $sf)

    $g.Dispose()
    $path = Join-Path $outDir $file.Key
    $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    Write-Host "  Created $path ($w x $h)"
}

Write-Host "Done — replace these with real art before publishing." -ForegroundColor Yellow
