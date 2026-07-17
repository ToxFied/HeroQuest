#include "heroquest.h"

#include <limits.h>
#include <stdarg.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static void set_message(char *buffer, size_t size, const char *format, ...)
    __attribute__((format(printf, 3, 4)));

static void set_message(char *buffer, size_t size, const char *format, ...) {
    va_list arguments;
    if (buffer == NULL || size == 0) {
        return;
    }
    va_start(arguments, format);
    vsnprintf(buffer, size, format, arguments);
    va_end(arguments);
}

static int random_between(int minimum, int maximum) {
    return minimum + rand() % (maximum - minimum + 1);
}

bool hq_in_bounds(const HqBoard *board, int row, int col) {
    return board != NULL && row >= 0 && col >= 0 &&
           row < board->rows && col < board->cols;
}

HqCell *hq_cell_at(HqBoard *board, int row, int col) {
    if (!hq_in_bounds(board, row, col)) {
        return NULL;
    }
    return &board->cells[(size_t)row * (size_t)board->cols + (size_t)col];
}

const HqCell *hq_cell_at_const(const HqBoard *board, int row, int col) {
    if (!hq_in_bounds(board, row, col)) {
        return NULL;
    }
    return &board->cells[(size_t)row * (size_t)board->cols + (size_t)col];
}

static void free_board(HqBoard *board) {
    free(board->cells);
    free(board->rooms);
    memset(board, 0, sizeof(*board));
}

static bool allocate_board(HqBoard *board, int rows, int cols, size_t room_count) {
    if (rows < 3 || cols < 3 || room_count == 0 ||
        (size_t)rows > SIZE_MAX / (size_t)cols ||
        (size_t)rows * (size_t)cols > SIZE_MAX / sizeof(HqCell)) {
        return false;
    }

    board->cells = calloc((size_t)rows * (size_t)cols, sizeof(*board->cells));
    board->rooms = calloc(room_count, sizeof(*board->rooms));
    if (board->cells == NULL || board->rooms == NULL) {
        free_board(board);
        return false;
    }
    board->rows = rows;
    board->cols = cols;
    board->room_count = room_count;
    return true;
}

static bool ensure_monster_capacity(HqGame *game, size_t needed) {
    if (needed <= game->monster_capacity) {
        return true;
    }

    size_t capacity = game->monster_capacity == 0 ? 16 : game->monster_capacity;
    while (capacity < needed) {
        if (capacity > SIZE_MAX / 2U) {
            return false;
        }
        capacity *= 2U;
    }
    if (capacity > SIZE_MAX / sizeof(*game->monsters)) {
        return false;
    }

    HqMonster *resized = realloc(game->monsters, capacity * sizeof(*resized));
    if (resized == NULL) {
        return false;
    }
    game->monsters = resized;
    game->monster_capacity = capacity;
    return true;
}

static int add_monster(HqGame *game, int row, int col, int health) {
    size_t index = game->monster_count;
    for (size_t i = 0; i < game->monster_count; i++) {
        if (!game->monsters[i].alive) {
            index = i;
            break;
        }
    }

    if (index == game->monster_count) {
        if (!ensure_monster_capacity(game, game->monster_count + 1U)) {
            return -1;
        }
        game->monster_count++;
    }

    game->monsters[index] = (HqMonster) {
        .health = health,
        .row = row,
        .col = col,
        .alive = true
    };
    HqCell *cell = hq_cell_at(&game->board, row, col);
    cell->type = HQ_CELL_MONSTER;
    cell->occupant = (int)index;
    return (int)index;
}

static bool room_can_split(const HqRoom *room, bool horizontal) {
    int extent = horizontal ? room->bottom - room->top + 1
                            : room->right - room->left + 1;
    return extent >= 7;
}

