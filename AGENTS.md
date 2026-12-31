# HeroQuest

The Godot remake is in `godot/`. The C files at the root are the 2025 original and stay as they are.

## Check

`make test && godot/tests/run.sh`. Read the exit code: one failed bot game fails the run. Every pull request runs it on GitHub's Linux machines (`.github/workflows/check.yml`), which are free because this repository is public. The workflow names the Godot version, so raise it there too.

## Ship

- Raise `config/version` in `godot/project.godot` with every change players get. The ship skill's version script doesn't know Godot, so edit it by hand. `scripts/release.sh` copies it into the export settings.
- After the merge, run `scripts/release.sh` on the Mac mini, never on GitHub or the MacBook Air. It builds `origin/main`, runs every check, tries the update on the finished Mac app, adds the Windows and Mac zips and the Android app to a GitHub release, and sends the update to installed copies. Nothing goes out if a step fails. `--dry-run` stops before sending.
- From another machine, use `delegate_task` with the mini's HeroQuest project and have it run the script.

## Updates

- Installed copies read `latest.json` from an unlisted Cloudflare address, set in `godot/src/updates.gd`. Never change that address: installed copies only know the old one.
- An update pack replaces every script and asset, but not `project.godot`, Godot itself or `updates.gd`. When `project.godot` or Godot changes, the game downloads the whole app from the GitHub release instead, and the player installs it by hand. `main.gd` has the file names, so keep them the same as in `package.sh`. So keep `project.godot` changes rare.
- The Android app updates the same way. Its icon, permissions, `override.cfg` and everything else in `export_presets.cfg` only change when somebody installs a new APK.
- Cloudflare takes files up to 25 MB. The pack is 14 MB.

## Android

- `~/.config/heroquest` on the Mac mini has the signing key (`android.keystore`) and its password (`android.password`). Phones refuse a new APK signed with any other key, so never replace it. The backup of both belongs in 1Password, as "HeroQuest Android signing key" and "HeroQuest Android signing password".
- Everything for phones is behind `Touch.on`. Run `godot --path godot --resolution 1600x720 -- --touch` to see it on a computer. Clicks work as taps there, but dragging and pinching need a real screen or `ui_tests.gd`.
- Set Android options in code or in `override.cfg`, not in `project.godot`.
