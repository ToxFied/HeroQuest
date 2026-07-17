/*
 * HeroQuest - Programming II project
 *
 * Anestis Archontopoulos <anestos.archon@gmail.com>
 * Nikolas Potaris <realnickpot06@gmail.com>
 *
 * Student registration numbers were not present in the original repository
 * and should be added here before an academic submission.
 */

#include "heroquest.h"

#include <ctype.h>
#include <errno.h>
#include <limits.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#define INPUT_SIZE 512

static bool read_line(const char *prompt, char *buffer, size_t size) {
    if (prompt != NULL) {
        fputs(prompt, stdout);
        fflush(stdout);
    }
    if (fgets(buffer, (int)size, stdin) == NULL) {
        return false;
    }
    if (strchr(buffer, '\n') == NULL && !feof(stdin)) {
        int character;
        while ((character = getchar()) != '\n' && character != EOF) {
        }
        buffer[0] = '\0';
    }
    return true;
}

static const char *skip_spaces(const char *text) {
    while (*text != '\0' && isspace((unsigned char)*text)) {
        text++;
    }
    return text;
}

static bool parse_number(const char *text, long minimum, long maximum, long *value) {
    char *end = NULL;
    errno = 0;
    const char *start = skip_spaces(text);
    long parsed = strtol(start, &end, 10);
    if (start == end || errno == ERANGE || parsed < minimum || parsed > maximum) {
        return false;
    }
    end = (char *)skip_spaces(end);
    if (*end != '\0') {
        return false;
    }
    *value = parsed;
    return true;
}

static void print_spaces(unsigned count) {
    for (unsigned i = 0; i < count; i++) {
        putchar(' ');
    }
}

static void print_centered(const HqTerminal *terminal, const char *text) {
    hq_terminal_print_centered(stdout, terminal, text);
}

static bool read_centered_line(const HqTerminal *terminal, const char *prompt,
                               char *buffer, size_t size) {
    unsigned width = strlen(prompt) > UINT_MAX ? UINT_MAX : (unsigned)strlen(prompt);
    print_spaces(hq_terminal_center_padding(terminal, width));
    return read_line(prompt, buffer, size);
}

static void print_logo_border(const HqTerminal *terminal, unsigned inner_width,
                              unsigned marker, bool reverse) {
    unsigned padding = hq_terminal_center_padding(terminal, inner_width + 2U);
    const char *accent = terminal->color ? "\033[1;35m" : "";
    const char *reset = terminal->color ? "\033[0m" : "";
    print_spaces(padding);
    putchar('+');
    unsigned active = reverse ? inner_width - marker - 1U : marker;
    for (unsigned i = 0; i < inner_width; i++) {
        if (i == active) {
            printf("%s*%s", accent, reset);
        } else {
            putchar('-');
        }
    }
    puts("+");
}

static void print_logo_line(const HqTerminal *terminal, unsigned inner_width,
                            const char *text, const char *color) {
    size_t length = strlen(text);
    unsigned visible = length < inner_width ? (unsigned)length : inner_width;
    unsigned left = (inner_width - visible) / 2U;
    unsigned right = inner_width - visible - left;
    print_spaces(hq_terminal_center_padding(terminal, inner_width + 2U));
    putchar('|');
    print_spaces(left);
    if (*color != '\0') {
        fputs(color, stdout);
    }
    printf("%.*s", (int)visible, text);
    if (*color != '\0') {
        fputs("\033[0m", stdout);
    }
    print_spaces(right);
    puts("|");
}

