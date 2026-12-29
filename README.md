# ClueFinders 4th Grade Adventures: Engine Rebuild

An unofficial, from-scratch engine that runs **The ClueFinders 4th Grade Adventures** natively on modern Windows and macOS.

The original game was built on a scripting engine of its own. This project reimplements that engine in portable
C99: it reads the scripts, art, sound and movies from **your own copy of the game CD** and plays them. The original
program (`4THADV32.EXE`) is neither used nor needed.

- One 64-bit `CF4.exe`, aimed at Windows 7 to 11. No installer, no extra DLLs, no compatibility mode.
- A universal `CF4.app` for macOS 10.13 and later, on Intel and Apple silicon.
- Sharp scaling in a resizable window or borderless full screen, always 4:3.
- Movies, speech with lip sync, music, puzzles, practice mode, saved players.
- A headless build for Linux / WSL / macOS that plays the game from a script and saves screenshots, for testing.
- No third-party libraries: only the C library and the system's own DLLs or frameworks.

> **You need the original game.** This repository holds source code only. It has none of the game's scripts, art,
> sound, movies or programs, and it does nothing useful without them.

## Contents

1. [Getting the game running](#getting-the-game-running)
2. [Controls](#controls)
3. [Command-line options](#command-line-options)
4. [Saved players, settings and log](#saved-players-settings-and-log)
5. [Building](#building)
6. [How it works](#how-it-works)
7. [Source guide](#source-guide)
8. [Testing with the headless build](#testing-with-the-headless-build)
9. [What works, and known differences](#what-works-and-known-differences)
10. [Troubleshooting](#troubleshooting)
11. [Contributing](#contributing)
12. [Legal](#legal)

## Getting the game running

1. [Build `CF4.exe`](#building).
2. Give it the game's files, in one of these ways:
   - **Copy of the CD (recommended):** copy the CD's contents, or just its `RSC` and `scripts` folders, to a folder on
     your PC and put `CF4.exe` in that folder.
   - **CD or mounted image:** put the CD in the drive (or mount your disc image) and run `CF4.exe` from anywhere.
3. Run `CF4.exe`.

A folder set up the first way looks like this:

```
ClueFinders4\
├── CF4.exe
├── 4THADV.ICO        optional: used as the window icon
├── RSC\              art, sound, fonts, palettes (.RSC) and movies (.SMK)
└── scripts\          compiled game scripts (.MPS), including STARTUP.MPS
```

### On a Mac

[Build `CF4.app`](#on-a-mac-1), put it in a folder with the CD's `RSC` and `scripts` folders, and open it. Or open it
from anywhere with the CD or its image mounted, or pick the folder when it asks.

The CD is an Apple / Windows hybrid. Since macOS 10.15 the Apple half (HFS) can't be read, so opening a disc image says
there are "no mountable file systems". Mount the Windows half instead, in Terminal:

```bash
hdiutil attach -readonly -nomount /path/to/disc.iso
```

The first line it prints has the whole disc's name, such as `/dev/disk4`. Use that name here:

```bash
mkdir -p ~/cf4cd && mount -t cd9660 -o rdonly /dev/disk4 ~/cf4cd
```

Copy `RSC` and `scripts` out of `~/cf4cd`, then run `umount ~/cf4cd` and `hdiutil detach /dev/disk4`. Don't unpack the
image with macOS's `tar`: with at least one edition it silently leaves out `scripts/PLOC2.MPS`, which the ending needs.

### Where it looks for the files

The first folder that has both `RSC\` and `scripts\STARTUP.MPS` wins:

1. the folder given with `--data`;
2. the folder `CF4.exe` is in, then up to three folders above it;
3. the folder you picked last time (kept in `cf4.ini`);
4. the top level of every local drive, CD drives first;
5. a folder you pick in a dialog.

On a Mac, step 2 starts from the folder `CF4.app` is in, and step 4 is every local volume, read-only ones first.

## Controls

| Input | What it does |
|---|---|
| Mouse, left button | everything: click, and drag puzzle pieces |
| Keyboard | type a player's name on the sign-in screen |
| Space | skip a movie or an intro |
| Enter | the same as the on-screen button where the game supports it |
| Esc | ask to quit on the sign-in screen |
| Ctrl+R | delete the selected player on the sign-in screen (it asks first) |
| Alt+Enter or F11 | switch full screen on or off |
| Shift+Esc | leave full screen |
| Alt+F4, or the window's X | quit; players are saved first |

On a Mac, Option+Return, F11 or Ctrl+Cmd+F switches full screen, and Cmd+Q quits. macOS may keep F11 for itself. Ctrl+R
is still Ctrl+R, and Delete is the usual backspace key.

Inside the game, click **LapTrap** (the flying robot) for the menu: settings, maps, progress and levels, sign in
and quit.

## Command-line options

| Option | What it does |
|---|---|
| `--data <folder>` | the folder that holds `RSC` and `scripts` |
| `--fullscreen` | start in full screen |
| `--log <0, 1 or 2>` | how much goes in `cf4.log`: errors only (default), information, or a full trace |
| `--script <NAME.MPS>` | for development: start straight in one scene, with a test player if none is saved |

```
CF4.exe --data "D:\Games\ClueFinders4" --fullscreen
```

On a Mac:

```bash
open CF4.app --args --data ~/Games/ClueFinders4 --fullscreen
```

## Saved players, settings and log

| File | What it holds |
|---|---|
| `4THADV.DAT` | the players: names, progress, levels, items |
| `cf4.ini` | the game folder you picked, if you used the dialog |
| `cf4.log` | which folders are in use, errors, and more with `--log` |

They go in the folder `CF4.exe` is in. If that folder can't be written to (Program Files, for example), they go in
`%LOCALAPPDATA%\CF4` instead. On a Mac they are always in `~/Library/Application Support/CF4`. Players are saved at every scene change and when the game ends. To back up or move
your players, copy `4THADV.DAT`.

## Building

`CF4.exe` is cross-compiled with mingw-w64 GCC. The easiest way on Windows is WSL.

### On Windows, with WSL (Ubuntu)

Install WSL once, from an administrator PowerShell, then restart if it asks you to:

```powershell
wsl --install -d Ubuntu
```

Then, in the Ubuntu window:

```bash
sudo apt update
sudo apt install make gcc gcc-mingw-w64-x86-64
cd /mnt/c/path/to/this/repository
make win
```

The result is `build/win/CF4.exe`.

### On Linux

The same packages and `make win` on Debian or Ubuntu. Other distributions call the package something like
`mingw64-gcc` or `mingw-w64-gcc`.

### On a Mac

Install Apple's command line tools once with `xcode-select --install`, then:

```bash
make -j8 mac
```

The result is `build/mac/CF4.app`, for both Intel and Apple silicon. To make an app with the game's files and icon inside
it, for your own Macs, give it a full copy of the CD. It contains the game, so don't publish it:

```bash
make mac-package GAME="/path/to/cd copy"
```

Either app is signed only for local use (ad hoc). A copy
downloaded to another Mac is stopped by Gatekeeper, so build it there or sign and notarize it yourself.

### With other toolchains

The tool names can be changed on the command line. In an MSYS2 MINGW64 shell this should work, but it hasn't been
tried:

```bash
make win WIN_CC=gcc WIN_RC=windres WIN_STRIP=strip
```

Visual Studio isn't supported: the source uses GCC's C99 mode and a few POSIX functions that mingw-w64 supplies.

### Make targets

| Target | Result |
|---|---|
| `make win` | `build/win/CF4.exe`, stripped and statically linked |
| `make mac` | `build/mac/CF4.app`, universal and ad hoc signed (on a Mac) |
| `make mac-package GAME=<folder>` | a self-contained app, and a `.zip` of it, in `build/mac` |
| `make headless` (the default) | `build/cf4-headless`, the test build (Linux / WSL / macOS) |
| `make clean` | deletes `build/` |

A few `format-truncation` and `implicit-fallthrough` warnings are expected.

## How it works

### The big picture

```
        your game CD                          this project
 ┌───────────────────────┐      ┌───────────────────────────────────────┐
 │ scripts\*.MPS         │ ───► │ script interpreter (mps.c)            │
 │                       │      │   creates and drives objects (obj.c)  │
 │ RSC\*.RSC             │ ───► │ resources (rsc.c): animations, fonts, │
 │                       │      │   palettes, sounds                    │
 │ RSC\*.SMK             │ ───► │ Smacker decoder (smacker.c, movie.c)  │
 └───────────────────────┘      │                                       │
                                │ 640×480, 8-bit frame + mono sound     │
                                └──────────────────┬────────────────────┘
                                                   │ platform.h
                      ┌────────────────────────────┴────────────────┐
                      │ plat_win.c    plat_mac.m    plat_headless.c │
                      └─────────────────────────────────────────────┘
```

The game itself lives in its scripts: rooms, puzzles and dialogue are all in the `.MPS` files. A script creates
named objects of built-in classes, sets their properties, tells them to play things, and waits for events. The
engine's job is to supply those classes and behave exactly as the original did. Behaviour was worked out by studying
the original program, and comments cite the original functions' names and addresses (such as `004400ce`), so each piece
can be checked against it. Some comments mention files under `notes\`; those are working notes and aren't included.

### Startup

`main.c` starts the platform layer, registers every `RSC\*.RSC` archive, starts the mixer and window, registers the
script classes and loads `STARTUP.MPS`. That script plays the logo, the opening movie and the title, then switches to
`Signin.mps`. From there each scene's script names the next.

### One frame

The main loop runs about 60 times a second (16 ms a frame):

1. take input events and pass them to the scene or the object under the mouse;
2. run the script interpreter for up to 20,000 instructions, then its timers;
3. advance actions, triggers, animations and sound;
4. switch scenes if a script asked for it;
5. draw the visible objects in z-order, add the cursor, show the frame, and wait for the frame's time to be up.

### The game's file types

| Type | Contents |
|---|---|
| `.MPS` | a compiled script: instructions, words and a symbol table |
| `.RSC` | a 16-bit Windows (NE) resource container: ASEQ animations, RRGB palettes, NFNT fonts, WAVE sounds and more |
| `.SMK` | a Smacker movie: 8-bit video with palette changes, and DPCM audio |
| `4THADV.DAT` | global settings, then for each player a 0xBE8-byte record's sections and a list of named properties |

**ASEQ animations** hold sequences of steps; each step shows a run-length-encoded picture (a *cel*) at an offset. A cel
can be drawn eight ways: bits 1 and 2 mirror it, and bit 4 turns it 90 degrees clockwise before the mirrors.

### The Windows layer

- **Picture:** the 8-bit frame and its palette go to the window through GDI (`StretchDIBits`) with nearest-neighbour
  scaling. The window opens at the largest whole multiple of 640×480 that fits the desktop. It is per-monitor DPI
  aware, so Windows doesn't blur it.
- **Sound:** a software mixer produces mono 16-bit sound at 22,050 Hz for `waveOut`, filled by its own thread. With no
  sound device the game runs silently.
- **Timing:** `QueryPerformanceCounter`; the wait at the end of a frame ends early for input.
- **Cursor:** the game draws its own, so the Windows cursor is hidden over the picture.

### The macOS layer

- **Picture:** each frame becomes the contents of a Core Animation layer with nearest-neighbour scaling, laid out in the
  display's own pixels so it stays sharp on Retina screens.
- **Sound:** an Audio Queue with the same format and buffering as on Windows; it follows the default output device.
- **Events:** the engine keeps its own main loop and takes Cocoa events from it, waiting in the event queue between
  frames.

## Source guide

Everything is in `src/`.

### Core

| File | What it does |
|---|---|
| `main.c` | startup, the main loop and shutdown |
| `common.c`, `common.h` | types, logging, memory helpers, finding data files whatever their upper / lower case |
| `platform.h` | the only interface to the system: clock, input, picture, sound, files |
| `plat_win.c` | the Windows platform layer |
| `plat_mac.m` | the macOS platform layer |
| `Info.plist` | the macOS app's details and permission texts |
| `cf4.rc`, `cf4.manifest` | version details, DPI awareness and supported Windows versions |
| `plat_headless.c` | the test platform: virtual clock, scripted input, screenshots |
| `rsc.c` | `.RSC` archives |
| `mps.c` | script loader, expressions and interpreter |
| `obj.c` | script objects: properties, methods, classes and events |
| `cmds.c` | script commands: scene changes, random numbers, sounds, transitions and others |

### Picture, sound and movies

| File | What it does |
|---|---|
| `trinket.c` | on-screen objects ("trinkets"), z-order, drawing and mouse routing |
| `aseq.c` | animation data, drawing cels, palettes |
| `anim.c` | playing animations; picture buttons |
| `multi.c` | objects made of several parts; hot spots |
| `text.c`, `font.c` | text, the player list, the original bitmap fonts |
| `cursor.c` | the game's animated cursors |
| `sound.c` | the mixer |
| `smacker.c` | the Smacker video and audio decoder |
| `movie.c` | playing movies: timing, palette, sound |
| `png.c` | writes the headless build's screenshots |

### Game features

| File | What it does |
|---|---|
| `player.c` | players, progress, levels and `4THADV.DAT` |
| `ports.c` | scene events, keyboard input, music |
| `action.c` | queued and combined actions |
| `character.c` | characters: poses, fidgets, speech with lip sync |
| `laptrap.c` | LapTrap's menus, maps, the ClueFinders Club, progress and levels |
| `backpack.c` | the backpack and its items |
| `dialog.c` | Yes / No and message boxes |
| `puzzle.c` | puzzles where answers are dragged into containers |
| `map.c` | the arrow-and-maze puzzle |
| `pento.c` | the pentomino puzzle |
| `trigger.c` | the catapult lever and timed triggers |

### Scene names

Scripts have short names, handy with `--script`:

| Script | Scene |
|---|---|
| `Signin` | sign-in screen |
| `CBA1` | opening scene with the jeeps |
| `CHUB`, `OHUB` | the hubs in Cairo and the Oasis |
| `CWS1`, `CWS2`, `CWS3`, `CWS4` | coffee-cup tray, Gorgeous Fabrics, the word sled, the push-pin map |
| `CMA` | Secret Chamber Challenge (pentominoes) |
| `OWS1`, `OWS2`, `OWS3` | Columns R Us, the Art Mouse, the mouse maze |
| `OMA` | the crocodiles and the catapult |

## Testing with the headless build

`cf4-headless` runs the same engine with no window. Time is virtual, so minutes of play take seconds, and input comes
from a text file. It needs the game's files too.

```bash
make headless
mkdir -p out && cd out
../build/cf4-headless --data /path/to/game --out . --input ../tests/signin_new.txt --until 14000
```

That skips the intro, signs in a new player called *sam*, starts the game and leaves five screenshots and
`engine.log` in `out/`. A player's `4THADV.DAT` is written in the current folder, so run each test in a folder of its
own to start fresh.

### Options

| Option | What it does |
|---|---|
| `--data <folder>` | the folder that holds `RSC` and `scripts` |
| `--out <folder>` | where screenshots and `engine.log` go; it must exist |
| `--input <file>` | the input script |
| `--until <ms>` | stop at this virtual time (default 60000) |
| `--every <ms>` | also save a screenshot this often |
| `--script <NAME.MPS>` | start in this scene |
| `--log <0, 1 or 2>` | how much to log |
| `--jitter` | let the clock move within a frame, as a real one does |
| `--watchdog <s>` | after this many real seconds, print where the engine is and stop |

### Input scripts

One event per line, starting with the virtual time in milliseconds. Lines starting with `#` are comments.

```
500   key space            press a key: a character, or space, return, enter, esc, backspace, delete, ctrl-r
3000  click 394 374        press and release the left button at x y
4000  down 100 200         or do it in steps, to drag
4200  move 250 200
4400  up 250 200
5000  shot result.png      save a screenshot
6000  quit
```

### Environment variables for `--script`

| Variable | What it does |
|---|---|
| `CF4_TEST_LEVEL=1`, `2` or `3` | sets every activity to that level |
| `CF4_TEST_ITEM=1` to `28` | puts that item in every worksheet (new test player only) |
| `CF4_TEST_SET="name=value;name=value"` | sets game properties; `inGame=0` is practice mode |

```bash
CF4_TEST_SET="PLOC2VisitedCount=12" ../build/cf4-headless --data /path/to/game --out . \
  --script PLOC2.MPS --input ../tests/ending.txt --until 16000
```

### What's in `tests/`

| Test | What it covers |
|---|---|
| `signin*.txt`, `movies.txt`, `logo.txt` | the intro and the sign-in screen |
| `cba1_*.txt` | the opening scene |
| `laptrap*.txt`, `practice*.txt` | LapTrap's menus and practice mode |
| `ows1_*.txt`, `ows2_*.txt`, `cws3_sled.txt`, `cma_look.txt`, `oma_solve.txt` | puzzles, with `--script` |
| `ohub_door.txt`, `ending.txt` | a scene change through a door; the ending |
| `ws_smoke.sh` | opens the scenes you name, takes a screenshot of each and lists problems from the log |
| `soundtest.c`, `smktest.c` | the mixer and the movie decoder by themselves |

Comments at the top of many tests say what they need. `practice.txt`, `practice_ows2.txt` and `signin_dialogs.txt`
expect a `4THADV.DAT` with particular players (Bob; Bob and Sam), which you make by signing in with those names.

```bash
# scenes (use an absolute path)
CF4_DATA=/path/to/game bash tests/ws_smoke.sh CWS1 CWS4 OWS3

# the mixer: needs no game files
gcc -std=c99 -D_DEFAULT_SOURCE -O2 -o build/soundtest tests/soundtest.c src/sound.c src/rsc.c src/common.c
./build/soundtest

# a movie: writes frames 0 and 100 as PNG, and out.wav, to the out folder
gcc -std=c99 -D_DEFAULT_SOURCE -O2 -o build/smktest tests/smktest.c src/smacker.c src/png.c src/common.c
./build/smktest /path/to/game/RSC/MVOP1.SMK out 0 100

# every sequence of one animation, drawn to a PNG (archive name, ASEQ id, RRGB palette id)
gcc -std=c99 -D_DEFAULT_SOURCE -O2 -o build/rendertest tools/rendertest.c src/aseq.c src/rsc.c src/png.c src/common.c
```

To check that a change alters nothing else, save a set of screenshots before it and compare them afterwards: the
virtual clock makes these tests repeatable. Don't commit the screenshots; they are pictures of the game's art.

## What works, and known differences

**Checked by playing or with the headless tests:** the intro movies, sign-in, saving and loading, the opening
scene, LapTrap's menus, the maps, practice mode, the backpack, the hubs, the puzzles listed under
[Scene names](#scene-names), and the ending with its Play Again box.

The movie decoder was compared with FFmpeg on the opening movie: three sampled frames matched pixel for pixel, and
all 4,769,767 audio samples matched.

**Limits**

- `OWS4`, `PWS1`, `PWS2` and other late-game scenes have had less testing than the rest. Not every
  dataset of every puzzle has been played.
- It was developed with one edition of the CD. Other editions and other ClueFinders games are untested.
- Player files use the original's file name and record layout, but swapping them with the original program hasn't been
  tested. Keep a backup if you try.
- On a Mac, accented letters typed with a dead key (Option+E, then E) don't reach the game.

**One deliberate difference:** in the word-sled puzzle (`CWS3`), picking up a word while the new sled slid in could
leave the sled invisible for that puzzle. Here it always appears.

**Kept on purpose:** scene changes go to black with an hourglass and no fade, because the original does that.

## Troubleshooting

| Problem | What to try |
|---|---|
| "The game's files weren't found" | Check that `RSC` and `scripts` are together in one folder, then put `CF4.exe` there or use `--data`. |
| "That folder doesn't hold the game" | Pick the folder that *contains* `RSC` and `scripts`, not one of those two. |
| Antivirus or SmartScreen warning | New, unsigned programs often set off generic detections. Build it from this source yourself, so you know what is in it. |
| macOS asks for the microphone | The game never records. Rebuild with `make mac`: apps signed that way are refused the microphone without a prompt. |
| No sound | Check that Windows has a working output device, then restart the game. `cf4.log` says if none was found. |
| Players aren't where you expect | The second line of `cf4.log` shows the file in use. |
| Something looks or acts wrong | Run with `--log 2`, repeat it, and look at `cf4.log`. |

## Contributing

Bug reports are most useful with the scene, what you did, what the original game does there, and `cf4.log` from a run
with `--log 2`. The log shows folder paths from your PC, which can include your Windows user name, so check it before
posting.

- **Match the original.** If the original does something odd, so should this engine, unless it is clearly a bug that
  spoils the game. Explain any deliberate difference in a comment.
- **Keep the system out of the engine.** Anything specific to Windows belongs in `plat_win.c`, and to macOS in `plat_mac.m`, behind `platform.h`. A
  port to another system is a new `plat_*` file.
- **Never commit the game's files,** or anything made from them, such as screenshots. `.gitignore` blocks the usual
  ones.

## Legal

This is an unofficial fan project. It isn't affiliated with, endorsed by or supported by the owners of The
ClueFinders. The game's name, characters, art, sound, scripts and movies belong to their respective owners. None of
them are included here; use your own copy.

The code in this repository is free to use, change and share under the [MIT License](LICENSE). The licence covers this
code only, not the game.
