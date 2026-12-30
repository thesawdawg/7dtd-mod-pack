# Builds the release files from built mods, by default the ones installed in the local game,
# so what is shared is exactly what was tested.
param(
    [Parameter(Mandatory)][string]$GameRoot,
    [Parameter(Mandatory)][string]$Repository, # owner/name that hosts the releases
    [string]$Version = (Get-Date -Format 'yyyy.MM.dd'),
    [string]$Game = '3.5.0 (b16)',
    [string]$Branch = 'v3.5.0',
    [string]$Mods = (Join-Path $GameRoot 'Mods'), # folder that holds the mods to pack
    [string]$Output = (Join-Path $PSScriptRoot 'dist') # only the default is replaced if it exists
)
$ErrorActionPreference = 'Stop'
$folders = 'RefinedStorageControl_Dev', 'ProjectCoruscantXML'
$dist = $Output
if ($PSBoundParameters.ContainsKey('Output') -and (Test-Path -LiteralPath $dist)) { throw "$dist already exists." }
if (Test-Path -LiteralPath $dist) { Remove-Item -LiteralPath $dist -Recurse }
New-Item -ItemType Directory -Path $dist | Out-Null

$paths = $folders | ForEach-Object { Join-Path $Mods $_ }
foreach ($file in Get-ChildItem -LiteralPath $paths -Recurse -File) {
    if ($file.Name -eq '0Harmony.dll' -or $file.Extension -eq '.pdb') { throw "Do not ship $($file.Name)." }
    $text = [Text.Encoding]::Latin1.GetString([IO.File]::ReadAllBytes($file.FullName)).Replace("`0", '')
    if ($text -match '/home/|:\\Users\\|EOS_000') { throw "Personal data in $($file.FullName)" }
}
$zip = Join-Path $dist '7dtd-mods.zip'
Compress-Archive -LiteralPath $paths -DestinationPath $zip

$manifest = Get-Content -Raw -LiteralPath (Join-Path $GameRoot '../../appmanifest_251570.acf')
if ($manifest -notmatch '"buildid"\s+"(\d+)"') { throw 'Game build ID not found.' }
[ordered]@{
    version = $Version; game = $Game; branch = $Branch; buildId = $Matches[1]
    zip = '7dtd-mods.zip'; sha256 = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash
} | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $dist 'pack.json')

$script = (Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot 'Install-Mods.cmd')).Replace('@REPO@', $Repository)
[IO.File]::WriteAllText((Join-Path $dist 'Install-Mods.cmd'), ($script -replace "`r?`n", "`r`n"))
Get-ChildItem -LiteralPath $dist | Select-Object Name, Length
