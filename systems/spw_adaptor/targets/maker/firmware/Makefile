TARGET   := spw_adaptor
BUILD    := build
SRC_DIR  := src

SRCS := \
	$(SRC_DIR)/startup.c \
	$(SRC_DIR)/main.c \
	$(SRC_DIR)/uart.c \
	$(SRC_DIR)/util.c \
	$(SRC_DIR)/spw.c \
	$(SRC_DIR)/console.c \
	$(SRC_DIR)/mac.c \
	$(SRC_DIR)/net.c \
	$(SRC_DIR)/time.c \
	$(SRC_DIR)/dsn.c \
	$(SRC_DIR)/dhcp.c

OBJS := $(SRCS:$(SRC_DIR)/%.c=$(BUILD)/%.o)

CC      := arm-none-eabi-gcc
OBJCOPY := arm-none-eabi-objcopy
SIZE    := arm-none-eabi-size

CFLAGS := -mcpu=cortex-m3 -mthumb -Os -ffunction-sections -fdata-sections \
	-Wall -Wextra -std=c11 -ffreestanding -I$(SRC_DIR)
LDFLAGS := -T linker.ld -nostartfiles -Wl,--gc-sections

.PHONY: all clean

all: $(BUILD)/$(TARGET).elf $(BUILD)/$(TARGET).hex $(BUILD)/$(TARGET).bin
	$(SIZE) $(BUILD)/$(TARGET).elf

$(BUILD):
	mkdir -p $(BUILD)

$(BUILD)/%.o: $(SRC_DIR)/%.c | $(BUILD)
	$(CC) $(CFLAGS) -c $< -o $@

$(BUILD)/$(TARGET).elf: $(OBJS) linker.ld
	$(CC) $(CFLAGS) $(OBJS) $(LDFLAGS) -o $@

$(BUILD)/$(TARGET).hex: $(BUILD)/$(TARGET).elf
	$(OBJCOPY) -O ihex $< $@

$(BUILD)/$(TARGET).bin: $(BUILD)/$(TARGET).elf
	$(OBJCOPY) -O binary $< $@

clean:
	rm -rf $(BUILD)
