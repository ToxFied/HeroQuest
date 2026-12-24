# HeroQuest

There is also a full remake in Godot with 3D dungeons, pixel art heroes and a Zargon who cheats. See [`godot/`](godot/README.md).

A complete terminal adaptation of the Programming II HeroQuest assignment. Choose a party, explore an increasingly large dungeon, fight monsters, and survive as many levels as possible while Zargon closes in.

The implementation follows the rules in [`project1.pdf`](project1.pdf): dynamically allocated boards, difficulty-based enemies, class-specific movement and attacks, combat dice, turn-based monster AI, monster creation/destruction, and unbounded level progression.

## Build and run

Requires a C17 compiler and `make`.

```sh
make
./heroquest
```

Useful options:

```sh
./heroquest --seed 42     # Reproduce a dungeon layout
./heroquest --no-color    # Disable ANSI colors
./heroquest --no-animation
./heroquest --animation-delay 40  # Faster animation, in milliseconds
./heroquest --help        # Show command-line options
```

The game works in any modern terminal and is particularly pleasant in Ghostty. Terminal capabilities and live window dimensions are detected automatically on POSIX and Windows. Menus, prompts, boards, help, and summaries center when space permits; narrow terminals get intentional centered word wrapping, tighter board cells, and a compact logo. Redirected output contains no clear-screen, centering, animation, or color sequences; ANSI terminals use portable control sequences, and Windows consoles have a native clear-screen fallback. Set `NO_COLOR=1` or `NO_ANIMATION=1` if preferred.

## Commands

Commands are case-insensitive.

| Command | Meaning |
| --- | --- |
| `B>L3U2` | Move the Barbarian three cells left and two up |
| `D>A*E2` | Attack the monster in cell E2 with the Dwarf |
| `M>E2` | Create a monster on an empty E2, or destroy the monster there |
| `X` | End the player's turn and let Zargon act |
| `Q` | Quit after confirmation |
| `H` | Display help |

Each living hero can move once and attack once per turn, in either order:

- Barbarian: 8 movement; attacks an orthogonally adjacent monster.
- Dwarf: 6 movement; attacks any adjacent monster, including diagonally.
- Elf: 12 movement; attacks a non-adjacent monster in the same row or column with clear line of sight.
- Wizard: 10 movement; attacks any monster in the same row or column, ignoring obstacles.

The status panel shows whether each hero's move and attack are ready or already used.

## Dungeon rules

- Level 1 starts with one room. Each cleared level increases both board dimensions and adds another room.
- Rooms are produced through randomized recursive partitioning, with preserved door connectivity.
- Every room contains at least one piece of furniture and between one and the difficulty's maximum number of monsters.
- Furniture placement is rejected if it would disconnect walkable dungeon space.
- Zargon uses breadth-first pathfinding. A monster either moves up to ten cells toward a hero or attacks an orthogonally adjacent hero.
- Hero movement, combat, monster pursuit, and level transitions animate in interactive terminals. Moving markers on ASCII-only borders make every frame visible without Unicode or terminal-specific graphics. Zargon's animation budget keeps large late-game turns brisk.
- Heroes retain their remaining health between levels. The game ends when all heroes die or the player quits.
- Column labels continue as `AA`, `AB`, and so on when the dungeon grows past `Z`.
- The HUD and final run summary track turns survived, monsters defeated, and damage dealt/taken.

## Verification

Run the automated checks with:

```sh
make test
make sanitize
```

The suite covers command parsing, coordinate conversion, all four attack styles, action limits, monster creation/destruction, monster AI, board invariants, enemy difficulty ranges, and connected generation across many levels.

The code is warning-clean under strict Clang/GCC-style flags and is organized as follows:

- `HeroQuest.c` — terminal interface, game loop, transitions, and run summary
- `engine.c` — board generation, actions, combat, AI, and rendering
- `parser.c` — safe command and coordinate parsing
- `terminal.c` — portable terminal detection, clearing, and timing
- `heroquest.h` — shared game model and public interfaces
- `tests.c` — automated verification, enabled with `-DHQ_TESTS`

## Authors

- Anestis Archontopoulos
- Nikolas Potaris

The original repository did not contain the authors' student registration numbers. Add them to the comment at the top of `HeroQuest.c` before an academic submission, as required by the assignment PDF.
