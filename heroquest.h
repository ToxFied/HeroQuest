#ifndef HEROQUEST_H
#define HEROQUEST_H

#include <stdbool.h>
#include <stddef.h>
#include <stdio.h>

#include "terminal.h"

#define HQ_HERO_CLASS_COUNT 4
#define HQ_MAX_MOVE_SEGMENTS 32
#define HQ_MAX_HERO_MOVEMENT 12
#define HQ_MESSAGE_SIZE 256
#define HQ_MONSTER_MOVE_LIMIT 10

typedef enum {
    HQ_CELL_FLOOR,
    HQ_CELL_WALL,
    HQ_CELL_FURNITURE,
    HQ_CELL_HERO,
    HQ_CELL_MONSTER
} HqCellType;

typedef enum {
    HQ_BARBARIAN,
    HQ_DWARF,
    HQ_ELF,
    HQ_WIZARD
} HqHeroClass;

typedef enum {
    HQ_EASY = 1,
    HQ_MEDIUM = 2,
    HQ_IMPOSSIBLE = 3
} HqDifficulty;

typedef struct {
    HqCellType type;
    int occupant;
} HqCell;

typedef struct {
    int top;
    int left;
    int bottom;
    int right;
} HqRoom;

typedef struct {
    int rows;
    int cols;
    HqCell *cells;
    HqRoom *rooms;
    size_t room_count;
} HqBoard;

typedef struct {
    HqHeroClass kind;
    int health;
    int max_health;
    int move_limit;
    int row;
    int col;
    bool alive;
    bool moved;
    bool attacked;
} HqHero;

typedef struct {
    int health;
    int row;
    int col;
    bool alive;
} HqMonster;

typedef struct {
    HqBoard board;
    HqHero heroes[HQ_HERO_CLASS_COUNT];
    size_t hero_count;
    HqMonster *monsters;
    size_t monster_count;
    size_t monster_capacity;
    HqDifficulty difficulty;
    unsigned level;
    unsigned seed;
    HqTerminal terminal;
    unsigned turns_survived;
    unsigned monsters_defeated;
    unsigned damage_dealt;
    unsigned damage_taken;
    unsigned animation_phase;
} HqGame;

typedef struct {
    char direction;
    int distance;
} HqMoveSegment;

typedef enum {
    HQ_COMMAND_INVALID,
    HQ_COMMAND_MOVE,
    HQ_COMMAND_ATTACK,
    HQ_COMMAND_TOGGLE_MONSTER,
    HQ_COMMAND_END_TURN,
    HQ_COMMAND_QUIT,
    HQ_COMMAND_HELP
} HqCommandType;

typedef struct {
    HqCommandType type;
    HqHeroClass hero;
    HqMoveSegment segments[HQ_MAX_MOVE_SEGMENTS];
    size_t segment_count;
    int target_row;
    int target_col;
    char error[HQ_MESSAGE_SIZE];
} HqCommand;

typedef struct {
    bool hero_attacking;
    int hero_index;
    int monster_index;
    int skulls;
    int shields;
    int damage;
    bool defender_died;
} HqCombatReport;

typedef enum {
    HQ_ACTION_INVALID,
    HQ_ACTION_APPLIED
} HqActionResult;

char hq_hero_symbol(HqHeroClass kind);
const char *hq_hero_name(HqHeroClass kind);
int hq_hero_starting_health(HqHeroClass kind);
int hq_hero_move_limit(HqHeroClass kind);
bool hq_hero_from_symbol(char symbol, HqHeroClass *kind);

bool hq_parse_command(const char *line, HqCommand *command);
bool hq_parse_coordinate(const char *text, int *row, int *col, const char **end);
void hq_format_column(int col, char *buffer, size_t size);

bool hq_game_init(HqGame *game, HqDifficulty difficulty,
                  const HqHeroClass *heroes, size_t hero_count,
                  unsigned seed, const HqTerminal *terminal);
void hq_game_destroy(HqGame *game);
bool hq_generate_level(HqGame *game);
void hq_reset_hero_actions(HqGame *game);
bool hq_all_hero_actions_complete(const HqGame *game);
bool hq_all_heroes_dead(const HqGame *game);
size_t hq_living_monster_count(const HqGame *game);

const HqCell *hq_cell_at_const(const HqBoard *board, int row, int col);
HqCell *hq_cell_at(HqBoard *board, int row, int col);
bool hq_in_bounds(const HqBoard *board, int row, int col);
void hq_print_board(const HqGame *game, FILE *out);
const char *hq_difficulty_name(HqDifficulty difficulty);

bool hq_can_hero_attack(const HqGame *game, int hero_index, int monster_index,
                        char *message, size_t message_size);
HqActionResult hq_apply_command(HqGame *game, const HqCommand *command,
                                char *message, size_t message_size,
                                HqCombatReport *report);
size_t hq_zargon_turn(HqGame *game, HqCombatReport *reports,
                      size_t report_capacity, int *monsters_moved);
void hq_format_combat_report(const HqGame *game, const HqCombatReport *report,
                             char *message, size_t message_size);

void hq_print_help(FILE *out, const HqTerminal *terminal);

#endif
