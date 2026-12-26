T DEFILADE MODS (early test version)

Adds 4v4, 5v5 and 6v6 to Skirmish RTS and Frontlines lobbies, and clearer team colours. Made for Defilade v0.1.275 on Windows.
Everyone in a lobby of 4v4 or more needs this mod and the same version of the game. The match won't start while somebody lacks it.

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

GOOD TO KNOW
  The host's PC runs the whole battle, and big armies can slow it down. If that happens, set an army cap in the lobby.
  Tested with bots so far, not yet with eight people.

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
