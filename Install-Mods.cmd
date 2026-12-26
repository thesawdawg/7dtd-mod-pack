@echo off
rem Double-click to install or update the 7 Days to Die mods. See README.md.
setlocal
set "MODPACK_SCRIPT=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$t=[IO.File]::ReadAllText($env:MODPACK_SCRIPT); & ([scriptblock]::Create($t.Substring($t.LastIndexOf('#:POWERSHELL'))))"
echo.
pause
exit /b
#:POWERSHELL
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$AppId = '251570'
# The MODPACK_* variables override what is detected; they exist for testing.
$Source = if ($env:MODPACK_URL) { $env:MODPACK_URL } else { 'https://github.com/@REPO@/releases/latest/download' }

function Get-SteamLibraries {
    # Every Steam library folder on this computer, from the registry and libraryfolders.vdf.
    $roots = @()
    foreach ($entry in @(@('HKCU:\Software\Valve\Steam', 'SteamPath'), @('HKLM:\SOFTWARE\WOW6432Node\Valve\Steam', 'InstallPath'))) {
        try { $roots += (Get-ItemProperty -Path $entry[0] -Name $entry[1]).($entry[1]) } catch { }
    }
    foreach ($root in $roots) {
        if (-not (Test-Path -LiteralPath $root)) { continue } # For example, an unplugged drive.
        $root
        $vdf = Join-Path $root 'steamapps/libraryfolders.vdf'
        if (Test-Path -LiteralPath $vdf) {
            foreach ($match in [regex]::Matches([IO.File]::ReadAllText($vdf), '"path"\s+"([^"]+)"')) { $match.Groups[1].Value.Replace('\\', '\') }
        }
    }
}

function Find-Game {
    if ($env:MODPACK_GAME) { return $env:MODPACK_GAME }
    foreach ($library in (Get-SteamLibraries | Select-Object -Unique | Where-Object { Test-Path -LiteralPath $_ })) {
        $manifest = Join-Path $library "steamapps/appmanifest_$AppId.acf"
        if ((Test-Path -LiteralPath $manifest) -and [IO.File]::ReadAllText($manifest) -match '"installdir"\s+"([^"]+)"') {
            $game = Join-Path $library ('steamapps/common/' + $Matches[1])
            if (Test-Path -LiteralPath (Join-Path $game '7DaysToDie.exe')) { return $game }
        }
    }
    Write-Host 'Steam did not list 7 Days to Die. In Steam: right-click the game > Manage > Browse local files.'
    $typed = (Read-Host 'Paste that folder path here').Trim().Trim('"')
    if (-not $typed -or -not (Test-Path -LiteralPath (Join-Path $typed '7DaysToDie.exe'))) { throw '7DaysToDie.exe is not in that folder.' }
    return $typed
}

function Get-TreeHash([string]$Folder) {
    # One line per file, so two folders match only if every file does.
    $root = (Get-Item -LiteralPath $Folder).FullName
    $lines = Get-ChildItem -LiteralPath $root -Recurse -File | ForEach-Object {
        $_.FullName.Substring($root.Length).Replace('\', '/').TrimStart('/') + '=' + (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash
    }
    return (@($lines) | Sort-Object) -join "`n"
}

function Get-ModName([string]$Folder) {
    $info = Join-Path $Folder 'ModInfo.xml'
    if (-not (Test-Path -LiteralPath $info)) { return $null }
    try { return ([xml][IO.File]::ReadAllText($info)).SelectSingleNode('//Name/@value').Value } catch { return $null }
}

function Backup-GameData([string]$Data) {
    # Runs once, before anything changes. A half-finished copy keeps the .partial name.
    if (-not (Test-Path -LiteralPath $Data)) { Write-Host 'No game data to back up.'; return }
    $parent = Split-Path $Data
    $existing = Get-ChildItem -LiteralPath $parent -Directory -Filter '7DaysToDie-backup-*' | Where-Object { $_.Name -notlike '*.partial' } | Select-Object -First 1
    if ($existing) { Write-Host "Game data was already backed up: $($existing.FullName)"; return }
    $size = (Get-ChildItem -LiteralPath $Data -Recurse -File -Force | Measure-Object Length -Sum).Sum
    if ((New-Object IO.DriveInfo ([IO.Path]::GetPathRoot($Data))).AvailableFreeSpace -lt $size + 1GB) { throw 'Not enough free disk space to back up your saves. Free some space and run this again.' }
    $target = Join-Path $parent "7DaysToDie-backup-$Stamp"
    Write-Host ('Backing up your saves and settings ({0:N1} GB). This can take a few minutes...' -f ($size / 1GB))
    Copy-Item -LiteralPath $Data -Destination "$target.partial" -Recurse -Force
    $copied = (Get-ChildItem -LiteralPath "$target.partial" -Recurse -File -Force | Measure-Object Length -Sum).Sum
    if ($copied -ne $size) { throw 'The backup is incomplete, so nothing was changed. Close other programs and run this again.' }
    Move-Item -LiteralPath "$target.partial" -Destination $target
    Write-Host "Backup saved: $target"
}

function Assert-GameVersion([string]$Game, $Pack) {
    $manifest = Join-Path (Split-Path (Split-Path $Game)) "appmanifest_$AppId.acf"
    if (-not (Test-Path -LiteralPath $manifest)) { Write-Host "Could not check the game version. It must be $($Pack.game)." -ForegroundColor Yellow; return }
    if ([IO.File]::ReadAllText($manifest) -notmatch '"buildid"\s+"(\d+)"' -or $Matches[1] -ne $Pack.buildId) {
        throw "The game is not on $($Pack.game). In Steam: right-click 7 Days to Die > Properties > Betas, choose $($Pack.branch), let it finish updating, then run this again."
    }
}

function Install-Pack([string]$Game, [string]$Data, [string]$New) {
    $packFolders = @(Get-ChildItem -LiteralPath $New -Directory)
    $packNames = @($packFolders | ForEach-Object { Get-ModName $_.FullName })
    if ($packFolders.Count -eq 0 -or $packNames -contains $null) { throw 'The download does not look like the mod pack.' }
    $mods = Join-Path $Game 'Mods'

    # Older copies are matched by the name inside ModInfo.xml, whatever their folder is called.
    $old = @(foreach ($place in @($mods, (Join-Path $Data 'Mods'))) {
        if (Test-Path -LiteralPath $place) {
            Get-ChildItem -LiteralPath $place -Directory | Where-Object {
                $packNames -contains (Get-ModName $_.FullName) -or ($place -eq $mods -and $packFolders.Name -contains $_.Name)
            }
        }
    })
    $current = @($packFolders | Where-Object {
        $installed = Join-Path $mods $_.Name
        (Test-Path -LiteralPath $installed) -and (Get-TreeHash $installed) -eq (Get-TreeHash $_.FullName)
    })
    if ($current.Count -eq $packFolders.Count -and $old.Count -eq $packFolders.Count) { Write-Host 'You already have this version. Nothing to change.' -ForegroundColor Green; return }

    $moved = @(); $added = @()
    try {
        foreach ($folder in $old) {
            # Kept beside its own Mods folder: the game does not load it from there.
            $keep = Join-Path (Split-Path (Split-Path $folder.FullName)) "Mods-backup/$Stamp"
            New-Item -ItemType Directory -Path $keep -Force | Out-Null
            $destination = Join-Path $keep $folder.Name
            Move-Item -LiteralPath $folder.FullName -Destination $destination
            $moved += , @($folder.FullName, $destination)
            Write-Host "Moved old version: $($folder.Name) -> $destination"
        }
        foreach ($folder in $packFolders) {
            $target = Join-Path $mods $folder.Name
            $added += $target
            Copy-Item -LiteralPath $folder.FullName -Destination $target -Recurse
            if ((Get-TreeHash $target) -ne (Get-TreeHash $folder.FullName)) { throw "$($folder.Name) did not copy correctly." }
            Write-Host "Installed: $($folder.Name)"
        }
    }
    catch {
        foreach ($target in $added) { if (Test-Path -LiteralPath $target) { Remove-Item -LiteralPath $target -Recurse -Force } }
        foreach ($pair in $moved) { Move-Item -LiteralPath $pair[1] -Destination $pair[0] }
        throw "Installing failed, so your old mods were put back. $($_.Exception.Message)"
    }
}

$work = $null
try {
    $Stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    if (Get-Process -Name '7DaysToDie', '7DaysToDie_EAC' -ErrorAction SilentlyContinue) { throw 'Close 7 Days to Die first, then run this again.' }
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $game = Find-Game
    $data = if ($env:MODPACK_DATA) { $env:MODPACK_DATA } else { Join-Path $env:APPDATA '7DaysToDie' }
    Write-Host "Game folder: $game"
    Backup-GameData $data

    $work = Join-Path ([IO.Path]::GetTempPath()) "7dtd-mod-pack-$([Guid]::NewGuid().ToString('N'))"
    New-Item -ItemType Directory -Path $work | Out-Null
    $info = Join-Path $work 'pack.json'
    Invoke-WebRequest -UseBasicParsing -Uri "$Source/pack.json" -OutFile $info
    $pack = [IO.File]::ReadAllText($info) | ConvertFrom-Json
    Write-Host "Mod pack $($pack.version) for 7 Days to Die $($pack.game)"
    Assert-GameVersion $game $pack
    if (-not (Test-Path -LiteralPath (Join-Path $game 'Mods/0_TFP_Harmony/0Harmony.dll'))) {
        throw 'The game is missing Mods\0_TFP_Harmony. In Steam: Properties > Installed Files > Verify integrity of game files, then run this again.'
    }

    $zip = Join-Path $work 'pack.zip'
    Invoke-WebRequest -UseBasicParsing -Uri "$Source/$($pack.zip)" -OutFile $zip
    if ((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ne $pack.sha256) { throw 'The download is damaged. Run this again.' }
    $new = Join-Path $work 'mods'
    Expand-Archive -LiteralPath $zip -DestinationPath $new
    Install-Pack $game $data $new
    Write-Host ''
    Write-Host 'Done. Start the game without EAC.' -ForegroundColor Green
}
catch { Write-Host ''; Write-Host "STOPPED: $($_.Exception.Message)" -ForegroundColor Red }
finally { if ($work -and (Test-Path -LiteralPath $work)) { Remove-Item -LiteralPath $work -Recurse -Force } }
