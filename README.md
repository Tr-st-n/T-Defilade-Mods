# T Defilade Mods

Mods for [Defilade](https://store.steampowered.com/app/5246700/) on Windows, with a small launcher to switch them on and off.
An early test version, and an unofficial fan project: not made, endorsed or supported by RBGames.

![The launcher](docs/launcher.png)

| Mod | What it does | Who needs it |
|---|---|---|
| **4v4 to 6v6** | Up to six players a side in Skirmish RTS and Frontlines lobbies, and clearer team colours. Bots can fill the seats. | Everyone in a lobby of 4v4 or more |
| **Cages & APS** | Buy tanks and IFVs with a drone cage, an active protection system, or both, in Skirmish RTS and Frontlines. | Everyone in the lobby, whatever its size |
| **Even Ground** | Weapons work the same in Skirmish and Frontlines, and tanks and IFVs outrange rifles. | Everyone in the lobby, whatever its size |
| **Better Anti-Air** | Anti-air that can stop an air strike before the bombs drop. Works on top of Even Ground. | Everyone in the lobby, whatever its size |
| **Better Artillery** | Artillery and drones reach further. Works on top of Even Ground. | Everyone in the lobby, whatever its size |

Works with Defilade **v0.1.277**.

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

### Even Ground, Better Anti-Air and Better Artillery

**Even Ground** gives Frontlines the fighting rules of Skirmish: the same ranges, damage and accuracy. In both modes, tanks and
IFVs see further and hit soldiers from further away than rifles can answer. Prices, men, building
times, weather and how to win stay different. **Better Anti-Air** and **Better Artillery** change both modes and need Even
Ground: the launcher turns it on with them, and turns them off with it.

| Range | Skirmish without mods | Frontlines without mods | With all three, both modes |
|---|---|---|---|
| Tank gun, at vehicles | 264 m | 422 m | 264 m |
| Tank gun and IFV cannon, at soldiers | 115 m | 184 m | 184 m |
| How far tanks and IFVs see | 110 m | 177 m | 177 m |
| Bradley and BMP-3 missile | 194 m | 346 m | 194 m |
| Flakpanzer | 230 m | 230 m | 440 m |
| KUB | 260 m | 260 m | 440 m |
| Shoulder-fired, at jets / helicopters | 160 m | 160 m | 320 / 256 m |
| TOS | 188 m | 220 m | 250 m |
| Mortar | 250 m | 1.4 km | 290 m |
| Katyusha | 272 m | 16 km | 355 m |
| M119 | 520 m | 30 km | 810 m |
| Grad | 272 m | 20 km | 835 m |

Anti-air also locks on faster and hits more often, and the Flakpanzer can shoot down guided bombs. FPV drones fly for 144
seconds instead of 82, and the sniper team's scout drone stays up longer too. These three are new, so expect the balance to change.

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
| `packages/even_ground`, `packages/better_aa`, `packages/better_arty` | Even Ground and the two plugins that need it |
| `defilade-mod.ps1` | backs up, installs, repairs, removes |
| `launcher.ps1`, `update.ps1` | the launcher, and its updates |
| `tests/` | tests for the installer and the launcher; they use a made-up game folder |
| `dev/` | plugins that test the mods inside a copy of the real game, and [how to release](dev/RELEASING.md) |

## License

[MIT](LICENSE). Defilade itself belongs to RBGames.
