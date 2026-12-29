# ClueFinders 4th Grade Adventures: macOS Port

![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)

A native macOS app that plays **The ClueFinders 4th Grade Adventures** (The Learning Company, 1998) from your own copy
of the game CD. There is no Windows emulator, virtual machine or original program involved.

This is the Mac port of the
[ClueFinders 4th Grade Adventures Engine Rebuild](https://github.com/ironsniper1/ClueFinders-4th-Grade-Adventures-Engine-Rebuild),
a from-scratch engine written in portable C99. The engine reads the game's scripts, art, sound and movies and runs them
as the original did. This repository adds the Mac window, input, sound and app packaging, and still builds for Windows.

- **Universal:** one app for Intel Macs (macOS 10.13 or later) and Apple silicon Macs (macOS 11 or later).
- **Sharp picture:** clean pixels on Retina screens, in a resizable window or full screen, always 4:3.
- **The whole game:** movies, speech with lip sync, music, puzzles, practice mode and saved players.
- **Nothing to install:** it uses only the frameworks that come with macOS.
- **Self-contained if you like:** one command makes an app with your game files and the game's icon inside.

> **You need the original game.** This repository holds source code only. It has none of the game's scripts, art,
> sound, movies or programs, and it does nothing useful without them.

## Contents

1. [Quick start](#quick-start)
2. [Getting the files off the CD](#getting-the-files-off-the-cd)
3. [Playing](#playing)
4. [Making a self-contained app](#making-a-self-contained-app)
5. [Saved players, settings and log](#saved-players-settings-and-log)
6. [Command-line options](#command-line-options)
7. [Troubleshooting](#troubleshooting)
8. [What works, and known limits](#what-works-and-known-limits)
9. [Building in detail](#building-in-detail)
10. [How it works](#how-it-works)
11. [Source guide](#source-guide)
12. [Testing with the headless build](#testing-with-the-headless-build)
13. [Contributing](#contributing)
14. [Legal](#legal)

## Quick start

1. Install Apple's command line tools, if you don't have them. The full Xcode isn't needed.

   ```bash
   xcode-select --install
   ```

2. In Terminal, go to this repository's folder and build the app. It takes a few seconds.

   ```bash
   make -j8 mac
   ```

3. Copy the `RSC` and `scripts` folders from your CD to a folder on your Mac. If the CD or its image won't open, see
   [the next section](#getting-the-files-off-the-cd).

4. Open the app, and pick that folder when it asks. It remembers your choice.

   ```bash
   open build/mac/CF4.app
   ```

## Getting the files off the CD

The game's folder should end up like this. Other files from the CD can be there too.

```
ClueFinders4/
├── 4THADV.ICO        optional: used as the app's icon
├── RSC/              art, sound, fonts, palettes (.RSC) and movies (.SMK)
└── scripts/          compiled game scripts (.MPS), including STARTUP.MPS
```

### If a disc image won't open

The CD is an Apple / Windows hybrid. Since macOS 10.15 its Apple half (HFS) can't be read, so opening an image of it can
fail with **"no mountable file systems"**. The Windows half is still readable, from Terminal:

1. Attach the image without mounting it:

   ```bash
   hdiutil attach -readonly -nomount /path/to/disc.iso
   ```

   The first line it prints starts with the name of the whole disc, such as `/dev/disk4`. Use your own name below.

2. Mount the Windows half:

   ```bash
   mkdir -p ~/cf4cd && mount -t cd9660 -o rdonly /dev/disk4 ~/cf4cd
   ```

3. Copy what the game needs:

   ```bash
   mkdir -p ~/ClueFinders4 && cp -R ~/cf4cd/RSC ~/cf4cd/scripts ~/cf4cd/4THADV.ICO ~/ClueFinders4/
   ```

4. Put the disc away:

   ```bash
   umount ~/cf4cd && hdiutil detach /dev/disk4
   ```

> **Don't unpack the image with macOS's `tar`.** With the edition tested, it silently leaves out `scripts/PLOC2.MPS`, and
> the ending can't play without it. To check a copy, make sure that file is there.

### Where the app looks

The first folder that has both `RSC` and `scripts/STARTUP.MPS` wins. Upper and lower case don't matter.

1. the folder given with `--data`;
2. inside the app itself, if it is [self-contained](#making-a-self-contained-app);
3. the folder the app is in, then up to three folders above it;
4. the folder you picked last time;
5. the top level of every local volume, read-only ones (such as CDs) first;
6. a folder you pick in a dialog.

## Playing

| Input | What it does |
|---|---|
| Mouse or trackpad | everything: click, and drag puzzle pieces |
| Keyboard | type a player's name on the sign-in screen |
| Space | skip a movie or an intro |
| Return | the same as the on-screen button where the game supports it |
| Esc | ask to quit on the sign-in screen |
| Ctrl+R | delete the selected player on the sign-in screen (it asks first) |
| Option+Return, Ctrl+Cmd+F or F11 | switch full screen on or off (macOS may keep F11 for itself) |
| Shift+Esc | leave full screen |
| Cmd+Q, Cmd+W or the red button | quit; players are saved first |

Inside the game, click **LapTrap** (the flying robot) for the menu: settings, maps, progress and levels, sign in
and quit.

## Making a self-contained app

This makes an app that carries the game's files and icon, so it runs on your other Macs without any setup. Give it a
folder with `RSC`, `scripts` and `4THADV.ICO` in it:

```bash
make -j8 mac-package GAME="$HOME/ClueFinders4"
```

The results are in `build/mac`: `ClueFinders 4th Grade Adventures.app` (about 350 MB) and a `.zip` of it (about 210 MB).

> **Keep it to yourself.** That app and its zip contain the copyrighted game. Don't publish them, or attach them to a
> GitHub release. The plain `CF4.app` holds no game files.

### Opening it on another Mac

The app is signed for local use only (ad hoc), not notarized by Apple. If it was downloaded or sent by AirDrop, macOS
may block it the first time. Try to open it once, then go to **System Settings > Privacy & Security** and click **Open
Anyway**. On older versions of macOS, right-click the app and choose **Open**.

## Saved players, settings and log

Everything is in `~/Library/Application Support/CF4`:

| File | What it holds |
|---|---|
| `4THADV.DAT` | the players: names, progress, levels, items |
| `cf4.ini` | the game folder you picked, if you used the dialog |
| `cf4.log` | which folders are in use, errors, and more with `--log`; it starts afresh each time |

To open that folder:

```bash
open ~/Library/Application\ Support/CF4
```

Players are saved at every scene change and when the game ends. To back them up or move them to another Mac, quit the
game and copy `4THADV.DAT`. To make the app forget the folder you picked, delete `cf4.ini`.

## Command-line options

| Option | What it does |
|---|---|
| `--data <folder>` | the folder that holds `RSC` and `scripts` |
| `--fullscreen` | start in full screen |
| `--log <0, 1 or 2>` | how much goes in `cf4.log`: errors only (default), information, or a full trace |
| `--script <NAME.MPS>` | for development: start straight in one scene, with a test player if none is saved |

Options go after `--args`:

```bash
open build/mac/CF4.app --args --data ~/ClueFinders4 --fullscreen
```

## Troubleshooting

| Problem | What to try |
|---|---|
| "The game's files weren't found" | Check that `RSC` and `scripts` are together in one folder, then open the app again and pick that folder. |
| "That folder doesn't hold the game" | Pick the folder that *contains* `RSC` and `scripts`, not one of those two. |
| "No mountable file systems" | See [If a disc image won't open](#if-a-disc-image-wont-open). |
| The game stops at the ending | `scripts/PLOC2.MPS` is probably missing. Copy the files again without using `tar`. |
| macOS won't open the app | See [Opening it on another Mac](#opening-it-on-another-mac). |
| macOS asks to use a folder or a removable volume | That is where your game files are. The app only reads them; choose **Allow**. |
| macOS asks for the microphone | The game never records. This came from an early build; rebuild with `make mac`. |
| The Mac pointer shows over the picture | Click the game's window. macOS doesn't let an app hide the pointer while another app is in front. |
| No sound | Check the output device in **System Settings > Sound**, then restart the game. `cf4.log` says if none could be opened. |
| Players aren't where you expect | The second line of `cf4.log` shows the file in use. |
| Something looks or acts wrong | Run with `--log 2`, repeat it, and look at `cf4.log`. |

## What works, and known limits

**Checked on macOS 13 on an Intel Mac, with the real game files:**

- Every scene script starts and runs in the headless build, under Clang's address and undefined-behaviour sanitizers,
  with no crashes or memory errors. The sanitizers report only left shifts of negative numbers in the sound and movie
  code, which are harmless with GCC and Clang.
- The scripted tests in `tests/` for sign-in, the opening scene, LapTrap, the puzzles and the ending run to the end.
- In the app: the intro, signing in, starting and saving a game, resizing, full screen, sound output and quitting.
- The movie decoder reads all 4,769,767 audio samples of the opening movie, as the engine project's FFmpeg comparison
  does.

**Limits**

- The Apple silicon half of the app is built but hasn't been run yet. Nor have macOS versions other than 13.
- A physical CD in a drive hasn't been tried, only an image of one.
- Accented letters typed with a dead key (Option+E, then E) don't reach the game.
- `OWS4`, `PWS1`, `PWS2` and other late-game scenes have had less testing than the rest. Not every dataset of every
  puzzle has been played.
- It was developed with one edition of the CD. Other editions and other ClueFinders games are untested.
- Player files use the original's file name and record layout, but swapping them with the original program hasn't been
  tested. Keep a backup if you try.

**One deliberate difference:** in the word-sled puzzle (`CWS3`), picking up a word while the new sled slid in could
leave the sled invisible for that puzzle. Here it always appears.

**Kept on purpose:** scene changes go to black with an hourglass and no fade, because the original does that.

## Building in detail

| Target | Result |
|---|---|
| `make mac` | `build/mac/CF4.app`, universal and ad hoc signed |
| `make mac-package GAME=<folder>` | a self-contained app, and a `.zip` of it, in `build/mac` |
| `make headless` (the default) | `build/cf4-headless`, the [test build](#testing-with-the-headless-build), for macOS and Linux |
| `make win` | `build/win/CF4.exe`, cross-compiled for Windows 7 to 11 |
| `make clean` | deletes `build/` |

Add `-j8` to `make mac` to compile several files at once.

- **One architecture:** `make mac MAC_ARCHS="-arch arm64"` (or `x86_64`) builds faster. Run `make clean` first when you
  change it.
- **Signing:** the app is signed with the hardened runtime and no entitlements, so macOS refuses it the microphone
  without asking. To sign with your own certificate, set
  `MAC_SIGN='codesign --force --options runtime --sign "Developer ID Application: ..."'`.
- **Windows:** `make win` needs mingw-w64 GCC (`gcc-mingw-w64-x86-64` on Ubuntu). It is unchanged from the
  [engine project](https://github.com/ironsniper1/ClueFinders-4th-Grade-Adventures-Engine-Rebuild), whose README covers
  it in full, and hasn't been built from this repository.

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

### The macOS layer

`plat_mac.m` is the only Mac-specific source file. It is Objective-C, using Cocoa, Core Animation and Audio Toolbox.

- **Picture:** each frame becomes the contents of a Core Animation layer with nearest-neighbour scaling, laid out in the
  display's own pixels. The window opens at the largest whole multiple of 640×480 that fits the desktop.
- **Sound:** a software mixer produces mono 16-bit sound at 22,050 Hz for an Audio Queue, which calls it from its own
  thread. With no sound device the game runs silently.
- **Events:** the engine keeps its own main loop and takes Cocoa events from it, waiting in the event queue between
  frames.
- **Cursor:** the game draws its own. The Mac pointer is hidden over the picture and also made transparent every frame,
  because macOS can show a hidden pointer again.
- **Files:** folders are listed in name order, as Windows does. APFS has no fixed order, and it decides which archive is
  searched first.
- **Quitting:** Cmd+Q ends the main loop, which saves the players. When you log out or shut down, they are saved at once.

### The Windows layer

- **Picture:** the 8-bit frame and its palette go to the window through GDI (`StretchDIBits`) with nearest-neighbour
  scaling. The window opens at the largest whole multiple of 640×480 that fits the desktop. It is per-monitor DPI
  aware, so Windows doesn't blur it.
- **Sound:** a software mixer produces mono 16-bit sound at 22,050 Hz for `waveOut`, filled by its own thread. With no
  sound device the game runs silently.
- **Timing:** `QueryPerformanceCounter`; the wait at the end of a frame ends early for input.
- **Cursor:** the game draws its own, so the Windows cursor is hidden over the picture.

## Source guide

Everything is in `src/`, apart from the tests in `tests/` and two small programs in `tools/`: `mkicon.m`, which makes the
Mac icon, and `rendertest.c`, which draws an animation to a PNG.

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

## Contributing

Bug reports are most useful with the scene, what you did, what the original game does there, and `cf4.log` from a run
with `--log 2`. The log shows folder paths from your Mac, which include your user name, so check it before posting.

- **Match the original.** If the original does something odd, so should this engine, unless it is clearly a bug that
  spoils the game. Explain any deliberate difference in a comment.
- **Keep the system out of the engine.** Anything specific to macOS belongs in `plat_mac.m`, and to Windows in `plat_win.c`,
  behind `platform.h`. A port to another system is a new `plat_*` file.
- **Never commit the game's files,** or anything made from them, such as screenshots. `.gitignore` blocks the usual
  ones.

## Legal

This is an unofficial fan project. It isn't affiliated with, endorsed by or supported by the owners of The
ClueFinders. The game's name, characters, art, sound, scripts and movies belong to their respective owners. None of
them are included here; use your own copy.

The code in this repository is free to use, change and share under the [MIT License](LICENSE). The licence covers this
code only, not the game.