static void print_logo(const HqTerminal *terminal, unsigned phase) {
    static const char *art[] = {
        "  _   _                 ___                 _   ",
        " | | | | ___ _ __ ___  / _ \\ _   _  ___  ___| |_ ",
        " | |_| |/ _ \\ '__/ _ \\| | | | | | |/ _ \\/ __| __|",
        " |  _  |  __/ | | (_) | |_| | |_| |  __/\\__ \\ |_ ",
        " |_| |_|\\___|_|  \\___/ \\__\\_\\__,_|\\___||___/\\__|"
    };
    unsigned available = terminal->columns > 2U ? terminal->columns - 2U : 0U;
    unsigned inner_width = available >= 60U ? 60U : available;
    if (inner_width < 20U) {
        print_centered(terminal, "[ HEROQUEST ]");
        return;
    }
    unsigned marker = phase % inner_width;
    const char *green = terminal->color ? "\033[1;32m" : "";
    const char *purple = terminal->color ? "\033[1;35m" : "";
    print_logo_border(terminal, inner_width, marker, false);
    if (inner_width >= 58U) {
        for (size_t i = 0; i < sizeof(art) / sizeof(art[0]); i++) {
            print_logo_line(terminal, inner_width, art[i], green);
        }
    } else {
        print_logo_line(terminal, inner_width, "H E R O Q U E S T", green);
    }
    print_logo_line(terminal, inner_width, "A terminal dungeon adventure", purple);
    print_logo_border(terminal, inner_width, marker, true);
    putchar('\n');
}

static void animate_logo(HqTerminal *terminal) {
    if (!terminal->animations) {
        return;
    }
    for (unsigned frame = 0; frame < 5U; frame++) {
        hq_terminal_clear(terminal);
        print_logo(terminal, frame * 7U);
        fflush(stdout);
        hq_terminal_sleep(terminal->animation_delay_ms);
    }
}

static void print_main_menu(const HqTerminal *terminal, unsigned phase) {
    print_logo(terminal, phase);
    print_centered(terminal, "[1] New game");
    print_centered(terminal, "[2] How to play");
    print_centered(terminal, "[3] Quit");
    putchar('\n');
}

static bool choose_difficulty(HqDifficulty *difficulty,
                              const HqTerminal *terminal) {
    char line[INPUT_SIZE];
    putchar('\n');
    print_centered(terminal, "Choose difficulty:");
    print_centered(terminal, "[1] Easy       - up to 2 monsters per room, 1-3 health");
    print_centered(terminal, "[2] Medium     - up to 4 monsters per room, 4-6 health");
    print_centered(terminal, "[3] Impossible - up to 6 monsters per room, 7-9 health");
    putchar('\n');
    while (read_centered_line(terminal, "Difficulty [1-3]: ",
                              line, sizeof(line))) {
        long choice;
        if (parse_number(line, 1, 3, &choice)) {
            *difficulty = (HqDifficulty)choice;
            return true;
        }
        puts("Please enter 1, 2, or 3.");
    }
    return false;
}

static bool choose_heroes(HqHeroClass *heroes, size_t *hero_count,
                          const HqTerminal *terminal) {
    char line[INPUT_SIZE];
    putchar('\n');
    print_centered(terminal, "Choose one or more unique heroes:");
    print_centered(terminal, "B - Barbarian (8 health, 8 movement)");
    print_centered(terminal, "D - Dwarf     (7 health, 6 movement)");
    print_centered(terminal, "E - Elf       (6 health, 12 movement)");
    print_centered(terminal, "W - Wizard    (4 health, 10 movement)");
    putchar('\n');

    while (read_centered_line(terminal, "Party (example: BD, or ALL): ",
                              line, sizeof(line))) {
        bool selected[HQ_HERO_CLASS_COUNT] = {false};
        size_t count = 0;
        const char *cursor = skip_spaces(line);
        if ((toupper((unsigned char)cursor[0]) == 'A') &&
            (toupper((unsigned char)cursor[1]) == 'L') &&
            (toupper((unsigned char)cursor[2]) == 'L')) {
            const char *end = skip_spaces(cursor + 3);
            if (*end == '\0') {
                heroes[0] = HQ_BARBARIAN;
                heroes[1] = HQ_DWARF;
                heroes[2] = HQ_ELF;
                heroes[3] = HQ_WIZARD;
                *hero_count = HQ_HERO_CLASS_COUNT;
                return true;
            }
        }

        bool valid = true;
        for (; *cursor != '\0'; cursor++) {
            if (isspace((unsigned char)*cursor) || *cursor == ',' || *cursor == '/') {
                continue;
            }
            HqHeroClass kind;
            if (!hq_hero_from_symbol(*cursor, &kind) || selected[kind]) {
                valid = false;
                break;
            }
            selected[kind] = true;
            heroes[count++] = kind;
        }
        if (valid && count > 0) {
            *hero_count = count;
            return true;
        }
        puts("Use B, D, E, and W without duplicates, or enter ALL.");
    }
    return false;
}

