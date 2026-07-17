#include "heroquest.h"

#include <ctype.h>
#include <limits.h>
#include <stdio.h>
#include <string.h>

static void set_error(HqCommand *command, const char *message) {
    command->type = HQ_COMMAND_INVALID;
    snprintf(command->error, sizeof(command->error), "%s", message);
}

static const char *skip_spaces(const char *text) {
    while (*text != '\0' && isspace((unsigned char)*text)) {
        text++;
    }
    return text;
}

static bool only_trailing_spaces(const char *text) {
    return *skip_spaces(text) == '\0';
}

char hq_hero_symbol(HqHeroClass kind) {
    static const char symbols[HQ_HERO_CLASS_COUNT] = {'B', 'D', 'E', 'W'};
    if (kind < HQ_BARBARIAN || kind > HQ_WIZARD) {
        return '?';
    }
    return symbols[kind];
}

const char *hq_hero_name(HqHeroClass kind) {
    static const char *names[HQ_HERO_CLASS_COUNT] = {
        "Barbarian", "Dwarf", "Elf", "Wizard"
    };
    if (kind < HQ_BARBARIAN || kind > HQ_WIZARD) {
        return "Unknown hero";
    }
    return names[kind];
}

int hq_hero_starting_health(HqHeroClass kind) {
    static const int health[HQ_HERO_CLASS_COUNT] = {8, 7, 6, 4};
    if (kind < HQ_BARBARIAN || kind > HQ_WIZARD) {
        return 0;
    }
    return health[kind];
}

int hq_hero_move_limit(HqHeroClass kind) {
    static const int movement[HQ_HERO_CLASS_COUNT] = {8, 6, 12, 10};
    if (kind < HQ_BARBARIAN || kind > HQ_WIZARD) {
        return 0;
    }
    return movement[kind];
}

bool hq_hero_from_symbol(char symbol, HqHeroClass *kind) {
    switch (toupper((unsigned char)symbol)) {
        case 'B':
            *kind = HQ_BARBARIAN;
            return true;
        case 'D':
            *kind = HQ_DWARF;
            return true;
        case 'E':
            *kind = HQ_ELF;
            return true;
        case 'W':
            *kind = HQ_WIZARD;
            return true;
        default:
            return false;
    }
}

bool hq_parse_coordinate(const char *text, int *row, int *col, const char **end) {
    long column = 0;
    long row_number = 0;
    const char *cursor = text;
    bool has_column = false;
    bool has_row = false;

    while (isalpha((unsigned char)*cursor)) {
        int digit = toupper((unsigned char)*cursor) - 'A' + 1;
        if (digit < 1 || digit > 26 || column > (INT_MAX - digit) / 26) {
            return false;
        }
        column = column * 26 + digit;
        cursor++;
        has_column = true;
    }

    while (isdigit((unsigned char)*cursor)) {
        int digit = *cursor - '0';
        if (row_number > (INT_MAX - digit) / 10) {
            return false;
        }
        row_number = row_number * 10 + digit;
        cursor++;
        has_row = true;
    }

    if (!has_column || !has_row || row_number < 1) {
        return false;
    }

    *row = (int)row_number - 1;
    *col = (int)column - 1;
    if (end != NULL) {
        *end = cursor;
    }
    return true;
}

void hq_format_column(int col, char *buffer, size_t size) {
    char reversed[32];
    size_t length = 0;
    unsigned value;

    if (buffer == NULL || size == 0) {
        return;
    }
    if (col < 0) {
        snprintf(buffer, size, "?");
        return;
    }

    value = (unsigned)col + 1U;
    while (value > 0U && length < sizeof(reversed)) {
        unsigned remainder = (value - 1U) % 26U;
        reversed[length++] = (char)('A' + remainder);
        value = (value - 1U) / 26U;
    }

    size_t output_length = length < size - 1U ? length : size - 1U;
    for (size_t i = 0; i < output_length; i++) {
        buffer[i] = reversed[length - i - 1U];
    }
    buffer[output_length] = '\0';
}

