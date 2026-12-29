# Turns everything in "Priority pictures" and "Normal pictures" into website\1.jpg, 2.jpg... plus website\list.txt.
# The originals are never changed. Copies are shrunk and lose hidden photo details such as the location.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = Split-Path $PSScriptRoot; $site = "$root\website"; $new = "$root\website.new"
$room = 300; $size = 1024; $good = '.png', '.jpg', '.jpeg', '.bmp', '.gif'
function Find-Pictures($folder) {
    Get-ChildItem -LiteralPath "$root\$folder" -File | Where-Object { $_.Name -notin 'desktop.ini', 'Thumbs.db' } |
        Sort-Object { [regex]::Replace($_.Name, '\d+', { param($m) $m.Value.PadLeft(12, '0') }) }
}
$jpg = [Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object MimeType -eq 'image/jpeg'
$quality = New-Object Drawing.Imaging.EncoderParameters 1
$quality.Param[0] = New-Object Drawing.Imaging.EncoderParameter ([Drawing.Imaging.Encoder]::Quality), ([long]90)
if (Test-Path -LiteralPath $new) { Remove-Item -LiteralPath $new -Recurse -Force }
[void](New-Item -ItemType Directory $new)
$count = 0; $priority = 0; $skipped = @()
foreach ($folder in 'Priority pictures', 'Normal pictures') {
    foreach ($file in Find-Pictures $folder) {
        if ($count -ge $room) { $skipped += "$($file.Name)  (there is only room for $room)"; continue }
        if ($file.Extension -notin $good) { $skipped += "$($file.Name)  (please save it as PNG or JPG)"; continue }
        $photo = $null; $small = $null
        try {
            $photo = [Drawing.Image]::FromFile($file.FullName)
            if ($photo.PropertyIdList -contains 274) { # phone photos can be stored sideways
                switch ($photo.GetPropertyItem(274).Value[0]) { 3 { $photo.RotateFlip('Rotate180FlipNone') } 6 { $photo.RotateFlip('Rotate90FlipNone') } 8 { $photo.RotateFlip('Rotate270FlipNone') } }
            }
            $scale = [Math]::Min(1, $size / [Math]::Max($photo.Width, $photo.Height))
            $w = [Math]::Max(1, [int]($photo.Width * $scale)); $h = [Math]::Max(1, [int]($photo.Height * $scale))
            $small = New-Object Drawing.Bitmap $w, $h, ([Drawing.Imaging.PixelFormat]::Format24bppRgb)
            $g = [Drawing.Graphics]::FromImage($small)
            $g.Clear([Drawing.Color]::FromArgb(30, 28, 38)); $g.InterpolationMode = 'HighQualityBicubic'; $g.PixelOffsetMode = 'HighQuality'
            $g.DrawImage($photo, (New-Object Drawing.Rectangle 0, 0, $w, $h)); $g.Dispose()
            $small.Save("$new\$($count + 1).jpg", $jpg, $quality)
            $count++
        } catch { $skipped += "$($file.Name)  (this file could not be opened)" }
        finally { if ($small) { $small.Dispose() }; if ($photo) { $photo.Dispose() } }
    }
    if ($folder -like 'Priority*') { $priority = $count }
}
if ($count -eq 0) { Remove-Item -LiteralPath $new -Recurse -Force; Write-Host 'No pictures found, so nothing was changed.'; exit 1 }
[IO.File]::WriteAllText("$new\list.txt", "priority=$priority`ntotal=$count`n")
# The credits page (ekdar.github.io/website/credits) lives in there too and has to stay
if (Test-Path -LiteralPath "$site\credits") { Copy-Item -LiteralPath "$site\credits" -Destination "$new\credits" -Recurse }
if (Test-Path -LiteralPath $site) { Remove-Item -LiteralPath $site -Recurse -Force }
Rename-Item -LiteralPath $new 'website'
Write-Host "Ready: $priority priority and $($count - $priority) normal pictures."
if ($skipped) { Write-Host "`nLeft out:"; $skipped | ForEach-Object { Write-Host "  $_" } }
Write-Host "`nNow open GitHub Desktop, press 'Commit to main' and then 'Push origin'."