static bool confirm_quit(const HqTerminal *terminal) {
    char line[INPUT_SIZE];
    if (!read_centered_line(terminal,
                            "Are you sure you want to abandon the quest? [y/N]: ",
                            line, sizeof(line))) {
        return true;
    }
    const char *answer = skip_spaces(line);
    return toupper((unsigned char)*answer) == 'Y';
}

static bool advance_level(HqGame *game) {
    if (game->level == UINT_MAX) {
        fputs("The dungeon cannot grow any further.\n", stderr);
        return false;
    }
    game->level++;
    if (!hq_generate_level(game)) {
        fputs("Zargon's dungeon collapsed while creating the next level.\n", stderr);
        return false;
    }
    return true;
}

static void animate_level_transition(HqGame *game, unsigned cleared_level) {
    if (!game->terminal.animations) {
        return;
    }
    static const char *frames[] = {
        "The final monster falls.",
        "The dungeon trembles around the surviving heroes...",
        "Zargon reshapes the passages ahead."
    };
    for (size_t i = 0; i < sizeof(frames) / sizeof(frames[0]); i++) {
        hq_terminal_clear(&game->terminal);
        print_logo(&game->terminal, (unsigned)i * 11U);
        char level_message[80];
        snprintf(level_message, sizeof(level_message),
                 "Level %u cleared!", cleared_level);
        print_centered(&game->terminal, level_message);
        putchar('\n');
        print_centered(&game->terminal, frames[i]);
        fflush(stdout);
        hq_terminal_sleep(game->terminal.animation_delay_ms * 2U);
    }
}

static void print_run_summary(const HqGame *game, bool survived) {
    char line[128];
    putchar('\n');
    print_spaces(hq_terminal_center_padding(&game->terminal, 11U));
    printf("%sRUN SUMMARY%s\n",
           game->terminal.color ? "\033[1;35m" : "",
           game->terminal.color ? "\033[0m" : "");
    snprintf(line, sizeof(line), "Outcome: %s",
             survived ? "Quest ended by the party" : "Zargon was victorious");
    print_centered(&game->terminal, line);
    snprintf(line, sizeof(line), "Deepest level: %u", game->level);
    print_centered(&game->terminal, line);
    snprintf(line, sizeof(line), "Zargon turns: %u", game->turns_survived);
    print_centered(&game->terminal, line);
    snprintf(line, sizeof(line), "Monsters defeated: %u", game->monsters_defeated);
    print_centered(&game->terminal, line);
    snprintf(line, sizeof(line), "Damage dealt: %u", game->damage_dealt);
    print_centered(&game->terminal, line);
    snprintf(line, sizeof(line), "Damage taken: %u", game->damage_taken);
    print_centered(&game->terminal, line);
    snprintf(line, sizeof(line), "Dungeon seed: %u", game->seed);
    print_centered(&game->terminal, line);
}

static const char *level_flavor(unsigned level) {
    static const char *lines[] = {
        "Cold air spills through the newly opened passages.",
        "Somewhere beyond the walls, Zargon is already waiting.",
        "The torchlight bends as the dungeon grows around the party.",
        "Stone grinds against stone. Another impossible floor takes shape.",
        "The heroes hear claws scraping in the darkness ahead."
    };
    return lines[(level - 1U) % (sizeof(lines) / sizeof(lines[0]))];
}