bool hq_parse_command(const char *line, HqCommand *command) {
    const char *cursor;
    HqHeroClass hero;

    if (command == NULL) {
        return false;
    }
    memset(command, 0, sizeof(*command));
    command->type = HQ_COMMAND_INVALID;

    if (line == NULL) {
        set_error(command, "No command was provided.");
        return false;
    }

    cursor = skip_spaces(line);
    if (*cursor == '\0') {
        set_error(command, "Enter a command, X to end the turn, or Q to quit.");
        return false;
    }

    char first = (char)toupper((unsigned char)*cursor);
    if ((first == 'X' || first == 'Q' || first == 'H' || first == '?') &&
        only_trailing_spaces(cursor + 1)) {
        if (first == 'X') {
            command->type = HQ_COMMAND_END_TURN;
        } else if (first == 'Q') {
            command->type = HQ_COMMAND_QUIT;
        } else {
            command->type = HQ_COMMAND_HELP;
        }
        return true;
    }

    if (first == 'M') {
        const char *coordinate_end = NULL;
        cursor++;
        if (*cursor != '>') {
            set_error(command, "Monster command format: M>Cell (example: M>E2).");
            return false;
        }
        cursor++;
        if (!hq_parse_coordinate(cursor, &command->target_row,
                                 &command->target_col, &coordinate_end) ||
            !only_trailing_spaces(coordinate_end)) {
            set_error(command, "Monster command needs a valid cell, such as M>E2.");
            return false;
        }
        command->type = HQ_COMMAND_TOGGLE_MONSTER;
        return true;
    }

    if (!hq_hero_from_symbol(first, &hero)) {
        set_error(command, "Commands must begin with B, D, E, W, M, X, Q, or H.");
        return false;
    }
    command->hero = hero;
    cursor++;
    if (*cursor != '>') {
        set_error(command, "Hero commands need the '>' symbol.");
        return false;
    }
    cursor++;

    if (toupper((unsigned char)*cursor) == 'A') {
        const char *coordinate_end = NULL;
        cursor++;
        if (*cursor != '*') {
            set_error(command, "Attack format: Hero>A*Cell (example: D>A*E2).");
            return false;
        }
        cursor++;
        if (!hq_parse_coordinate(cursor, &command->target_row,
                                 &command->target_col, &coordinate_end) ||
            !only_trailing_spaces(coordinate_end)) {
            set_error(command, "Attack command needs a valid target cell.");
            return false;
        }
        command->type = HQ_COMMAND_ATTACK;
        return true;
    }

    command->type = HQ_COMMAND_MOVE;
    while (*cursor != '\0' && !isspace((unsigned char)*cursor)) {
        long distance = 0;
        char direction = (char)toupper((unsigned char)*cursor);
        if (direction != 'U' && direction != 'D' &&
            direction != 'L' && direction != 'R') {
            set_error(command, "Movement uses U, D, L, or R followed by a distance.");
            return false;
        }
        cursor++;
        if (!isdigit((unsigned char)*cursor)) {
            set_error(command, "Every movement direction must be followed by a number.");
            return false;
        }
        while (isdigit((unsigned char)*cursor)) {
            int digit = *cursor - '0';
            if (distance > (INT_MAX - digit) / 10) {
                set_error(command, "Movement distance is too large.");
                return false;
            }
            distance = distance * 10 + digit;
            cursor++;
        }
        if (distance < 1) {
            set_error(command, "Movement distances must be at least one square.");
            return false;
        }
        if (command->segment_count >= HQ_MAX_MOVE_SEGMENTS) {
            set_error(command, "That command contains too many movement segments.");
            return false;
        }
        command->segments[command->segment_count].direction = direction;
        command->segments[command->segment_count].distance = (int)distance;
        command->segment_count++;
    }

    if (command->segment_count == 0 || !only_trailing_spaces(cursor)) {
        set_error(command, "Movement format: Hero>DirectionDistance (example: B>L3U2).");
        return false;
    }
    return true;
}
