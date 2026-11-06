$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$projectRoot = Split-Path $PSScriptRoot -Parent
$sourceIcon = [System.Drawing.Image]::FromFile((Join-Path $projectRoot 'assets/branding/app-icon.png'))
try {
    $iconSizes = @{mdpi=48; hdpi=72; xhdpi=96; xxhdpi=144; xxxhdpi=192}
    foreach ($density in $iconSizes.Keys) {
        foreach ($variant in @('ic_launcher', 'ic_launcher_foreground')) {
            $size = if ($variant -eq 'ic_launcher') { $iconSizes[$density] } else { [int]($iconSizes[$density] * 2.25) }
            $bitmap = New-Object System.Drawing.Bitmap($size,$size)
            $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
            try {
                $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
                $graphics.DrawImage($sourceIcon,0,0,$size,$size)
                $bitmap.Save((Join-Path $projectRoot "android/app/src/main/res/mipmap-$density/$variant.png"),[System.Drawing.Imaging.ImageFormat]::Png)
            } finally { $graphics.Dispose(); $bitmap.Dispose() }
        }
    }
} finally { $sourceIcon.Dispose() }