static bool play_game(HqDifficulty difficulty, const HqHeroClass *heroes,
                      size_t hero_count, unsigned seed,
                      const HqTerminal *terminal) {
    HqGame game;
    if (!hq_game_init(&game, difficulty, heroes, hero_count, seed, terminal)) {
        fputs("Could not create the dungeon.\n", stderr);
        return false;
    }

    hq_terminal_clear(&game.terminal);
    print_logo(&game.terminal, 0U);
    char opening[128];
    snprintf(opening, sizeof(opening),
             "The dungeon stirs. Your seed is %u.", seed);
    print_centered(&game.terminal, opening);
    print_centered(&game.terminal, level_flavor(game.level));
    hq_print_board(&game, stdout);
    putchar('\n');
    print_centered(&game.terminal, "Enter H at any time to review the commands.");

    char line[INPUT_SIZE];
    bool playing = true;
    bool survived = true;
    while (playing) {
        bool end_turn = false;
        bool changed_level = false;

        while (!end_turn && playing) {
            putchar('\n');
            if (!read_centered_line(&game.terminal, "Make your move > ",
                                    line, sizeof(line))) {
                playing = false;
                break;
            }

            HqCommand command;
            if (!hq_parse_command(line, &command)) {
                printf("Invalid command: %s\n", command.error);
                continue;
            }

            if (command.type == HQ_COMMAND_HELP) {
                hq_terminal_clear(&game.terminal);
                hq_print_help(stdout, &game.terminal);
                if (!read_centered_line(&game.terminal,
                                        "Press Enter to return to the dungeon...",
                                        line, sizeof(line))) {
                    playing = false;
                    continue;
                }
                hq_terminal_clear(&game.terminal);
                hq_print_board(&game, stdout);
                continue;
            }
            if (command.type == HQ_COMMAND_QUIT) {
                if (confirm_quit(&game.terminal)) {
                    playing = false;
                }
                continue;
            }
            if (command.type == HQ_COMMAND_END_TURN) {
                break;
            }

            char message[HQ_MESSAGE_SIZE];
            HqCombatReport report;
            HqActionResult result = hq_apply_command(&game, &command,
                                                     message, sizeof(message),
                                                     &report);
            if (result == HQ_ACTION_INVALID) {
                putchar('\n');
                print_centered(&game.terminal, message);
                continue;
            }
            hq_terminal_clear(&game.terminal);
            putchar('\n');
            print_centered(&game.terminal, message);
            hq_print_board(&game, stdout);

            if (hq_living_monster_count(&game) == 0) {
                snprintf(opening, sizeof(opening),
                         "All enemies are gone. Level %u is clear!", game.level);
                putchar('\n');
                print_centered(&game.terminal, opening);
                unsigned cleared_level = game.level;
                animate_level_transition(&game, cleared_level);
                if (!advance_level(&game)) {
                    survived = false;
                    playing = false;
                    break;
                }
                changed_level = true;
                hq_terminal_clear(&game.terminal);
                snprintf(opening, sizeof(opening),
                         "Welcome to dungeon level %u. The heroes keep their health.",
                         game.level);
                putchar('\n');
                print_centered(&game.terminal, opening);
                print_centered(&game.terminal, level_flavor(game.level));
                hq_print_board(&game, stdout);
                break;
            }

            if (hq_all_hero_actions_complete(&game)) {
                putchar('\n');
                print_centered(&game.terminal,
                               "Every hero has moved and attacked; Zargon takes the turn.");
                end_turn = true;
            }
        }

        if (!playing || changed_level) {
            continue;
        }

        size_t capacity = game.monster_count;
        HqCombatReport *reports = capacity == 0
                                  ? NULL : calloc(capacity, sizeof(*reports));
        if (capacity > 0 && reports == NULL) {
            fputs("Could not resolve Zargon's turn: out of memory.\n", stderr);
            survived = false;
            break;
        }

        int monsters_moved = 0;
        size_t attacks = hq_zargon_turn(&game, reports, capacity, &monsters_moved);
        hq_terminal_clear(&game.terminal);
        snprintf(opening, sizeof(opening),
                 "Zargon played: %d monster(s) moved, %zu attack(s).",
                 monsters_moved, attacks);
        putchar('\n');
        print_centered(&game.terminal, opening);
        hq_print_board(&game, stdout);
        if (attacks == 0) {
            putchar('\n');
            print_centered(&game.terminal, "No attacks this round.");
        } else {
            size_t shown = attacks < capacity ? attacks : capacity;
            for (size_t i = 0; i < shown; i++) {
                char summary[HQ_MESSAGE_SIZE];
                hq_format_combat_report(&game, &reports[i],
                                        summary, sizeof(summary));
                char report_line[HQ_MESSAGE_SIZE + 3];
                snprintf(report_line, sizeof(report_line), "- %s", summary);
                print_centered(&game.terminal, report_line);
            }
        }
        free(reports);

        if (hq_all_heroes_dead(&game)) {
            survived = false;
            playing = false;
            putchar('\n');
            print_centered(&game.terminal,
                           "The last hero has fallen. Zargon rules the dungeon.");
        } else {
            hq_reset_hero_actions(&game);
        }
    }

    print_run_summary(&game, survived);
    putchar('\n');
    print_centered(&game.terminal,
                   survived ? "Until next time, heroes." :
                              "Gather a new party and challenge Zargon again.");
    hq_game_destroy(&game);
    return true;
}

