# HeroQuest

The Godot remake is in `godot/`. The C files at the root are the 2025 original and stay as they are.

## Check

`make test && godot/tests/run.sh`. Read the exit code: one failed bot game fails the run.

## Ship

- Raise `config/version` in `godot/project.godot` with every change players get. The ship skill's version script doesn't know Godot, so edit it by hand. `scripts/release.sh` copies it into the export settings.
- After the merge, run `scripts/release.sh` on the Mac mini, never on GitHub or the MacBook Air. It builds `origin/main`, runs every check, tries the update on the finished Mac app, adds the Windows and Mac zips to a GitHub release, and sends the update to installed copies. Nothing goes out if a step fails. `--dry-run` stops before sending.
- From another machine, use `delegate_task` with the mini's HeroQuest project and have it run the script.

## Updates

- Installed copies read `latest.json` from an unlisted Cloudflare address, set in `godot/src/updates.gd`. Never change that address: installed copies only know the old one. Keep it out of public places.
- An update pack replaces every script and asset, but not `project.godot`, Godot itself or `updates.gd`. When `project.godot` or Godot changes, the game sends players to the GitHub release for a full download instead. So keep `project.godot` changes rare.
- Cloudflare takes files up to 25 MB. The pack is 14 MB.
