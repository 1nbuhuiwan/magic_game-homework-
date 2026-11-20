param(
    [Parameter(Mandatory=$true)][string]$Dir,
    [Parameter(Mandatory=$true)][string]$Prefix,
    [Parameter(Mandatory=$true)][string]$Out,
    [int]$Scale = 12
)

Add-Type -AssemblyName System.Drawing

$files = Get-ChildItem (Join-Path $Dir "$Prefix`_*.png") | Sort-Object Name
$n = $files.Count
$first = [System.Drawing.Bitmap]::FromFile($files[0].FullName)
$base = $first.Width
$first.Dispose()
$cell = $base * $Scale
$strip = New-Object System.Drawing.Bitmap ($cell * $n), $cell

$g = [System.Drawing.Graphics]::FromImage($strip)
$g.Clear([System.Drawing.Color]::FromArgb(255, 60, 60, 70))
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half

for ($i = 0; $i -lt $n; $i++) {
    $bmp = [System.Drawing.Bitmap]::FromFile($files[$i].FullName)
    $g.DrawImage($bmp, ($i * $cell), 0, $cell, $cell)
    $bmp.Dispose()
}
$g.Dispose()
$strip.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$strip.Dispose()
Write-Output "OK -> $Out  $($cell * $n)x$cell  frames=$n"
