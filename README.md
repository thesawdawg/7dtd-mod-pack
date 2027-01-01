# 7 Days to Die mod pack

Installs or updates two mods for joining our game: Refined Storage Control and Project Coruscant.
Windows, 7 Days to Die 3.5.0 (b16), EAC off.

## Install or update

1. Close the game. In Steam, open 7 Days to Die > Properties > Betas and choose `v3.5.0`.
2. Download `Install-Mods.cmd` from the [latest release](../../releases/latest) and double-click it.
   Windows may warn about an unknown file: choose **More info > Run anyway**.
3. In the window that opens, press Enter to install.
4. Start the game without EAC.

Run the same file again whenever there is an update.

## Something went wrong? Send your logs

1. Leave the game, then double-click `Install-Mods.cmd`, type `2` and press Enter.
2. Send the file `7dtd-logs-<date>.zip` from your desktop to the person who hosts the game.

Do this soon after the problem: the game keeps only its newest logs. The zip holds the five newest ones and a list of
your Windows version, processor, memory, graphics card, network type and mods. Account IDs, IP addresses, email addresses
and your Windows user name are taken out. Player names stay in. Nothing is sent by itself, and your own logs are not changed.

## What it changes

- First run only: copies `%APPDATA%\7DaysToDie` (saves and settings) to `7DaysToDie-backup-<date>` beside it.
- Moves older copies of these two mods to `Mods-backup` in the game folder, then installs the new ones.
  Other mods and saves are not touched, and nothing is deleted.
- If anything fails, the old mods are put back.

To undo, delete the two mod folders from `Mods` and move the old ones back from `Mods-backup`.

## Publishing an update (maintainer)

The test kit's `release.py` does all of this, in a private repository: it packs the build that passed every test, makes a backup, installs
it, publishes the release and checks the download. It uses `Build-Pack.ps1` from here.

By hand: install and test the new builds in the local game, run
`pwsh ./Build-Pack.ps1 -GameRoot <game folder> -Repository <owner/name>` and attach the three files in `dist/` to a new release.
`-Mods <folder>` packs builds from another folder, and `-Output <folder>` puts the files somewhere else.

`Install-Mods.cmd` runs on other players' computers. It must touch only the mods of this pack, delete nothing and put the old version back if
something fails. Players keep their copy, so a change to it reaches them only when they download it again. This repository is public: no names
of players or worlds, addresses or logs.
