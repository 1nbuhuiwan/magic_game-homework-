param(
    [Parameter(Mandatory=$true)][string]$Dir,
    [int]$Target = 64
)

Add-Type -AssemblyName System.Drawing

$files = Get-ChildItem (Join-Path $Dir "*.png") | Where-Object { $_.Name -notlike "_*" } | Sort-Object Name
if ($files.Count -eq 0) { Write-Output "no frames"; exit }

$fail = 0
foreach ($f in $files) {
    $bmp = [System.Drawing.Bitmap]::FromFile($f.FullName)
    $issues = @()

    if ($bmp.Width -ne $Target -or $bmp.Height -ne $Target) {
        $issues += "size $($bmp.Width)x$($bmp.Height)"
    }

    $colors = @{}
    $minX = 9999; $maxX = -1; $minY = 9999; $maxY = -1
    $semi = 0
    $rowSum = New-Object 'double[]' $bmp.Height
    $rowCnt = New-Object 'int[]' $bmp.Height
    for ($y = 0; $y -lt $bmp.Height; $y++) {
        for ($x = 0; $x -lt $bmp.Width; $x++) {
            $c = $bmp.GetPixel($x, $y)
            if ($c.A -eq 0) { continue }
            if ($c.A -lt 255) { $semi++ }
            $k = "{0:X2}{1:X2}{2:X2}" -f $c.R, $c.G, $c.B
            if ($colors.ContainsKey($k)) { $colors[$k]++ } else { $colors[$k] = 1 }
            if ($x -lt $minX) { $minX = $x }
            if ($x -gt $maxX) { $maxX = $x }
            if ($y -lt $minY) { $minY = $y }
            if ($y -gt $maxY) { $maxY = $y }
            $rowSum[$y] += $x
            $rowCnt[$y]++
        }
    }
    $bmp.Dispose()

    if ($colors.Count -gt 24) { $issues += "colors $($colors.Count)" }
    if ($semi -gt 0) { $issues += "semiAlpha $semi" }
    $wantBottom = $Target - 1
    if ($maxY -ne $wantBottom) { $issues += "bottom y=$maxY (want $wantBottom)" }
    # A standing figure is centred on its body axis, the horizontal centre of
    # the lower band of the silhouette (legs and hem), not the centre of the
    # bounding box: a frame with the book held out to one side has a lopsided
    # bounding box. A figure that lies down has no body axis in that sense, it
    # is centred on the centre of its own silhouette instead.
    $bw = $maxX - $minX + 1
    $bh = $maxY - $minY + 1
    if ($bw -gt $bh) {
        $axis = [math]::Floor(($minX + $maxX) / 2)
    } else {
        $bandH = [math]::Max(2, [math]::Floor($bh / 8))
        $sum = 0.0; $cnt = 0
        for ($y = $maxY - $bandH + 1; $y -le $maxY; $y++) {
            if ($y -lt 0) { continue }
            $sum += $rowSum[$y]; $cnt += $rowCnt[$y]
        }
        $axis = if ($cnt -gt 0) { [math]::Floor($sum / $cnt) } else { -1 }
    }
    $wantAxis = [math]::Floor($Target / 2)
    if ([math]::Abs($axis - $wantAxis) -gt 1) { $issues += "axis x=$axis (want $wantAxis)" }

    $tag = if ($issues.Count -eq 0) { "PASS" } else { $fail++; "FAIL" }
    Write-Output ("{0}  {1,-14} h={2,-3} colors={3,-3} bbox=({4},{5})-({6},{7}) {8}" -f $tag, $f.Name, ($maxY - $minY + 1), $colors.Count, $minX, $minY, $maxX, $maxY, ($issues -join "; "))
}
Write-Output ""
Write-Output "frames=$($files.Count)  failing=$fail"
