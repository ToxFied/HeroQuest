#ifndef HEROQUEST_TERMINAL_H
#define HEROQUEST_TERMINAL_H

#include <stdbool.h>
#include <stdio.h>

typedef struct {
    bool interactive;
    bool ansi;
    bool color;
    bool animations;
    unsigned animation_delay_ms;
    unsigned columns;
    unsigned rows;
} HqTerminal;

void hq_terminal_init(HqTerminal *terminal, bool disable_color,
                      bool disable_animations, unsigned animation_delay_ms);
void hq_terminal_refresh_size(HqTerminal *terminal);
void hq_terminal_clear(HqTerminal *terminal);
void hq_terminal_sleep(unsigned milliseconds);
unsigned hq_terminal_center_padding(const HqTerminal *terminal,
                                    unsigned content_width);
void hq_terminal_print_centered(FILE *out, const HqTerminal *terminal,
                                const char *text);

#endif
