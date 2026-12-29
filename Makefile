# Сборка шахмат для Nintendo Switch (devkitPro + SDL2). Результат: chess.nro
.SUFFIXES:

ifeq ($(strip $(DEVKITPRO)),)
$(error Переменная DEVKITPRO не задана. Используйте docker-образ devkitpro/devkita64)
endif

TARGET      := chess
APP_TITLE   := Chess
APP_AUTHOR  := Player
APP_VERSION := 0.1.0
ICON        := icon.jpg
ROMFS       := romfs

PORTLIBS := $(DEVKITPRO)/portlibs/switch
LIBNX    := $(DEVKITPRO)/libnx
CXX      := $(DEVKITPRO)/devkitA64/bin/aarch64-none-elf-g++
NACPTOOL := $(DEVKITPRO)/tools/bin/nacptool
ELF2NRO  := $(DEVKITPRO)/tools/bin/elf2nro

PKGCONF := $(firstword $(wildcard $(PORTLIBS)/bin/aarch64-none-elf-pkg-config) pkg-config)
export PKG_CONFIG_PATH   := $(PORTLIBS)/lib/pkgconfig
export PKG_CONFIG_LIBDIR := $(PORTLIBS)/lib/pkgconfig

SDL_CFLAGS := $(shell $(PKGCONF) --cflags sdl2 SDL2_ttf 2>/dev/null)
SDL_LIBS   := $(shell $(PKGCONF) --libs --static sdl2 SDL2_ttf 2>/dev/null)
ifeq ($(strip $(SDL_LIBS)),)
$(warning pkg-config не сработал, используется запасной список библиотек)
SDL_CFLAGS := -I$(PORTLIBS)/include -I$(PORTLIBS)/include/SDL2
SDL_LIBS   := -L$(PORTLIBS)/lib -lSDL2_ttf -lfreetype -lbz2 -lpng16 -lz -lSDL2 -lEGL -lglapi -ldrm_nouveau -lm
endif

ARCH     := -march=armv8-a+crc+crypto -mtune=cortex-a57 -mtp=soft -fPIE
CXXFLAGS := -g -O2 -Wall -ffunction-sections $(ARCH) -D__SWITCH__ -std=gnu++17 -fno-rtti -fno-exceptions \
            -I$(LIBNX)/include -I$(PORTLIBS)/include $(SDL_CFLAGS)
LDFLAGS  := -specs=$(LIBNX)/switch.specs -g $(ARCH) -Wl,-Map,build/$(TARGET).map -L$(LIBNX)/lib -L$(PORTLIBS)/lib

SRCS := $(wildcard source/*.cpp)
OBJS := $(patsubst source/%.cpp,build/%.o,$(SRCS))

all: $(TARGET).nro

build:
	mkdir -p build

build/%.o: source/%.cpp | build
	$(CXX) $(CXXFLAGS) -MMD -MP -c $< -o $@

$(TARGET).elf: $(OBJS)
	$(CXX) $(LDFLAGS) $(OBJS) $(SDL_LIBS) -lnx -o $@

$(TARGET).nacp:
	$(NACPTOOL) --create "$(APP_TITLE)" "$(APP_AUTHOR)" "$(APP_VERSION)" $@

$(TARGET).nro: $(TARGET).elf $(TARGET).nacp $(ICON)
	$(ELF2NRO) $(TARGET).elf $@ --icon=$(ICON) --nacp=$(TARGET).nacp --romfsdir=$(ROMFS)

clean:
	rm -rf build $(TARGET).elf $(TARGET).nacp $(TARGET).nro

-include $(OBJS:.o=.d)
.PHONY: all clean
