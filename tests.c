#include "heroquest.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifdef HQ_TESTS

static int failures = 0;
static int checks = 0;
static const HqTerminal test_terminal = {0};

static unsigned generation_test_limit(void) {
    const char *configured = getenv("HQ_TEST_MAX_LEVEL");
    if (configured == NULL || *configured == '\0') {
        return 20;
    }
    char *end = NULL;
    unsigned long parsed = strtoul(configured, &end, 10);
    if (end == configured || *end != '\0' || parsed < 2 || parsed > 100) {
        return 20;
    }
    return (unsigned)parsed;
}

#define CHECK(condition)                                                        \
    do {                                                                        \
        checks++;                                                               \
        if (!(condition)) {                                                     \
            fprintf(stderr, "FAIL %s:%d: %s\n", __FILE__, __LINE__, #condition); \
            failures++;                                                         \
        }                                                                       \
    } while (0)

static void test_parser(void) {
    HqCommand command;
    CHECK(hq_parse_command("B>L3U2\n", &command));
    CHECK(command.type == HQ_COMMAND_MOVE);
    CHECK(command.hero == HQ_BARBARIAN);
    CHECK(command.segment_count == 2);
    CHECK(command.segments[0].direction == 'L');
    CHECK(command.segments[0].distance == 3);
    CHECK(command.segments[1].direction == 'U');
    CHECK(command.segments[1].distance == 2);

    CHECK(hq_parse_command("d>a*e2", &command));
    CHECK(command.type == HQ_COMMAND_ATTACK);
    CHECK(command.hero == HQ_DWARF);
    CHECK(command.target_row == 1);
    CHECK(command.target_col == 4);

    CHECK(hq_parse_command("m>AA10", &command));
    CHECK(command.type == HQ_COMMAND_TOGGLE_MONSTER);
    CHECK(command.target_row == 9);
    CHECK(command.target_col == 26);

    CHECK(hq_parse_command(" x ", &command));
    CHECK(command.type == HQ_COMMAND_END_TURN);
    CHECK(hq_parse_command("?", &command));
    CHECK(command.type == HQ_COMMAND_HELP);

    CHECK(!hq_parse_command("B>R", &command));
    CHECK(!hq_parse_command("B>A1", &command));
    CHECK(!hq_parse_command("M>*A1", &command));
    CHECK(!hq_parse_command("Z>R2", &command));
    CHECK(!hq_parse_command("B>R0", &command));

    char column[32];
    hq_format_column(0, column, sizeof(column));
    CHECK(strcmp(column, "A") == 0);
    hq_format_column(25, column, sizeof(column));
    CHECK(strcmp(column, "Z") == 0);
    hq_format_column(26, column, sizeof(column));
    CHECK(strcmp(column, "AA") == 0);
    hq_format_column(701, column, sizeof(column));
    CHECK(strcmp(column, "ZZ") == 0);

    HqTerminal centered = {.interactive = true, .columns = 100};
    CHECK(hq_terminal_center_padding(&centered, 60) == 20);
    centered.columns = 40;
    CHECK(hq_terminal_center_padding(&centered, 60) == 0);
    centered.interactive = false;
    centered.columns = 100;
    CHECK(hq_terminal_center_padding(&centered, 60) == 0);

    FILE *captured = tmpfile();
    CHECK(captured != NULL);
    if (captured != NULL) {
        centered.interactive = true;
        centered.columns = 10;
        hq_terminal_print_centered(captured, &centered, "alpha beta gamma");
        rewind(captured);
        char wrapped[64] = {0};
        size_t received = fread(wrapped, 1, sizeof(wrapped) - 1U, captured);
        CHECK(received == strlen("alpha beta\n  gamma\n"));
        CHECK(strcmp(wrapped, "alpha beta\n  gamma\n") == 0);
        fclose(captured);
    }
}

static bool position_in_room(const HqRoom *room, int row, int col) {
    return row >= room->top && row <= room->bottom &&
           col >= room->left && col <= room->right;
}

static bool board_is_connected(const HqGame *game) {
    const HqBoard *board = &game->board;
    size_t area = (size_t)board->rows * (size_t)board->cols;
    bool *visited = calloc(area, sizeof(*visited));
    int *queue = malloc(area * sizeof(*queue));
    if (visited == NULL || queue == NULL) {
        free(visited);
        free(queue);
        return false;
    }

    int start = -1;
    for (int row = 0; row < board->rows && start < 0; row++) {
        for (int col = 0; col < board->cols; col++) {
            const HqCell *cell = hq_cell_at_const(board, row, col);
            if (cell->type != HQ_CELL_WALL && cell->type != HQ_CELL_FURNITURE) {
                start = row * board->cols + col;
                break;
            }
        }
    }
    if (start < 0) {
        free(visited);
        free(queue);
        return false;
    }

    size_t head = 0;
    size_t tail = 0;
    queue[tail++] = start;
    visited[start] = true;
    static const int row_steps[4] = {-1, 1, 0, 0};
    static const int col_steps[4] = {0, 0, -1, 1};
    while (head < tail) {
        int current = queue[head++];
        int row = current / board->cols;
        int col = current % board->cols;
        for (int direction = 0; direction < 4; direction++) {
            int next_row = row + row_steps[direction];
            int next_col = col + col_steps[direction];
            if (!hq_in_bounds(board, next_row, next_col)) {
                continue;
            }
            int next = next_row * board->cols + next_col;
            const HqCell *cell = hq_cell_at_const(board, next_row, next_col);
            if (!visited[next] && cell->type != HQ_CELL_WALL &&
                cell->type != HQ_CELL_FURNITURE) {
                visited[next] = true;
                queue[tail++] = next;
            }
        }
    }

    bool connected = true;
    for (int row = 0; row < board->rows && connected; row++) {
        for (int col = 0; col < board->cols; col++) {
            const HqCell *cell = hq_cell_at_const(board, row, col);
            int index = row * board->cols + col;
            if (cell->type != HQ_CELL_WALL && cell->type != HQ_CELL_FURNITURE &&
                !visited[index]) {
                connected = false;
                break;
            }
        }
    }

    free(visited);
    free(queue);
    return connected;
}

static void check_level(HqGame *game) {
    CHECK(game->board.rows == 9 + 2 * ((int)game->level - 1));
    CHECK(game->board.cols == 15 + 2 * ((int)game->level - 1));
    CHECK(game->board.room_count == game->level);
    bool connected = board_is_connected(game);
    if (!connected) {
        fprintf(stderr, "Disconnected board at difficulty %d, level %u.\n",
                (int)game->difficulty, game->level);
    }
    CHECK(connected);

    int minimum_health = 3 * ((int)game->difficulty - 1) + 1;
    int maximum_health = 3 * (int)game->difficulty;
    for (size_t room_index = 0; room_index < game->board.room_count; room_index++) {
        const HqRoom *room = &game->board.rooms[room_index];
        int furniture = 0;
        int monsters = 0;
        for (int row = room->top; row <= room->bottom; row++) {
            for (int col = room->left; col <= room->right; col++) {
                HqCellType type = hq_cell_at_const(&game->board, row, col)->type;
                if (type == HQ_CELL_FURNITURE) {
                    furniture++;
                }
            }
        }
        for (size_t i = 0; i < game->monster_count; i++) {
            const HqMonster *monster = &game->monsters[i];
            if (monster->alive && position_in_room(room, monster->row, monster->col)) {
                monsters++;
                CHECK(monster->health >= minimum_health);
                CHECK(monster->health <= maximum_health);
            }
        }
        CHECK(furniture >= 1);
        CHECK(monsters >= 1);
        CHECK(monsters <= 2 * (int)game->difficulty);
    }

    for (size_t i = 0; i < game->hero_count; i++) {
        const HqHero *hero = &game->heroes[i];
        const HqCell *cell = hq_cell_at_const(&game->board, hero->row, hero->col);
        CHECK(hero->alive);
        CHECK(cell != NULL && cell->type == HQ_CELL_HERO);
        CHECK(cell != NULL && cell->occupant == (int)i);
    }
}

static void test_generation(void) {
    HqHeroClass heroes[] = {HQ_BARBARIAN, HQ_DWARF, HQ_ELF, HQ_WIZARD};
    unsigned maximum_level = generation_test_limit();
    for (int difficulty = HQ_EASY; difficulty <= HQ_IMPOSSIBLE; difficulty++) {
        HqGame game;
        CHECK(hq_game_init(&game, (HqDifficulty)difficulty,
                           heroes, HQ_HERO_CLASS_COUNT,
                           (unsigned)(1000 + difficulty), &test_terminal));
        check_level(&game);
        for (unsigned level = 2; level <= maximum_level; level++) {
            game.level = level;
            CHECK(hq_generate_level(&game));
            check_level(&game);
        }
        hq_game_destroy(&game);
    }
}

static void prepare_arena(HqGame *game, HqHeroClass hero_kind,
                          int hero_row, int hero_col,
                          int monster_row, int monster_col) {
    for (int row = 0; row < game->board.rows; row++) {
        for (int col = 0; col < game->board.cols; col++) {
            HqCell *cell = hq_cell_at(&game->board, row, col);
            cell->occupant = -1;
            cell->type = row == 0 || col == 0 ||
                         row == game->board.rows - 1 || col == game->board.cols - 1
                         ? HQ_CELL_WALL : HQ_CELL_FLOOR;
        }
    }
    for (size_t i = 0; i < game->monster_count; i++) {
        game->monsters[i].alive = false;
    }

    game->heroes[0].kind = hero_kind;
    game->heroes[0].health = hq_hero_starting_health(hero_kind);
    game->heroes[0].max_health = game->heroes[0].health;
    game->heroes[0].move_limit = hq_hero_move_limit(hero_kind);
    game->heroes[0].row = hero_row;
    game->heroes[0].col = hero_col;
    game->heroes[0].alive = true;
    game->heroes[0].moved = false;
    game->heroes[0].attacked = false;
    HqCell *hero_cell = hq_cell_at(&game->board, hero_row, hero_col);
    hero_cell->type = HQ_CELL_HERO;
    hero_cell->occupant = 0;

    CHECK(game->monster_count > 0);
    game->monsters[0] = (HqMonster) {
        .health = 9,
        .row = monster_row,
        .col = monster_col,
        .alive = true
    };
    HqCell *monster_cell = hq_cell_at(&game->board, monster_row, monster_col);
    monster_cell->type = HQ_CELL_MONSTER;
    monster_cell->occupant = 0;
}

static void move_test_monster(HqGame *game, int row, int col) {
    HqMonster *monster = &game->monsters[0];
    HqCell *old_cell = hq_cell_at(&game->board, monster->row, monster->col);
    old_cell->type = HQ_CELL_FLOOR;
    old_cell->occupant = -1;
    monster->row = row;
    monster->col = col;
    HqCell *new_cell = hq_cell_at(&game->board, row, col);
    new_cell->type = HQ_CELL_MONSTER;
    new_cell->occupant = 0;
}

static void test_attack_rules(void) {
    HqHeroClass selected = HQ_BARBARIAN;
    HqGame game;
    char message[HQ_MESSAGE_SIZE];
    CHECK(hq_game_init(&game, HQ_EASY, &selected, 1, 77, &test_terminal));

    prepare_arena(&game, HQ_BARBARIAN, 4, 4, 4, 5);
    CHECK(hq_can_hero_attack(&game, 0, 0, message, sizeof(message)));
    HqCommand attack;
    HqCombatReport report;
    CHECK(hq_parse_command("B>A*F5", &attack));
    CHECK(hq_apply_command(&game, &attack, message, sizeof(message), &report) ==
          HQ_ACTION_APPLIED);
    CHECK(game.damage_dealt == (unsigned)report.damage);
    move_test_monster(&game, 5, 5);
    CHECK(!hq_can_hero_attack(&game, 0, 0, message, sizeof(message)));

    prepare_arena(&game, HQ_DWARF, 4, 4, 5, 5);
    CHECK(hq_can_hero_attack(&game, 0, 0, message, sizeof(message)));
    move_test_monster(&game, 6, 5);
    CHECK(!hq_can_hero_attack(&game, 0, 0, message, sizeof(message)));

    prepare_arena(&game, HQ_ELF, 4, 4, 4, 8);
    CHECK(hq_can_hero_attack(&game, 0, 0, message, sizeof(message)));
    hq_cell_at(&game.board, 4, 6)->type = HQ_CELL_FURNITURE;
    CHECK(!hq_can_hero_attack(&game, 0, 0, message, sizeof(message)));
    hq_cell_at(&game.board, 4, 6)->type = HQ_CELL_FLOOR;
    move_test_monster(&game, 4, 5);
    CHECK(!hq_can_hero_attack(&game, 0, 0, message, sizeof(message)));

    prepare_arena(&game, HQ_WIZARD, 4, 4, 4, 10);
    hq_cell_at(&game.board, 4, 7)->type = HQ_CELL_WALL;
    CHECK(hq_can_hero_attack(&game, 0, 0, message, sizeof(message)));
    move_test_monster(&game, 5, 10);
    CHECK(!hq_can_hero_attack(&game, 0, 0, message, sizeof(message)));

    hq_game_destroy(&game);
}

static void test_actions_and_ai(void) {
    HqHeroClass selected = HQ_BARBARIAN;
    HqGame game;
    HqCommand command;
    HqCombatReport report;
    char message[HQ_MESSAGE_SIZE];
    CHECK(hq_game_init(&game, HQ_MEDIUM, &selected, 1, 99, &test_terminal));
    prepare_arena(&game, HQ_BARBARIAN, 4, 4, 4, 10);

    CHECK(hq_parse_command("B>R2U1", &command));
    CHECK(hq_apply_command(&game, &command, message, sizeof(message), &report) ==
          HQ_ACTION_APPLIED);
    CHECK(game.heroes[0].row == 3 && game.heroes[0].col == 6);
    CHECK(game.heroes[0].moved);
    CHECK(hq_apply_command(&game, &command, message, sizeof(message), &report) ==
          HQ_ACTION_INVALID);

    hq_reset_hero_actions(&game);
    prepare_arena(&game, HQ_BARBARIAN, 4, 10, 4, 2);
    int moved = 0;
    HqCombatReport reports[4];
    CHECK(hq_zargon_turn(&game, reports, 4, &moved) == 0);
    CHECK(moved == 1);
    CHECK(game.monsters[0].row == 4 && game.monsters[0].col == 9);
    CHECK(hq_zargon_turn(&game, reports, 4, &moved) == 1);
    CHECK(!reports[0].hero_attacking);
    CHECK(game.damage_taken == (unsigned)reports[0].damage);
    CHECK(game.turns_survived == 2);

    int toggle_row = 2;
    int toggle_col = 2;
    CHECK(hq_cell_at_const(&game.board, toggle_row, toggle_col)->type == HQ_CELL_FLOOR);
    command = (HqCommand) {
        .type = HQ_COMMAND_TOGGLE_MONSTER,
        .target_row = toggle_row,
        .target_col = toggle_col
    };
    size_t before = hq_living_monster_count(&game);
    unsigned defeated_before = game.monsters_defeated;
    CHECK(hq_apply_command(&game, &command, message, sizeof(message), &report) ==
          HQ_ACTION_APPLIED);
    CHECK(hq_living_monster_count(&game) == before + 1);
    CHECK(hq_apply_command(&game, &command, message, sizeof(message), &report) ==
          HQ_ACTION_APPLIED);
    CHECK(hq_living_monster_count(&game) == before);
    CHECK(game.monsters_defeated == defeated_before + 1U);

    CHECK(strcmp(hq_difficulty_name(HQ_EASY), "Easy") == 0);
    CHECK(strcmp(hq_difficulty_name(HQ_MEDIUM), "Medium") == 0);
    CHECK(strcmp(hq_difficulty_name(HQ_IMPOSSIBLE), "Impossible") == 0);

    hq_game_destroy(&game);
}

int main(void) {
    test_parser();
    test_generation();
    test_attack_rules();
    test_actions_and_ai();

    if (failures == 0) {
        printf("All %d checks passed.\n", checks);
        return EXIT_SUCCESS;
    }
    fprintf(stderr, "%d of %d checks failed.\n", failures, checks);
    return EXIT_FAILURE;
}

#endif
