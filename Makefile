CC ?= cc
CPPFLAGS ?=
CFLAGS ?= -std=c17 -O2 -Wall -Wextra -Wpedantic -Wconversion -Wshadow -Wformat=2
LDFLAGS ?=
LDLIBS ?=

PROGRAM := heroquest
SOURCES := HeroQuest.c engine.c parser.c terminal.c
HEADERS := heroquest.h terminal.h
TEST_PROGRAM := heroquest_tests
TEST_SOURCES := tests.c engine.c parser.c terminal.c

.PHONY: all run test sanitize clean

all: $(PROGRAM)

$(PROGRAM): $(SOURCES) $(HEADERS)
	$(CC) $(CPPFLAGS) $(CFLAGS) $(LDFLAGS) -o $@ $(SOURCES) $(LDLIBS)

$(TEST_PROGRAM): $(TEST_SOURCES) $(HEADERS)
	$(CC) $(CPPFLAGS) -DHQ_TESTS $(CFLAGS) $(LDFLAGS) -o $@ $(TEST_SOURCES) $(LDLIBS)

run: $(PROGRAM)
	./$(PROGRAM)

test: $(TEST_PROGRAM)
	./$(TEST_PROGRAM)

sanitize:
	$(CC) $(CPPFLAGS) -DHQ_TESTS -std=c17 -O1 -g -Wall -Wextra -Wpedantic \
		-Wconversion -Wshadow -Wformat=2 -fsanitize=undefined \
		-fno-omit-frame-pointer -o $(TEST_PROGRAM)_san $(TEST_SOURCES) $(LDLIBS)
	./$(TEST_PROGRAM)_san

clean:
	rm -f $(PROGRAM) $(TEST_PROGRAM) $(TEST_PROGRAM)_san
