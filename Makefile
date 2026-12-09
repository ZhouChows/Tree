CC ?= gcc
NASM ?= nasm
BUILD_DIR := build
TARGET := $(BUILD_DIR)/Tree

.PHONY: all clean test
all: $(TARGET)

$(BUILD_DIR):
	mkdir -p $@

$(BUILD_DIR)/interpreter.o: src/interpreter.tree | $(BUILD_DIR)
	mkdir -p $(BUILD_DIR)
	$(NASM) -f elf64 $< -o $@

$(TARGET): $(BUILD_DIR)/interpreter.o
	$(CC) -no-pie -o $@ $<

clean:
	rm -rf $(BUILD_DIR)

test: $(TARGET)
	bash tests/test.sh $(TARGET)
