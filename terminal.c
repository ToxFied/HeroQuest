#ifndef _WIN32
#define _POSIX_C_SOURCE 200809L
#endif

#include "terminal.h"

#include <errno.h>
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifdef _WIN32
#include <io.h>
#include <windows.h>
#else
#include <sys/ioctl.h>
#include <time.h>
#include <unistd.h>
#endif

static bool output_is_interactive(void) {
#ifdef _WIN32
    return _isatty(_fileno(stdout)) != 0;
#else
    return isatty(STDOUT_FILENO) != 0;
#endif
}

#ifdef _WIN32
static bool enable_windows_ansi(void) {
    HANDLE output = GetStdHandle(STD_OUTPUT_HANDLE);
    DWORD mode = 0;
    if (output == INVALID_HANDLE_VALUE || !GetConsoleMode(output, &mode)) {
        return false;
    }
    return SetConsoleMode(output, mode | ENABLE_VIRTUAL_TERMINAL_PROCESSING) != 0;
}
#endif

void hq_terminal_init(HqTerminal *terminal, bool disable_color,
                      bool disable_animations, unsigned animation_delay_ms) {
    const char *term_name = getenv("TERM");
    bool dumb_terminal = term_name != NULL && strcmp(term_name, "dumb") == 0;
    terminal->interactive = output_is_interactive();
#ifdef _WIN32
    terminal->ansi = terminal->interactive && enable_windows_ansi();
#else
    terminal->ansi = terminal->interactive && !dumb_terminal;
#endif
    terminal->color = terminal->ansi && !disable_color && getenv("NO_COLOR") == NULL;
    terminal->animations = terminal->interactive && !disable_animations &&
                           getenv("NO_ANIMATION") == NULL;
    terminal->animation_delay_ms = animation_delay_ms;
    terminal->columns = 80;
    terminal->rows = 24;
    hq_terminal_refresh_size(terminal);
}

static unsigned environment_dimension(const char *name, unsigned fallback) {
    const char *value = getenv(name);
    if (value == NULL || *value == '\0') {
        return fallback;
    }
    char *end = NULL;
    errno = 0;
    unsigned long parsed = strtoul(value, &end, 10);
    if (errno == ERANGE || end == value || *end != '\0' ||
        parsed == 0 || parsed > UINT_MAX) {
        return fallback;
    }
    return (unsigned)parsed;
}

void hq_terminal_refresh_size(HqTerminal *terminal) {
    if (terminal == NULL) {
        return;
    }
    unsigned columns = environment_dimension("COLUMNS", 80);
    unsigned rows = environment_dimension("LINES", 24);

    if (terminal->interactive) {
#ifdef _WIN32
        HANDLE output = GetStdHandle(STD_OUTPUT_HANDLE);
        CONSOLE_SCREEN_BUFFER_INFO info;
        if (output != INVALID_HANDLE_VALUE && GetConsoleScreenBufferInfo(output, &info)) {
            int detected_columns = info.srWindow.Right - info.srWindow.Left + 1;
            int detected_rows = info.srWindow.Bottom - info.srWindow.Top + 1;
            if (detected_columns > 0) {
                columns = (unsigned)detected_columns;
            }
            if (detected_rows > 0) {
                rows = (unsigned)detected_rows;
            }
        }
#else
        struct winsize size;
        if (ioctl(STDOUT_FILENO, TIOCGWINSZ, &size) == 0) {
            if (size.ws_col > 0) {
                columns = size.ws_col;
            }
            if (size.ws_row > 0) {
                rows = size.ws_row;
            }
        }
#endif
    }
    terminal->columns = columns;
    terminal->rows = rows;
}

void hq_terminal_clear(HqTerminal *terminal) {
    if (terminal == NULL || !terminal->interactive) {
        return;
    }
    hq_terminal_refresh_size(terminal);
    if (terminal->ansi) {
        fputs("\033[2J\033[H", stdout);
        fflush(stdout);
        return;
    }

#ifdef _WIN32
    HANDLE output = GetStdHandle(STD_OUTPUT_HANDLE);
    CONSOLE_SCREEN_BUFFER_INFO info;
    DWORD written;
    COORD origin = {0, 0};
    if (output != INVALID_HANDLE_VALUE && GetConsoleScreenBufferInfo(output, &info)) {
        DWORD size = (DWORD)info.dwSize.X * (DWORD)info.dwSize.Y;
        FillConsoleOutputCharacterA(output, ' ', size, origin, &written);
        FillConsoleOutputAttribute(output, info.wAttributes, size, origin, &written);
        SetConsoleCursorPosition(output, origin);
    }
#endif
}

unsigned hq_terminal_center_padding(const HqTerminal *terminal,
                                    unsigned content_width) {
    if (terminal == NULL || !terminal->interactive ||
        terminal->columns <= content_width) {
        return 0;
    }
    return (terminal->columns - content_width) / 2U;
}

static void print_spaces(FILE *out, unsigned count) {
    for (unsigned i = 0; i < count; i++) {
        fputc(' ', out);
    }
}

static void print_centered_segment(FILE *out, const HqTerminal *terminal,
                                   const char *text, size_t length) {
    unsigned width = length > UINT_MAX ? UINT_MAX : (unsigned)length;
    print_spaces(out, hq_terminal_center_padding(terminal, width));
    fwrite(text, 1, length, out);
    fputc('\n', out);
}

void hq_terminal_print_centered(FILE *out, const HqTerminal *terminal,
                                const char *text) {
    if (out == NULL || text == NULL) {
        return;
    }

    size_t length = strlen(text);
    if (terminal == NULL || !terminal->interactive || terminal->columns == 0U ||
        length <= terminal->columns) {
        print_centered_segment(out, terminal, text, length);
        return;
    }

    const char *cursor = text;
    while (*cursor != '\0') {
        while (*cursor == ' ') {
            cursor++;
        }
        size_t remaining = strlen(cursor);
        if (remaining == 0U) {
            break;
        }

        size_t take = remaining < terminal->columns
                      ? remaining : terminal->columns;
        if (take < remaining) {
            size_t word_break = take;
            while (word_break > 0U && cursor[word_break] != ' ') {
                word_break--;
            }
            if (word_break > 0U) {
                take = word_break;
            }
        }
        while (take > 0U && cursor[take - 1U] == ' ') {
            take--;
        }
        if (take == 0U) {
            cursor++;
            continue;
        }
        print_centered_segment(out, terminal, cursor, take);
        cursor += take;
    }
}

void hq_terminal_sleep(unsigned milliseconds) {
    if (milliseconds == 0) {
        return;
    }
#ifdef _WIN32
    Sleep(milliseconds);
#else
    struct timespec request = {
        .tv_sec = (time_t)(milliseconds / 1000U),
        .tv_nsec = (long)(milliseconds % 1000U) * 1000000L
    };
    while (nanosleep(&request, &request) != 0 && errno == EINTR) {
    }
#endif
}
