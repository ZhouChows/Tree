CC ?= gcc
NASM ?= nasm
BUILD_DIR := build
TARGET := $(BUILD_DIR)/d-base

.PHONY: all clean test
all: $(TARGET)

$(BUILD_DIR):
	mkdir -p $@

$(BUILD_DIR)/main.o: src/main.d | $(BUILD_DIR)
	mkdir -p $(BUILD_DIR)
	$(NASM) -f elf64 $< -o $@

$(TARGET): $(BUILD_DIR)/main.o
	$(CC) -no-pie -o $@ $<

clean:
	rm -rf $(BUILD_DIR)

test: $(TARGET)
	$(TARGET)
