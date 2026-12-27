# HeroQuest, the Godot remake

A turn-based dungeon crawl based on the terminal game in this repo. Pixel art heroes walk through small 3D rooms on Zargon's table. Zargon runs the game, talks the whole time and cheats. You can object.

## Play

Needs [Godot 4.8](https://godotengine.org).

```sh
godot --path godot
```

The first launch imports the assets and takes a little longer. If it complains about missing resources, run `godot --headless --path godot --import` once.

A run is nine floors with a boss on every third: Gary, Brenda and then Zargon himself. After that you can keep going down for as long as you last. Between floors you pick upgrades, shop, and choose one of three doors, each with its own place, reward and catch.

There are seven heroes (three to unlock) with two kits each, six places, ten encounters, relics, ten extra rules, 66 achievements, dice to unlock and a daily dungeon that is the same for everybody. Winning raises the Grudge, which makes the next run harder. The game saves at the start of each floor and at each camp.

"Copy a challenge" on the end screen gives you a code. Paste it under "Seed or code" on another computer or phone and that player gets the same dungeon, party and rules, with your result to beat.

The laptop on the title screen runs the original 2025 terminal game.

## Give it to a friend

```sh
tools/package.sh
```

Makes `export/HeroQuest-Windows.zip` (47 MB), `export/HeroQuest-Mac.zip` (68 MB) and `export/HeroQuest-Android.apk` (39 MB) in under a minute. The zips have a short read me and the licences. Most of that is Godot itself; the game is 14 MB. It needs Godot's export templates (Editor, Manage Export Templates). The builds aren't signed with a paid certificate, so Windows and macOS warn the first time. The read me says what to click.

The Android app needs a 64-bit phone with Android 7 or later. Open the APK on the phone and allow your browser to install apps when it asks. Building it takes Java, the Android build tools and the signing key; `AGENTS.md` says where that is.

Installed copies update themselves. The game looks for a new version when it starts and every half hour, downloads it (14 MB) while you play, and starts it the next time you open the game. The title screen offers a restart when one is ready. `src/updates.gd` does the work, and `scripts/release.sh` sends the updates.

| Input | Does |
| --- | --- |
| Left click | Walk, attack, open, pick a hero |
| Q W E, R | Special moves, shove |
| F, I | Search the room, gear |
| Z | Take back a move |
| X (hold) | Show what monsters can reach |
| 1 to 4, Tab | Change hero |
| Space | End turn, or hurry animations |
| Right click, Esc | Cancel |
| Arrows, wheel, middle drag | Camera |
| G, H | Party follows on or off, help |
| / | Type the original commands: `B>L3U2`, `D>A*E2`, `M>E2`, `X`, `H`, `Q` |

Every key can be changed in the settings.

On a phone you tap instead of click. A tap that could cost you something, such as an attack, a step in a fight or a potion, only shows what would happen, and a second tap does it. Drag to look around, pinch to zoom, and rest a finger on a square to read about it. The back button is Esc.

## Code

- `src/sim` holds the rules and knows nothing about the screen. An action changes the state, then waits on `Presenter.play()` for the animation and `Presenter.ask()` for decisions. The base `Presenter` does nothing, so tests and the bot play whole runs instantly.
- `src/sim/generator.gd` lays out floors, `places.gd` has the places, twists and doors, and `events.gd` has the encounters.
- `src/view` builds the table, the 3D dungeon, figures and effects. `look.gd` has the light for each place.
- `src/ui/touch.gd` turns fingers into clicks, drags and pinches. `Touch.on` is what every screen asks to know it is on a phone.
- `src/ui` has the screens. `dungeon_screen.gd` turns clicks into actions and events into animation.
- `src/sim/defs.gd` has every stat, item and upgrade, and `relics.gd` the relics. `src/sim/lore.gd` has every joke and name, including the game title and Zargon.
- `src/sim/profile.gd` keeps unlocks, achievements and past runs. `src/settings.gd` keeps settings and keys.
- `src/sim/original.gd` is the terminal game from this repo, ported line for line. `src/ui/old_game.gd` is the screen it runs on.
- `tools` generates all art, music and most sounds from Python (numpy, scipy, pillow, ffmpeg). Run `tools/build_assets.sh` after changing it.
- `tools/elevenlabs.py` makes Zargon's voice and the more realistic effects with ElevenLabs. It costs credits, so `build_assets.sh` leaves it out. It only makes lines that have no recording yet. A line without one still plays, with Zargon mumbling.

## Tests

```sh
tests/run.sh
```

Runs the rules, the screens (headless, with real input events, once with fingers) and a few hundred bot games. Takes a minute or two and prints win rates per difficulty and party size.

`tests/updates.sh` plays out an update with two exported packs. The release script runs it on the finished Mac app.

Fonts are Jacquard, Jersey and VT323, under the OFL. The licences are next to them in `assets/fonts`.