static void print_usage(const char *program) {
    printf("Usage: %s [--seed NUMBER] [--no-color] [--no-animation] "
           "[--animation-delay MS]\n", program);
}

int main(int argc, char **argv) {
    unsigned seed = (unsigned)time(NULL);
    bool disable_color = false;
    bool disable_animations = false;
    unsigned animation_delay_ms = 90;

    for (int i = 1; i < argc; i++) {
        if (strcmp(argv[i], "--no-color") == 0) {
            disable_color = true;
        } else if (strcmp(argv[i], "--no-animation") == 0) {
            disable_animations = true;
        } else if (strcmp(argv[i], "--animation-delay") == 0 && i + 1 < argc) {
            char *end = NULL;
            errno = 0;
            unsigned long parsed = strtoul(argv[++i], &end, 10);
            if (errno == ERANGE || end == argv[i] || *end != '\0' || parsed > 2000UL) {
                fputs("Animation delay must be between 0 and 2000 milliseconds.\n",
                      stderr);
                return EXIT_FAILURE;
            }
            animation_delay_ms = (unsigned)parsed;
        } else if (strcmp(argv[i], "--seed") == 0 && i + 1 < argc) {
            char *end = NULL;
            errno = 0;
            unsigned long parsed = strtoul(argv[++i], &end, 10);
            if (errno == ERANGE || end == argv[i] || *end != '\0' || parsed > UINT_MAX) {
                fputs("Invalid seed.\n", stderr);
                return EXIT_FAILURE;
            }
            seed = (unsigned)parsed;
        } else if (strcmp(argv[i], "--help") == 0) {
            print_usage(argv[0]);
            return EXIT_SUCCESS;
        } else {
            print_usage(argv[0]);
            return EXIT_FAILURE;
        }
    }

    HqTerminal terminal;
    hq_terminal_init(&terminal, disable_color, disable_animations,
                     animation_delay_ms);

    char line[INPUT_SIZE];
    unsigned menu_phase = 0;
    while (true) {
        animate_logo(&terminal);
        hq_terminal_clear(&terminal);
        print_main_menu(&terminal, menu_phase);
        menu_phase += 9U;
        if (!read_centered_line(&terminal, "Choose [1-3]: ",
                                line, sizeof(line))) {
            break;
        }
        long choice;
        if (!parse_number(line, 1, 3, &choice)) {
            puts("Please enter 1, 2, or 3.");
            continue;
        }
        if (choice == 3) {
            break;
        }
        if (choice == 2) {
            hq_terminal_clear(&terminal);
            hq_print_help(stdout, &terminal);
            read_centered_line(&terminal, "Press Enter to return to the menu...",
                               line, sizeof(line));
            continue;
        }

        HqDifficulty difficulty;
        HqHeroClass heroes[HQ_HERO_CLASS_COUNT];
        size_t hero_count;
        if (!choose_difficulty(&difficulty, &terminal) ||
            !choose_heroes(heroes, &hero_count, &terminal)) {
            break;
        }
        play_game(difficulty, heroes, hero_count, seed, &terminal);
        seed++;
        putchar('\n');
        if (!read_centered_line(&terminal,
                                "Press Enter to return to the main menu...",
                                line, sizeof(line))) {
            break;
        }
    }

    putchar('\n');
    print_centered(&terminal, "Farewell, heroes.");
    return EXIT_SUCCESS;
}
