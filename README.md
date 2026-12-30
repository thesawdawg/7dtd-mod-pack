# 7 Days to Die mod pack

Installs or updates two mods for joining our game: Refined Storage Control and Project Coruscant.
Windows, 7 Days to Die 3.5.0 (b16), EAC off.

## Install or update

1. Close the game. In Steam, open 7 Days to Die > Properties > Betas and choose `v3.5.0`.
2. Download `Install-Mods.cmd` from the [latest release](../../releases/latest) and double-click it.
   Windows may warn about an unknown file: choose **More info > Run anyway**.
3. Start the game without EAC.

Run the same file again whenever there is an update.

## What it changes

- First run only: copies `%APPDATA%\7DaysToDie` (saves and settings) to `7DaysToDie-backup-<date>` beside it.
- Moves older copies of these two mods to `Mods-backup` in the game folder, then installs the new ones.
  Other mods and saves are not touched, and nothing is deleted.
- If anything fails, the old mods are put back.

To undo, delete the two mod folders from `Mods` and move the old ones back from `Mods-backup`.

## Publishing an update (maintainer)

Install and test the new builds in the local game, then run
`pwsh ./Build-Pack.ps1 -GameRoot <game folder> -Repository <owner/name>` and attach the three files in `dist/` to a new release.
`-Mods <folder>` packs builds from another folder, and `-Output <folder>` puts the files somewhere else.
