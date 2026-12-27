T DEFILADE MODS (early test version)

Adds 4v4, 5v5 and 6v6 to Skirmish RTS and Frontlines lobbies with clearer team colours, and drone cages and APS for
tanks and IFVs, and stronger anti-air and artillery. Made for Defilade v0.1.277 on Windows.
Everyone in the lobby needs the same mods and the same version of the game. The match won't start while somebody lacks one.

INSTALL
  1. Close Defilade.
  2. Unzip this whole folder somewhere you will keep it.
  3. Double-click LAUNCHER.bat and press INSTALL. It finds the game through Steam and backs up the one file it replaces.
  Windows may warn about a file from the internet: More info > Run anyway.
  INSTALL.bat and UNINSTALL.bat do the same without the launcher.

PLAY
  Press PLAY in the launcher, or start the game from Steam as always. Both use the mods you left on.
  Host a lobby, choose SKIRMISH RTS or FRONTLINES, and step the team size past 3v3, up to 6v6.
  Lobbies of 4v4 or more are not in the public list. Invite friends through Steam.

CAGES & APS
  For the Leopard, T-90, Bradley and BMP-3, in Skirmish RTS and Frontlines. Set the CAGE and APS switches in the buy menu,
  then buy the vehicle as always. The price goes up by 10% for the cage and 30% for the APS.
  Cage: takes 80% off drone hits, 70% off RPGs and 15% off guided missiles. Each side lasts 5 hits.
  APS: shoots down 4 drones, RPGs or guided missiles, 5 seconds apart. Reloads at a base or an ammo truck.
  Neither helps against shells and artillery. Bots don't buy them.
  To host players who don't have this mod, turn it off in the launcher first.

EVEN GROUND, BETTER ANTI-AIR, BETTER ARTILLERY
  Even Ground: weapons in Frontlines get the ranges and damage they have in Skirmish, and tanks and IFVs outrange
  rifles in both. The other two need it.
  Better Anti-Air: Flakpanzer, KUB and shoulder-fired missiles reach further, lock faster and hit more often.
  Better Artillery: TOS, mortars, howitzers, Katyusha and Grad reach further than in Skirmish, and drones stay up longer.
  Everyone in the lobby needs the ones that are on.

GOOD TO KNOW
  The host's PC runs the whole battle, and big armies can slow it down. If that happens, set an army cap in the lobby.
  Tested with bots so far, not yet with a full lobby of people.

AFTER A GAME UPDATE
  The mods switch themselves off on a version of the game they weren't tested on, and the main menu says so. The game
  itself works as usual. When a new version of the mods is out, the launcher offers it.
  The main menu always says which mods are on. No line there means no mods.

TURN A MOD OFF
  Use its switch in the launcher while the game is closed. It counts from the next start of the game.

REMOVE
  Press Uninstall in the launcher. Steam's "Verify integrity of game files" also restores the game's own files.

SOMETHING WRONG?
  If the game crashes while starting, the next start leaves the mod out once.
  Logs: %APPDATA%\Godot\app_userdata\Defilade\dfl.log and dfl_battle.log

WHAT IT CHANGES
  It replaces libgodotsteam.windows.template_release.x86_64.dll with a small loader that starts the game's own copy
  (kept as libgodotsteam.beforedfl.dll) and then the plugins in the dfl folder. The loader's source is in hook\hook.c.

Unofficial fan mod. Not made, endorsed or supported by RBGames.
