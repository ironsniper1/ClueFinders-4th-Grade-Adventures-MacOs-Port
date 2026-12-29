# CF4 engine. Targets:
#   make headless   - test build: virtual clock, scripted input, PNG frames (Linux / WSL / macOS)
#   make win        - build/win/CF4.exe for Windows (cross-compiled with mingw-w64)
#   make mac        - build/mac/CF4.app for macOS (on a Mac, with Apple's command line tools)
#   make mac-package GAME=<folder>  - an app with the game's files and icon inside, and a .zip of it
#   make clean
CC ?= gcc
CFLAGS ?= -std=c99 -D_DEFAULT_SOURCE -O2 -g -Wall -Wextra -Wno-unused-parameter
CORE = src/common.c src/rsc.c src/aseq.c src/png.c src/mps.c src/obj.c src/trinket.c src/anim.c \
       src/sound.c src/font.c src/text.c src/action.c src/ports.c src/player.c src/smacker.c src/movie.c src/multi.c src/character.c src/laptrap.c src/cmds.c src/cursor.c src/puzzle.c src/backpack.c src/map.c src/pento.c src/trigger.c src/dialog.c src/main.c

headless: build/cf4-headless

build/cf4-headless: $(CORE) src/plat_headless.c src/*.h
	@mkdir -p build
	$(CC) $(CFLAGS) -rdynamic -o $@ $(CORE) src/plat_headless.c -lm

# ---------------- Windows (x64, Windows 7 and later; mingw-w64: apt install gcc-mingw-w64-x86-64) ----------------
WIN_CC = x86_64-w64-mingw32-gcc
WIN_RC = x86_64-w64-mingw32-windres
WIN_STRIP = x86_64-w64-mingw32-strip
WIN_CFLAGS = -std=c99 -O2 -Wall -Wextra -Wno-unused-parameter -Wno-cast-function-type -D_WIN32_WINNT=0x0601
WIN_LIBS = -mwindows -static -lgdi32 -lwinmm -lole32 -lshell32 -luser32

win: build/win/CF4.exe

build/win/cf4_res.o: src/cf4.rc src/cf4.manifest
	@mkdir -p build/win
	$(WIN_RC) -O coff -i src/cf4.rc -o $@

build/win/CF4.exe: $(CORE) src/plat_win.c src/*.h build/win/cf4_res.o
	@mkdir -p build/win
	$(WIN_CC) $(WIN_CFLAGS) -o $@ $(CORE) src/plat_win.c build/win/cf4_res.o $(WIN_LIBS)
	$(WIN_STRIP) $@

# ---------------- macOS (10.13 and later, Intel and Apple silicon; xcode-select --install) ----------------
MAC_CC = clang
MAC_ARCHS = -arch x86_64 -arch arm64
MAC_CFLAGS = -std=c99 -D_DEFAULT_SOURCE -O2 -Wall -Wextra -Wno-unused-parameter -mmacosx-version-min=10.13
# Hardened runtime with no audio-input entitlement: the game only plays sound, but on some Macs (with BlackHole or
# another device that is both an input and an output) opening the sound system makes macOS ask for the microphone.
MAC_SIGN = codesign --force --options runtime --sign -
MAC_LIBS = -framework Cocoa -framework QuartzCore -framework AudioToolbox

mac: build/mac/CF4.app/Contents/MacOS/CF4

MAC_OBJS = $(CORE:src/%.c=build/mac/obj/%.o) build/mac/obj/plat_mac.o

build/mac/obj/%.o: src/%.c src/*.h
	@mkdir -p build/mac/obj
	$(MAC_CC) $(MAC_CFLAGS) $(MAC_ARCHS) -c -o $@ $<

build/mac/obj/%.o: src/%.m src/*.h
	@mkdir -p build/mac/obj
	$(MAC_CC) $(MAC_CFLAGS) $(MAC_ARCHS) -fobjc-arc -c -o $@ $<

build/mac/CF4.app/Contents/MacOS/CF4: $(MAC_OBJS) src/Info.plist
	@mkdir -p build/mac/CF4.app/Contents/MacOS
	$(MAC_CC) $(MAC_CFLAGS) $(MAC_ARCHS) -fobjc-arc -o $@ $(MAC_OBJS) $(MAC_LIBS)
	cp src/Info.plist build/mac/CF4.app/Contents/Info.plist
	$(MAC_SIGN) build/mac/CF4.app

# A self-contained app for your own Macs: GAME is a full copy of the CD. It holds the game's files: don't publish it.
PKG_NAME = ClueFinders 4th Grade Adventures
PKG = build/mac/$(PKG_NAME).app

mac-package: mac
	@test -f "$(GAME)/scripts/PLOC2.MPS" && test -d "$(GAME)/RSC" && test -f "$(GAME)/4THADV.ICO" || \
	  { echo 'Use: make mac-package GAME="/path/to/a full copy of the CD"'; exit 1; }
	rm -rf "$(PKG)" "$(PKG).zip" build/mac/icon.iconset
	ditto build/mac/CF4.app "$(PKG)"
	mkdir -p "$(PKG)/Contents/Resources"
	ditto --norsrc --noextattr --noacl "$(GAME)/RSC" "$(PKG)/Contents/Resources/RSC"
	ditto --norsrc --noextattr --noacl "$(GAME)/scripts" "$(PKG)/Contents/Resources/scripts"
	chmod -R u+w,go+rX "$(PKG)"
	$(MAC_CC) -fobjc-arc -O1 -o build/mac/mkicon tools/mkicon.m -framework Cocoa
	build/mac/mkicon "$(GAME)/4THADV.ICO" build/mac/icon.iconset
	iconutil -c icns -o "$(PKG)/Contents/Resources/AppIcon.icns" build/mac/icon.iconset
	plutil -insert CFBundleIconFile -string AppIcon "$(PKG)/Contents/Info.plist"
	plutil -insert CFBundleDisplayName -string "$(PKG_NAME)" "$(PKG)/Contents/Info.plist"
	plutil -replace CFBundleName -string "ClueFinders 4" "$(PKG)/Contents/Info.plist"
	$(MAC_SIGN) "$(PKG)"
	ditto -c -k --norsrc --keepParent "$(PKG)" "$(PKG).zip"

.PHONY: headless win mac mac-package clean

clean:
	rm -rf build
