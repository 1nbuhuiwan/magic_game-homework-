param(
    [Parameter(Mandatory=$true)][string]$Sheet,
    [Parameter(Mandatory=$true)][string]$OutDir,
    [int]$Rows = 3,
    [int]$Cols = 7,
    [int]$Target = 128,
    [int]$MaxColors = 24,
    [double]$MinAreaRatio = 0.02,
    [int]$Outline = 2
)

$cs = Join-Path $PSScriptRoot "SheetSlicer.cs"
if (-not ("SheetSlicer" -as [type])) {
    Add-Type -TypeDefinition (Get-Content $cs -Raw) -ReferencedAssemblies System.Drawing, System.Drawing.Primitives
}

# One sheet, one character, one pipeline: every frame of every action is cut
# out of the SAME image, so the face, the crown and the costume are identical
# in all 21 frames by construction.
#
# The cell order is row major and follows the order the poses were asked for:
#   idle 0-3 | walk 0-5 | attack 0-4 | death 0-5
$names = @(
    "idle_00", "idle_01", "idle_02", "idle_03", "walk_00", "walk_01", "walk_02",
    "walk_03", "walk_04", "walk_05", "attack_00", "attack_01", "attack_02", "attack_03",
    "attack_04", "death_00", "death_01", "death_02", "death_03", "death_04", "death_05"
)

# The standing frames set the scale of the whole set; the frames that show the
# character falling down keep that scale, so she shrinks only because she falls.
$standing = @(0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14)

[string[]]$nameList = $names
[int[]]$standingList = $standing

Write-Output ([SheetSlicer]::SliceGrid($Sheet, $nameList, $Rows, $Cols, $standingList,
    $OutDir, $Target, 2, $MaxColors, $MinAreaRatio, $true, $Outline))
