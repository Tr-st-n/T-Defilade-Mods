# T Defilade Mods

Mods for [Defilade](https://store.steampowered.com/app/5246700/) on Windows, with a small launcher to switch them on and off.
An early test version, and an unofficial fan project: not made, endorsed or supported by RBGames.

![The launcher](docs/launcher.png)

| Mod | What it does | Who needs it |
|---|---|---|
| **4v4 to 6v6** | Up to six players a side in Skirmish RTS and Frontlines lobbies, and clearer team colours. Bots can fill the seats. | Everyone in a lobby of 4v4 or more |
| **Cages & APS** | Buy tanks and IFVs with a drone cage, an active protection system, or both, in Skirmish RTS and Frontlines. | Everyone in the lobby, whatever its size |

Works with Defilade **v0.1.275** and **v0.1.277**.

## Install

1. Close Defilade.
2. Download `T-Defilade-Mods-<version>.zip` from [Releases](../../releases/latest) and unzip it somewhere you will keep it.
3. Open `LAUNCHER.bat` and press **INSTALL**.

Windows may warn about a file from the internet, because it isn't signed: *More info > Run anyway*.

Then press **PLAY**, or start the game from Steam as always. The main menu says which mods are on.
For 4v4, 5v5 or 6v6, host a Skirmish RTS or Frontlines lobby and step the team size past 3v3. These lobbies are left out of
the public list, so invite friends through Steam. 6v6 has been tested with bots, not yet with twelve people.

West is always blue, green, cyan, navy, mint or teal, and East red, yellow, magenta, orange, pink or brown, in every match
while the mod is on. In 3v3 and smaller, players without the mod still see the game's own colours.

### Cages & APS

For the Leopard, T-90, Bradley and BMP-3. Set the CAGE and APS switches in the buy menu, then buy the vehicle as always. Its
price goes up by what you chose. Bots don't buy either.

| | Price | Works against | Lasts |
|---|---|---|---|
| **Cage** | +10% | Takes 80% off drone hits, 70% off RPGs and 15% off guided missiles. The vehicle is slightly slower. | 5 hits on each side |
| **APS** | +30% | Shoots down drones, RPGs and guided missiles, at least 5 seconds apart. | 4 shots, reloads at a base or an ammo truck |

Neither helps against shells and artillery. While this mod is on, a match you host can't start until everybody in the lobby
has it, so turn it off in the launcher to host players without it.

To remove everything, press **Uninstall** in the launcher.

## When the game updates

The mods turn themselves off on a version of the game they weren't tested on, and the main menu says so. The game works as
usual meanwhile. When a new version of the mods is out, the launcher offers it.

## What it does to your PC

- It replaces one game file, `libgodotsteam.windows.template_release.x86_64.dll`, with a small loader
  ([source](hook/hook.c)). The loader starts the game's own copy, kept beside it, and then the mods in the `dfl` folder.
  The original is backed up first and put back on uninstall.
- The game's program and data files are not changed, and none of the game's files are in this repository.
- The launcher asks GitHub for the newest version each time it opens. It sends nothing about you or your game, and
  downloads only when you press UPDATE.
- The loader and the mods make no internet connections of their own. In a lobby, players' games tell each other which mods
  they have, through Steam, so that a match can't start while somebody lacks a mod it needs.

## Something wrong?

If the game crashes while starting, the next start leaves the mods out once. When reporting a problem, say which versions
you have. The mods' logs, `dfl.log` and `dfl_battle.log`, are in `%APPDATA%\Godot\app_userdata\Defilade`.
Read them before posting: they can contain your Windows user name in folder paths.

## For developers

| Path | |
|---|---|
| `hook/`, `build.ps1` | the loader DLL, and how to build it (Visual Studio C++ tools) |
| `packages/core` | the plugin loader; `core.gd` explains how a plugin is made |
| `packages/4v4` | the 4v4 to 6v6 plugin |
| `packages/gear` | the Cages & APS plugin |
| `defilade-mod.ps1` | backs up, installs, repairs, removes |
| `launcher.ps1`, `update.ps1` | the launcher, and its updates |
| `tests/` | tests for the installer and the launcher; they use a made-up game folder |
| `dev/` | plugins that test the mods inside a copy of the real game, and [how to release](dev/RELEASING.md) |

## License

[MIT](LICENSE). Defilade itself belongs to RBGames.
