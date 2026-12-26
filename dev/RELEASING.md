# Releasing

1. New game version: run the checks in `dev/plugins` on a copy of it with `dev/sandbox.sh` and `ANY_VERSION=1`. If they pass,
   add its fingerprint (first lines of `dfl.log`) to `packages/core/files/dfl/games.json` and its Steam build to
   `supportedBuilds` in every `payload.json`, and raise the version of each package that changed.
2. Raise `release/VERSION`, write the same number in `packages/core/files/dfl/RELEASE` (the main menu shows it) and raise the
   version of `packages/core`, or launchers won't bring the new number along. And update the game versions in `README.md` and `release/README.txt`.
3. Run `tests/test-defilade-mod.ps1` and `tests/test-launcher.ps1` (the second with `powershell -STA`), then `pack.ps1`.
4. Make a GitHub release with the tag `v<VERSION>` and `release/T-Defilade-Mods-<VERSION>.zip` as its file. Don't rename
   the zip: launchers look for exactly that name. They offer it as soon as the release is the latest one.