static bool split_one_room(HqBoard *board, size_t current_count) {
    size_t selected = SIZE_MAX;
    int selected_area = -1;

    for (size_t i = 0; i < current_count; i++) {
        bool horizontal = room_can_split(&board->rooms[i], true);
        bool vertical = room_can_split(&board->rooms[i], false);
        if (!horizontal && !vertical) {
            continue;
        }
        int height = board->rooms[i].bottom - board->rooms[i].top + 1;
        int width = board->rooms[i].right - board->rooms[i].left + 1;
        int area = height * width;
        if (area > selected_area) {
            selected = i;
            selected_area = area;
        }
    }

    if (selected == SIZE_MAX) {
        return false;
    }

    HqRoom original = board->rooms[selected];
    bool can_horizontal = room_can_split(&original, true);
    bool can_vertical = room_can_split(&original, false);
    bool horizontal;
    if (can_horizontal && can_vertical) {
        int height = original.bottom - original.top + 1;
        int width = original.right - original.left + 1;
        if (height > width + 2) {
            horizontal = true;
        } else if (width > height + 2) {
            horizontal = false;
        } else {
            horizontal = rand() % 2 == 0;
        }
    } else {
        horizontal = can_horizontal;
    }

    if (horizontal) {
        int wall_row = random_between(original.top + 3, original.bottom - 3);
        for (int col = original.left; col <= original.right; col++) {
            HqCell *cell = hq_cell_at(board, wall_row, col);
            cell->type = HQ_CELL_WALL;
            cell->occupant = -1;
        }
        int door_count = original.right - original.left >= 9 && rand() % 3 == 0 ? 2 : 1;
        for (int door = 0; door < door_count; door++) {
            int door_col = random_between(original.left, original.right);
            HqCell *cell = hq_cell_at(board, wall_row, door_col);
            cell->type = HQ_CELL_FLOOR;
            cell->occupant = -1;
        }
        if (hq_in_bounds(board, wall_row, original.left - 1) &&
            hq_cell_at_const(board, wall_row, original.left - 1)->type ==
                HQ_CELL_FLOOR) {
            hq_cell_at(board, wall_row, original.left)->type = HQ_CELL_FLOOR;
        }
        if (hq_in_bounds(board, wall_row, original.right + 1) &&
            hq_cell_at_const(board, wall_row, original.right + 1)->type ==
                HQ_CELL_FLOOR) {
            hq_cell_at(board, wall_row, original.right)->type = HQ_CELL_FLOOR;
        }
        board->rooms[selected] = (HqRoom) {
            original.top, original.left, wall_row - 1, original.right
        };
        board->rooms[current_count] = (HqRoom) {
            wall_row + 1, original.left, original.bottom, original.right
        };
    } else {
        int wall_col = random_between(original.left + 3, original.right - 3);
        for (int row = original.top; row <= original.bottom; row++) {
            HqCell *cell = hq_cell_at(board, row, wall_col);
            cell->type = HQ_CELL_WALL;
            cell->occupant = -1;
        }
        int door_count = original.bottom - original.top >= 9 && rand() % 3 == 0 ? 2 : 1;
        for (int door = 0; door < door_count; door++) {
            int door_row = random_between(original.top, original.bottom);
            HqCell *cell = hq_cell_at(board, door_row, wall_col);
            cell->type = HQ_CELL_FLOOR;
            cell->occupant = -1;
        }
        if (hq_in_bounds(board, original.top - 1, wall_col) &&
            hq_cell_at_const(board, original.top - 1, wall_col)->type ==
                HQ_CELL_FLOOR) {
            hq_cell_at(board, original.top, wall_col)->type = HQ_CELL_FLOOR;
        }
        if (hq_in_bounds(board, original.bottom + 1, wall_col) &&
            hq_cell_at_const(board, original.bottom + 1, wall_col)->type ==
                HQ_CELL_FLOOR) {
            hq_cell_at(board, original.bottom, wall_col)->type = HQ_CELL_FLOOR;
        }
        board->rooms[selected] = (HqRoom) {
            original.top, original.left, original.bottom, wall_col - 1
        };
        board->rooms[current_count] = (HqRoom) {
            original.top, wall_col + 1, original.bottom, original.right
        };
    }
    return true;
}

static bool find_random_floor_in_room(HqBoard *board, const HqRoom *room,
                                      int *row, int *col) {
    for (int attempt = 0; attempt < 512; attempt++) {
        int candidate_row = random_between(room->top, room->bottom);
        int candidate_col = random_between(room->left, room->right);
        if (hq_cell_at(board, candidate_row, candidate_col)->type == HQ_CELL_FLOOR) {
            *row = candidate_row;
            *col = candidate_col;
            return true;
        }
    }

    for (int candidate_row = room->top; candidate_row <= room->bottom; candidate_row++) {
        for (int candidate_col = room->left; candidate_col <= room->right; candidate_col++) {
            if (hq_cell_at(board, candidate_row, candidate_col)->type == HQ_CELL_FLOOR) {
                *row = candidate_row;
                *col = candidate_col;
                return true;
            }
        }
    }
    return false;
}

static bool board_walkable_connected(const HqBoard *board,
                                     bool *visited, int *queue) {
    size_t area = (size_t)board->rows * (size_t)board->cols;
    memset(visited, 0, area * sizeof(*visited));

    int start = -1;
    size_t walkable_count = 0;
    for (int row = 0; row < board->rows; row++) {
        for (int col = 0; col < board->cols; col++) {
            const HqCell *cell = hq_cell_at_const(board, row, col);
            if (cell->type != HQ_CELL_WALL && cell->type != HQ_CELL_FURNITURE) {
                if (start < 0) {
                    start = row * board->cols + col;
                }
                walkable_count++;
            }
        }
    }

    size_t reached = 0;
    size_t head = 0;
    size_t tail = 0;
    if (start >= 0) {
        queue[tail++] = start;
        visited[start] = true;
    }
    static const int row_steps[4] = {-1, 1, 0, 0};
    static const int col_steps[4] = {0, 0, -1, 1};
    while (head < tail) {
        int current = queue[head++];
        int row = current / board->cols;
        int col = current % board->cols;
        reached++;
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

    return start >= 0 && reached == walkable_count;
}

static bool place_furniture(HqBoard *board, const HqRoom *room) {
    size_t area = (size_t)board->rows * (size_t)board->cols;
    bool *visited = malloc(area * sizeof(*visited));
    int *queue = malloc(area * sizeof(*queue));
    if (visited == NULL || queue == NULL) {
        free(visited);
        free(queue);
        return false;
    }

    int count = 1 + (rand() % 3 == 0 ? 1 : 0);
    for (int i = 0; i < count; i++) {
        bool placed = false;
        for (int attempt = 0; attempt < 512; attempt++) {
            int row = random_between(room->top, room->bottom);
            int col = random_between(room->left, room->right);
            HqCell *cell = hq_cell_at(board, row, col);
            if (cell->type != HQ_CELL_FLOOR) {
                continue;
            }
            cell->type = HQ_CELL_FURNITURE;
            cell->occupant = -1;
            if (board_walkable_connected(board, visited, queue)) {
                placed = true;
                break;
            }
            cell->type = HQ_CELL_FLOOR;
        }
        if (!placed) {
            if (i == 0) {
                free(visited);
                free(queue);
                return false;
            }
            break;
        }
    }
    free(visited);
    free(queue);
    return true;
}

static bool place_level_entities(HqGame *game) {
    if (game->board.room_count == 0) {
        return false;
    }
    const size_t room_count = game->board.room_count;
    int maximum_monsters = 2 * (int)game->difficulty;
    int minimum_health = 3 * ((int)game->difficulty - 1) + 1;
    int maximum_health = 3 * (int)game->difficulty;

    game->monster_count = 0;
    for (size_t i = 0; i < room_count; i++) {
        if (!place_furniture(&game->board, &game->board.rooms[i])) {
            return false;
        }
    }

    for (size_t i = 0; i < room_count; i++) {
        int count = random_between(1, maximum_monsters);
        for (int monster = 0; monster < count; monster++) {
            int row;
            int col;
            if (!find_random_floor_in_room(&game->board, &game->board.rooms[i],
                                           &row, &col)) {
                return false;
            }
            if (add_monster(game, row, col,
                            random_between(minimum_health, maximum_health)) < 0) {
                return false;
            }
        }
    }

    for (size_t i = 0; i < game->hero_count; i++) {
        HqHero *hero = &game->heroes[i];
        if (!hero->alive) {
            continue;
        }
        size_t first_room = (size_t)rand() % room_count;
        bool placed = false;
        for (size_t offset = 0; offset < room_count; offset++) {
            size_t room_index = (first_room + offset) % room_count;
            int row;
            int col;
            if (find_random_floor_in_room(&game->board,
                                          &game->board.rooms[room_index],
                                          &row, &col)) {
                HqCell *cell = hq_cell_at(&game->board, row, col);
                cell->type = HQ_CELL_HERO;
                cell->occupant = (int)i;
                hero->row = row;
                hero->col = col;
                placed = true;
                break;
            }
        }
        if (!placed) {
            return false;
        }
    }
    return true;
}

bool hq_generate_level(HqGame *game) {
    if (game == NULL || game->level == 0) {
        return false;
    }

    unsigned long long level_offset = (unsigned long long)game->level - 1ULL;
    unsigned long long rows_value = 9ULL + 2ULL * level_offset;
    unsigned long long cols_value = 15ULL + 2ULL * level_offset;
    if (rows_value > INT_MAX || cols_value > INT_MAX) {
        return false;
    }

    HqBoard next = {0};
    if (!allocate_board(&next, (int)rows_value, (int)cols_value, game->level)) {
        return false;
    }

    for (int row = 0; row < next.rows; row++) {
        for (int col = 0; col < next.cols; col++) {
            HqCell *cell = hq_cell_at(&next, row, col);
            cell->occupant = -1;
            cell->type = row == 0 || col == 0 ||
                         row == next.rows - 1 || col == next.cols - 1
                         ? HQ_CELL_WALL : HQ_CELL_FLOOR;
        }
    }

    next.rooms[0] = (HqRoom) {1, 1, next.rows - 2, next.cols - 2};
    for (size_t count = 1; count < next.room_count; count++) {
        if (!split_one_room(&next, count)) {
            free_board(&next);
            return false;
        }
    }

    free_board(&game->board);
    game->board = next;
    if (!place_level_entities(game)) {
        free_board(&game->board);
        game->monster_count = 0;
        return false;
    }
    hq_reset_hero_actions(game);
    return true;
}

bool hq_game_init(HqGame *game, HqDifficulty difficulty,
                  const HqHeroClass *heroes, size_t hero_count,
                  unsigned seed, const HqTerminal *terminal) {
    if (game == NULL || heroes == NULL || hero_count == 0 ||
        hero_count > HQ_HERO_CLASS_COUNT ||
        difficulty < HQ_EASY || difficulty > HQ_IMPOSSIBLE) {
        return false;
    }

    memset(game, 0, sizeof(*game));
    bool selected[HQ_HERO_CLASS_COUNT] = {false};
    for (size_t i = 0; i < hero_count; i++) {
        if (heroes[i] < HQ_BARBARIAN || heroes[i] > HQ_WIZARD || selected[heroes[i]]) {
            return false;
        }
        selected[heroes[i]] = true;
        int health = hq_hero_starting_health(heroes[i]);
        game->heroes[i] = (HqHero) {
            .kind = heroes[i],
            .health = health,
            .max_health = health,
            .move_limit = hq_hero_move_limit(heroes[i]),
            .row = -1,
            .col = -1,
            .alive = true,
            .moved = false,
            .attacked = false
        };
    }
    game->hero_count = hero_count;
    game->difficulty = difficulty;
    game->level = 1;
    game->seed = seed;
    if (terminal != NULL) {
        game->terminal = *terminal;
    }
    srand(seed);

    if (!hq_generate_level(game)) {
        hq_game_destroy(game);
        return false;
    }
    return true;
}

void hq_game_destroy(HqGame *game) {
    if (game == NULL) {
        return;
    }
    free_board(&game->board);
    free(game->monsters);
    memset(game, 0, sizeof(*game));
}

void hq_reset_hero_actions(HqGame *game) {
    for (size_t i = 0; i < game->hero_count; i++) {
        game->heroes[i].moved = false;
        game->heroes[i].attacked = false;
    }
}

bool hq_all_hero_actions_complete(const HqGame *game) {
    for (size_t i = 0; i < game->hero_count; i++) {
        if (game->heroes[i].alive &&
            (!game->heroes[i].moved || !game->heroes[i].attacked)) {
            return false;
        }
    }
    return true;
}

bool hq_all_heroes_dead(const HqGame *game) {
    for (size_t i = 0; i < game->hero_count; i++) {
        if (game->heroes[i].alive) {
            return false;
        }
    }
    return true;
}

size_t hq_living_monster_count(const HqGame *game) {
    size_t count = 0;
    for (size_t i = 0; i < game->monster_count; i++) {
        if (game->monsters[i].alive) {
            count++;
        }
    }
    return count;
}

static int hero_index_for_class(const HqGame *game, HqHeroClass kind) {
    for (size_t i = 0; i < game->hero_count; i++) {
        if (game->heroes[i].kind == kind) {
            return (int)i;
        }
    }
    return -1;
}

static int decimal_width(int value) {
    int width = 1;
    while (value >= 10) {
        value /= 10;
        width++;
    }
    return width;
}

static void print_padding(FILE *out, unsigned count) {
    for (unsigned i = 0; i < count; i++) {
        fputc(' ', out);
    }
}

static char cell_symbol(const HqGame *game, const HqCell *cell) {
    switch (cell->type) {
        case HQ_CELL_FLOOR:
            return '.';
        case HQ_CELL_WALL:
            return '#';
        case HQ_CELL_FURNITURE:
            return '@';
        case HQ_CELL_HERO:
            if (cell->occupant >= 0 && (size_t)cell->occupant < game->hero_count) {
                return hq_hero_symbol(game->heroes[cell->occupant].kind);
            }
            return '?';
        case HQ_CELL_MONSTER:
            if (cell->occupant >= 0 && (size_t)cell->occupant < game->monster_count) {
                int health = game->monsters[cell->occupant].health;
                return (char)('0' + (health < 0 ? 0 : health > 9 ? 9 : health));
            }
            return '?';
    }
    return '?';
}

static const char *cell_color(const HqGame *game, const HqCell *cell) {
    if (!game->terminal.color) {
        return "";
    }
    switch (cell->type) {
        case HQ_CELL_WALL:
            return "\033[90m";
        case HQ_CELL_FURNITURE:
            return "\033[33m";
        case HQ_CELL_HERO:
            return "\033[1;36m";
        case HQ_CELL_MONSTER:
            return "\033[1;31m";
        case HQ_CELL_FLOOR:
            return "\033[2;37m";
    }
    return "";
}

void hq_print_board(const HqGame *game, FILE *out) {
    char last_column[32];
    hq_format_column(game->board.cols - 1, last_column, sizeof(last_column));
    int row_width = decimal_width(game->board.rows);
    int cell_width = (int)strlen(last_column) + 1;
    if (cell_width < 3) {
        cell_width = 3;
    }
    unsigned preferred_width = (unsigned)row_width + 2U +
                               (unsigned)game->board.cols * (unsigned)cell_width;
    if (game->terminal.interactive &&
        preferred_width > game->terminal.columns && strlen(last_column) == 1U) {
        cell_width = 2;
    }
    unsigned board_width = (unsigned)row_width + 2U +
                           (unsigned)game->board.cols * (unsigned)cell_width;
    unsigned padding = hq_terminal_center_padding(&game->terminal, board_width);

    fputc('\n', out);
    print_padding(out, padding);
    fprintf(out, "%*s  ", row_width, "");
    for (int col = 0; col < game->board.cols; col++) {
        char label[32];
        hq_format_column(col, label, sizeof(label));
        fprintf(out, "%*s", cell_width, label);
    }
    fputc('\n', out);

    for (int row = 0; row < game->board.rows; row++) {
        print_padding(out, padding);
        fprintf(out, "%*d |", row_width, row + 1);
        for (int col = 0; col < game->board.cols; col++) {
            const HqCell *cell = hq_cell_at_const(&game->board, row, col);
            fprintf(out, "%s%*c%s", cell_color(game, cell), cell_width,
                    cell_symbol(game, cell),
                    game->terminal.color ? "\033[0m" : "");
        }
        fputc('\n', out);
    }

    fputc('\n', out);
    char status_line[512];
    snprintf(status_line, sizeof(status_line),
             "Level %u  |  %s  |  Monsters: %zu",
             game->level, hq_difficulty_name(game->difficulty),
             hq_living_monster_count(game));
    hq_terminal_print_centered(out, &game->terminal, status_line);

    size_t used = (size_t)snprintf(status_line, sizeof(status_line), "Heroes: ");
    for (size_t i = 0; i < game->hero_count; i++) {
        if (used >= sizeof(status_line)) {
            break;
        }
        const HqHero *hero = &game->heroes[i];
        int written;
        if (hero->alive) {
            written = snprintf(status_line + used, sizeof(status_line) - used,
                               "%s%c:%d/%d [%s, %s]", i > 0 ? "  " : "",
                               hq_hero_symbol(hero->kind), hero->health,
                               hero->max_health,
                               hero->moved ? "moved" : "move ready",
                               hero->attacked ? "attacked" : "attack ready");
        } else {
            written = snprintf(status_line + used, sizeof(status_line) - used,
                               "%s%c:DEAD", i > 0 ? "  " : "",
                               hq_hero_symbol(hero->kind));
        }
        if (written < 0) {
            break;
        }
        size_t added = (size_t)written;
        if (added >= sizeof(status_line) - used) {
            break;
        }
        used += added;
    }
    hq_terminal_print_centered(out, &game->terminal, status_line);

    snprintf(status_line, sizeof(status_line),
             "Run: %u turn(s) | %u defeated | %u damage dealt | %u taken",
             game->turns_survived, game->monsters_defeated,
             game->damage_dealt, game->damage_taken);
    hq_terminal_print_centered(out, &game->terminal, status_line);
    hq_terminal_print_centered(
        out, &game->terminal,
        "Legend: # wall  |  @ furniture  |  1-9 monster health  |  . open floor");
}

const char *hq_difficulty_name(HqDifficulty difficulty) {
    switch (difficulty) {
        case HQ_EASY:
            return "Easy";
        case HQ_MEDIUM:
            return "Medium";
        case HQ_IMPOSSIBLE:
            return "Impossible";
    }
    return "Unknown difficulty";
}

static void print_activity_border(HqGame *game, const char *caption) {
    size_t caption_length = caption == NULL ? 0 : strlen(caption);
    unsigned available = game->terminal.columns > 4U
                         ? game->terminal.columns - 2U : game->terminal.columns;
    unsigned inner_width = caption_length > (size_t)UINT_MAX - 4U
                           ? available : (unsigned)caption_length + 4U;
    if (inner_width < 28U) {
        inner_width = 28U;
    }
    if (inner_width > 72U) {
        inner_width = 72U;
    }
    if (inner_width > available && available > 0U) {
        inner_width = available;
    }
    if (inner_width < 4U) {
        return;
    }

    unsigned total_width = inner_width + 2U;
    unsigned padding = hq_terminal_center_padding(&game->terminal, total_width);
    unsigned marker = game->animation_phase % inner_width;
    const char *accent = game->terminal.color ? "\033[1;35m" : "";
    const char *reset = game->terminal.color ? "\033[0m" : "";

    print_padding(stdout, padding);
    fputc('+', stdout);
    for (unsigned i = 0; i < inner_width; i++) {
        if (i == marker) {
            fprintf(stdout, "%s*%s", accent, reset);
        } else {
            fputc('-', stdout);
        }
    }
    fputs("+\n", stdout);

    unsigned visible_caption = caption_length < inner_width
                               ? (unsigned)caption_length : inner_width;
    unsigned left = (inner_width - visible_caption) / 2U;
    unsigned right = inner_width - visible_caption - left;
    print_padding(stdout, padding);
    fputc('|', stdout);
    print_padding(stdout, left);
    if (visible_caption > 0U) {
        fprintf(stdout, "%.*s", (int)visible_caption, caption);
    }
    print_padding(stdout, right);
    fputs("|\n", stdout);

    print_padding(stdout, padding);
    fputc('+', stdout);
    unsigned bottom_marker = inner_width - marker - 1U;
    for (unsigned i = 0; i < inner_width; i++) {
        if (i == bottom_marker) {
            fprintf(stdout, "%s*%s", accent, reset);
        } else {
            fputc('-', stdout);
        }
    }
    fputs("+\n", stdout);
    game->animation_phase++;
}

static void animate_board(HqGame *game, const char *caption) {
    if (!game->terminal.animations) {
        return;
    }
    hq_terminal_clear(&game->terminal);
    print_activity_border(game, caption);
    hq_print_board(game, stdout);
    fflush(stdout);
    hq_terminal_sleep(game->terminal.animation_delay_ms);
}

static bool line_of_sight_clear(const HqGame *game, int from_row, int from_col,
                                int to_row, int to_col) {
    int row_step = to_row == from_row ? 0 : (to_row > from_row ? 1 : -1);
    int col_step = to_col == from_col ? 0 : (to_col > from_col ? 1 : -1);
    int row = from_row + row_step;
    int col = from_col + col_step;
    while (row != to_row || col != to_col) {
        if (hq_cell_at_const(&game->board, row, col)->type != HQ_CELL_FLOOR) {
            return false;
        }
        row += row_step;
        col += col_step;
    }
    return true;
}

bool hq_can_hero_attack(const HqGame *game, int hero_index, int monster_index,
                        char *message, size_t message_size) {
    if (hero_index < 0 || (size_t)hero_index >= game->hero_count ||
        monster_index < 0 || (size_t)monster_index >= game->monster_count ||
        !game->heroes[hero_index].alive || !game->monsters[monster_index].alive) {
        set_message(message, message_size, "That attacker or target is not active.");
        return false;
    }

    const HqHero *hero = &game->heroes[hero_index];
    const HqMonster *monster = &game->monsters[monster_index];
    int row_distance = abs(hero->row - monster->row);
    int col_distance = abs(hero->col - monster->col);
    int manhattan = row_distance + col_distance;
    bool valid = false;

    switch (hero->kind) {
        case HQ_BARBARIAN:
            valid = manhattan == 1;
            if (!valid) {
                set_message(message, message_size,
                            "Barbarian can attack only an orthogonally adjacent monster.");
            }
            break;
        case HQ_DWARF:
            valid = row_distance <= 1 && col_distance <= 1 && manhattan > 0;
            if (!valid) {
                set_message(message, message_size,
                            "Dwarf can attack only an adjacent monster, including diagonals.");
            }
            break;
        case HQ_ELF:
            valid = (row_distance == 0 || col_distance == 0) && manhattan > 1;
            if (valid && !line_of_sight_clear(game, hero->row, hero->col,
                                               monster->row, monster->col)) {
                valid = false;
                set_message(message, message_size,
                            "Elf's line of sight is blocked.");
            } else if (!valid) {
                set_message(message, message_size,
                            "Elf needs a non-adjacent monster in the same row or column.");
            }
            break;
        case HQ_WIZARD:
            valid = row_distance == 0 || col_distance == 0;
            if (!valid) {
                set_message(message, message_size,
                            "Wizard needs a monster in the same row or column.");
            }
            break;
    }
    return valid;
}

static int roll_skulls(int dice) {
    int skulls = 0;
    for (int i = 0; i < dice; i++) {
        if (rand() % 6 < 3) {
            skulls++;
        }
    }
    return skulls;
}

static int roll_black_shields(int dice) {
    int shields = 0;
    for (int i = 0; i < dice; i++) {
        if (rand() % 6 == 0) {
            shields++;
        }
    }
    return shields;
}

static int roll_white_shields(int dice) {
    int shields = 0;
    for (int i = 0; i < dice; i++) {
        if (rand() % 6 < 2) {
            shields++;
        }
    }
    return shields;
}

static HqActionResult move_hero(HqGame *game, int hero_index,
                                const HqCommand *command,
                                char *message, size_t message_size) {
    HqHero *hero = &game->heroes[hero_index];
    if (hero->moved) {
        set_message(message, message_size, "%s has already moved this turn.",
                    hq_hero_name(hero->kind));
        return HQ_ACTION_INVALID;
    }

    int total = 0;
    for (size_t i = 0; i < command->segment_count; i++) {
        if (command->segments[i].distance > hero->move_limit - total) {
            set_message(message, message_size,
                        "%s can move at most %d squares per turn.",
                        hq_hero_name(hero->kind), hero->move_limit);
            return HQ_ACTION_INVALID;
        }
        total += command->segments[i].distance;
    }

    int row = hero->row;
    int col = hero->col;
    int path_rows[HQ_MAX_HERO_MOVEMENT];
    int path_cols[HQ_MAX_HERO_MOVEMENT];
    int path_length = 0;
    for (size_t segment = 0; segment < command->segment_count; segment++) {
        int row_step = 0;
        int col_step = 0;
        switch (command->segments[segment].direction) {
            case 'U': row_step = -1; break;
            case 'D': row_step = 1; break;
            case 'L': col_step = -1; break;
            case 'R': col_step = 1; break;
            default: break;
        }
        for (int step = 0; step < command->segments[segment].distance; step++) {
            row += row_step;
            col += col_step;
            if (!hq_in_bounds(&game->board, row, col)) {
                set_message(message, message_size,
                            "That path leaves the dungeon.");
                return HQ_ACTION_INVALID;
            }
            const HqCell *cell = hq_cell_at_const(&game->board, row, col);
            bool returning_to_start = row == hero->row && col == hero->col;
            if (cell->type != HQ_CELL_FLOOR && !returning_to_start) {
                set_message(message, message_size,
                            "That path is blocked at row %d, column %d.",
                            row + 1, col + 1);
                return HQ_ACTION_INVALID;
            }
            path_rows[path_length] = row;
            path_cols[path_length] = col;
            path_length++;
        }
    }

    char animation_caption[HQ_MESSAGE_SIZE];
    set_message(animation_caption, sizeof(animation_caption),
                "%s begins moving...", hq_hero_name(hero->kind));
    animate_board(game, animation_caption);

    for (int step = 0; step < path_length; step++) {
        HqCell *origin = hq_cell_at(&game->board, hero->row, hero->col);
        origin->type = HQ_CELL_FLOOR;
        origin->occupant = -1;
        HqCell *destination = hq_cell_at(&game->board,
                                         path_rows[step], path_cols[step]);
        destination->type = HQ_CELL_HERO;
        destination->occupant = hero_index;
        hero->row = path_rows[step];
        hero->col = path_cols[step];

        if (step + 1 < path_length) {
            char frame_column[32];
            hq_format_column(hero->col, frame_column, sizeof(frame_column));
            set_message(animation_caption, sizeof(animation_caption),
                        "%s advances to %s%d...", hq_hero_name(hero->kind),
                        frame_column, hero->row + 1);
            animate_board(game, animation_caption);
        }
    }
    hero->moved = true;

    char column[32];
    hq_format_column(hero->col, column, sizeof(column));
    set_message(message, message_size, "%s moved %d square(s) to %s%d.",
                hq_hero_name(hero->kind), total, column, hero->row + 1);
    return HQ_ACTION_APPLIED;
}

static HqActionResult attack_monster(HqGame *game, int hero_index,
                                     int monster_index,
                                     char *message, size_t message_size,
                                     HqCombatReport *report) {
    HqHero *hero = &game->heroes[hero_index];
    HqMonster *monster = &game->monsters[monster_index];
    if (hero->attacked) {
        set_message(message, message_size, "%s has already attacked this turn.",
                    hq_hero_name(hero->kind));
        return HQ_ACTION_INVALID;
    }
    if (!hq_can_hero_attack(game, hero_index, monster_index,
                            message, message_size)) {
        return HQ_ACTION_INVALID;
    }

    char target_column[32];
    char animation_caption[HQ_MESSAGE_SIZE];
    hq_format_column(monster->col, target_column, sizeof(target_column));
    set_message(animation_caption, sizeof(animation_caption),
                "%s attacks the monster at %s%d. The combat dice tumble...",
                hq_hero_name(hero->kind), target_column, monster->row + 1);
    animate_board(game, animation_caption);

    int skulls = roll_skulls(3);
    int shields = roll_black_shields(2);
    int damage = skulls > shields ? skulls - shields : 0;
    monster->health -= damage;
    hero->attacked = true;
    game->damage_dealt += (unsigned)damage;

    bool died = monster->health <= 0;
    if (died) {
        game->monsters_defeated++;
        monster->alive = false;
        HqCell *cell = hq_cell_at(&game->board, monster->row, monster->col);
        cell->type = HQ_CELL_FLOOR;
        cell->occupant = -1;
    }

    HqCombatReport resolved = {
        .hero_attacking = true,
        .hero_index = hero_index,
        .monster_index = monster_index,
        .skulls = skulls,
        .shields = shields,
        .damage = damage,
        .defender_died = died
    };
    if (report != NULL) {
        *report = resolved;
    }
    hq_format_combat_report(game, &resolved, message, message_size);
    return HQ_ACTION_APPLIED;
}

static HqActionResult toggle_monster(HqGame *game, int row, int col,
                                     char *message, size_t message_size) {
    if (!hq_in_bounds(&game->board, row, col)) {
        set_message(message, message_size, "That cell is outside the dungeon.");
        return HQ_ACTION_INVALID;
    }
    HqCell *cell = hq_cell_at(&game->board, row, col);
    char column[32];
    hq_format_column(col, column, sizeof(column));

    if (cell->type == HQ_CELL_FLOOR) {
        int minimum_health = 3 * ((int)game->difficulty - 1) + 1;
        int maximum_health = 3 * (int)game->difficulty;
        int health = random_between(minimum_health, maximum_health);
        if (add_monster(game, row, col, health) < 0) {
            set_message(message, message_size,
                        "Zargon failed to summon a monster: out of memory.");
            return HQ_ACTION_INVALID;
        }
        set_message(message, message_size,
                    "Zargon summoned a %d-health monster at %s%d.",
                    health, column, row + 1);
        return HQ_ACTION_APPLIED;
    }

    if (cell->type == HQ_CELL_MONSTER && cell->occupant >= 0 &&
        (size_t)cell->occupant < game->monster_count) {
        game->monsters[cell->occupant].alive = false;
        game->monsters_defeated++;
        cell->type = HQ_CELL_FLOOR;
        cell->occupant = -1;
        set_message(message, message_size,
                    "The monster at %s%d was eliminated.", column, row + 1);
        return HQ_ACTION_APPLIED;
    }

    set_message(message, message_size,
                "Zargon cannot alter %s%d: it is not empty or occupied by a monster.",
                column, row + 1);
    return HQ_ACTION_INVALID;
}

HqActionResult hq_apply_command(HqGame *game, const HqCommand *command,
                                char *message, size_t message_size,
                                HqCombatReport *report) {
    if (report != NULL) {
        memset(report, 0, sizeof(*report));
        report->hero_index = -1;
        report->monster_index = -1;
    }
    if (game == NULL || command == NULL) {
        set_message(message, message_size, "Internal command error.");
        return HQ_ACTION_INVALID;
    }

    if (command->type == HQ_COMMAND_TOGGLE_MONSTER) {
        return toggle_monster(game, command->target_row, command->target_col,
                              message, message_size);
    }
    if (command->type != HQ_COMMAND_MOVE && command->type != HQ_COMMAND_ATTACK) {
        set_message(message, message_size, "That command is not an in-game action.");
        return HQ_ACTION_INVALID;
    }

    int hero_index = hero_index_for_class(game, command->hero);
    if (hero_index < 0) {
        set_message(message, message_size, "That hero is not in this party.");
        return HQ_ACTION_INVALID;
    }
    if (!game->heroes[hero_index].alive) {
        set_message(message, message_size, "%s has fallen and cannot act.",
                    hq_hero_name(command->hero));
        return HQ_ACTION_INVALID;
    }

    if (command->type == HQ_COMMAND_MOVE) {
        return move_hero(game, hero_index, command, message, message_size);
    }

    if (!hq_in_bounds(&game->board, command->target_row, command->target_col)) {
        set_message(message, message_size, "That target is outside the dungeon.");
        return HQ_ACTION_INVALID;
    }
    const HqCell *target = hq_cell_at_const(&game->board,
                                            command->target_row,
                                            command->target_col);
    if (target->type != HQ_CELL_MONSTER || target->occupant < 0) {
        set_message(message, message_size, "There is no monster in that cell.");
        return HQ_ACTION_INVALID;
    }
    return attack_monster(game, hero_index, target->occupant,
                          message, message_size, report);
}

static int adjacent_hero(const HqGame *game, int row, int col) {
    for (size_t i = 0; i < game->hero_count; i++) {
        const HqHero *hero = &game->heroes[i];
        if (hero->alive && abs(hero->row - row) + abs(hero->col - col) == 1) {
            return (int)i;
        }
    }
    return -1;
}

static bool move_monster_toward_hero(HqGame *game, int monster_index,
                                     int *animation_budget) {
    HqMonster *monster = &game->monsters[monster_index];
    size_t area = (size_t)game->board.rows * (size_t)game->board.cols;
    int *previous = malloc(area * sizeof(*previous));
    int *queue = malloc(area * sizeof(*queue));
    if (previous == NULL || queue == NULL) {
        free(previous);
        free(queue);
        return false;
    }

    for (size_t i = 0; i < area; i++) {
        previous[i] = -2;
    }
    int start = monster->row * game->board.cols + monster->col;
    previous[start] = -1;
    size_t head = 0;
    size_t tail = 0;
    queue[tail++] = start;
    int goal = -1;
    static const int row_steps[4] = {-1, 1, 0, 0};
    static const int col_steps[4] = {0, 0, -1, 1};

    while (head < tail) {
        int current = queue[head++];
        int row = current / game->board.cols;
        int col = current % game->board.cols;
        if (current != start && adjacent_hero(game, row, col) >= 0) {
            goal = current;
            break;
        }

        int rotation = rand() % 4;
        for (int offset = 0; offset < 4; offset++) {
            int direction = (rotation + offset) % 4;
            int next_row = row + row_steps[direction];
            int next_col = col + col_steps[direction];
            if (!hq_in_bounds(&game->board, next_row, next_col)) {
                continue;
            }
            int next = next_row * game->board.cols + next_col;
            if (previous[next] != -2 ||
                hq_cell_at_const(&game->board, next_row, next_col)->type != HQ_CELL_FLOOR) {
                continue;
            }
            previous[next] = current;
            queue[tail++] = next;
        }
    }

    bool moved = false;
    if (goal >= 0) {
        int distance = 0;
        for (int current = goal; current != start; current = previous[current]) {
            distance++;
        }
        int *path = malloc(((size_t)distance + 1U) * sizeof(*path));
        if (path != NULL) {
            int current = goal;
            for (int position = distance; position >= 0; position--) {
                path[position] = current;
                if (current == start) {
                    break;
                }
                current = previous[current];
            }
            int steps = distance < HQ_MONSTER_MOVE_LIMIT
                        ? distance : HQ_MONSTER_MOVE_LIMIT;
            for (int step = 1; step <= steps; step++) {
                int destination = path[step];
                int destination_row = destination / game->board.cols;
                int destination_col = destination % game->board.cols;
                HqCell *origin = hq_cell_at(&game->board,
                                            monster->row, monster->col);
                origin->type = HQ_CELL_FLOOR;
                origin->occupant = -1;
                HqCell *target = hq_cell_at(&game->board,
                                            destination_row, destination_col);
                target->type = HQ_CELL_MONSTER;
                target->occupant = monster_index;
                monster->row = destination_row;
                monster->col = destination_col;

                if (game->terminal.animations && animation_budget != NULL &&
                    *animation_budget > 0) {
                    char column[32];
                    char caption[HQ_MESSAGE_SIZE];
                    hq_format_column(destination_col, column, sizeof(column));
                    set_message(caption, sizeof(caption),
                                "Zargon's monster advances to %s%d...",
                                column, destination_row + 1);
                    animate_board(game, caption);
                    (*animation_budget)--;
                }
            }
            moved = steps > 0;
            free(path);
        }
    }

    free(previous);
    free(queue);
    return moved;
}

static HqCombatReport monster_attack(HqGame *game, int monster_index,
                                     int hero_index, int *animation_budget) {
    HqHero *hero = &game->heroes[hero_index];
    if (game->terminal.animations && animation_budget != NULL &&
        *animation_budget > 0) {
        char caption[HQ_MESSAGE_SIZE];
        set_message(caption, sizeof(caption),
                    "A monster lunges at %s. The combat dice tumble...",
                    hq_hero_name(hero->kind));
        animate_board(game, caption);
        (*animation_budget)--;
    }
    int skulls = roll_skulls(2);
    int shields = roll_white_shields(2);
    int damage = skulls > shields ? skulls - shields : 0;
    hero->health -= damage;
    game->damage_taken += (unsigned)damage;
    bool died = hero->health <= 0;
    if (died) {
        hero->health = 0;
        hero->alive = false;
        HqCell *cell = hq_cell_at(&game->board, hero->row, hero->col);
        cell->type = HQ_CELL_FLOOR;
        cell->occupant = -1;
    }
    return (HqCombatReport) {
        .hero_attacking = false,
        .hero_index = hero_index,
        .monster_index = monster_index,
        .skulls = skulls,
        .shields = shields,
        .damage = damage,
        .defender_died = died
    };
}

size_t hq_zargon_turn(HqGame *game, HqCombatReport *reports,
                      size_t report_capacity, int *monsters_moved) {
    size_t attacks = 0;
    int moved = 0;
    int animation_budget = 24;
    for (size_t i = 0; i < game->monster_count; i++) {
        if (!game->monsters[i].alive || hq_all_heroes_dead(game)) {
            continue;
        }
        int hero_index = adjacent_hero(game, game->monsters[i].row,
                                       game->monsters[i].col);
        if (hero_index >= 0) {
            HqCombatReport report = monster_attack(game, (int)i, hero_index,
                                                    &animation_budget);
            if (attacks < report_capacity && reports != NULL) {
                reports[attacks] = report;
            }
            attacks++;
        } else if (move_monster_toward_hero(game, (int)i, &animation_budget)) {
            moved++;
        }
    }
    if (monsters_moved != NULL) {
        *monsters_moved = moved;
    }
    game->turns_survived++;
    return attacks;
}

void hq_format_combat_report(const HqGame *game, const HqCombatReport *report,
                             char *message, size_t message_size) {
    if (report == NULL || report->hero_index < 0 ||
        (size_t)report->hero_index >= game->hero_count) {
        set_message(message, message_size, "Combat resolved.");
        return;
    }
    const char *name = hq_hero_name(game->heroes[report->hero_index].kind);
    if (report->hero_attacking) {
        set_message(message, message_size,
                    "%s attacked with %d skull(s); the monster defended with %d "
                    "black shield(s) and lost %d body point(s).%s",
                    name, report->skulls, report->shields, report->damage,
                    report->defender_died ? " The monster was slain." : "");
    } else {
        set_message(message, message_size,
                    "%s was attacked with %d skull(s); defended with %d white "
                    "shield(s) and lost %d body point(s).%s",
                    name, report->skulls, report->shields, report->damage,
                    report->defender_died ? " The hero has fallen." : "");
    }
}

static void print_centered_help_line(FILE *out, const HqTerminal *terminal,
                                     const char *text, const char *style) {
    size_t length = strlen(text);
    if (terminal->interactive && length > terminal->columns) {
        hq_terminal_print_centered(out, terminal, text);
        return;
    }
    unsigned width = length > UINT_MAX ? UINT_MAX : (unsigned)length;
    print_padding(out, hq_terminal_center_padding(terminal, width));
    if (terminal->color && style != NULL) {
        fputs(style, out);
    }
    fputs(text, out);
    if (terminal->color && style != NULL) {
        fputs("\033[0m", out);
    }
    fputc('\n', out);
}

void hq_print_help(FILE *out, const HqTerminal *terminal) {
    static const char *command_lines[] = {
        "B>L3U2   Move Barbarian 3 left, then 2 up.",
        "D>A*E2   Dwarf attacks the monster in E2.",
        "M>E2     Create a monster on an empty E2, or destroy one there.",
        "X        End your turn and let Zargon play.",
        "Q        Quit the game after confirmation.",
        "H        Show this help."
    };
    static const char *rule_lines[] = {
        "Movement: Barbarian 8, Dwarf 6, Elf 12, Wizard 10 squares.",
        "Attacks: Barbarian orthogonally adjacent; Dwarf any adjacent;",
        "Elf non-adjacent in a clear row/column; Wizard anywhere",
        "in the same row/column, even through obstacles.",
        "Each living hero may move once and attack once per turn, in any order.",
        "Commands are case-insensitive. The status panel shows remaining actions."
    };

    fputc('\n', out);
    print_centered_help_line(out, terminal, "HEROQUEST COMMANDS", "\033[1;36m");
    fputc('\n', out);
    for (size_t i = 0; i < sizeof(command_lines) / sizeof(command_lines[0]); i++) {
        print_centered_help_line(out, terminal, command_lines[i], "\033[1;35m");
    }
    fputc('\n', out);
    for (size_t i = 0; i < sizeof(rule_lines) / sizeof(rule_lines[0]); i++) {
        print_centered_help_line(out, terminal, rule_lines[i], NULL);
    }
    fputc('\n', out);
}
