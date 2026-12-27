# Changelog

The format follows [Keep a Changelog](https://keepachangelog.com/).

## [Unreleased]

## [1.2.3] — 2026-12-27

### Changed
- The start screen and the shared part of the installer are those of qin-f22pro-toolkit 2.6.0:
  *Wi-Fi router* is in the list when the toolkit has installed it.

## [1.2.2] — 2026-12-27

### Changed
- The start screen and the shared part of the installer are those of qin-f22pro-toolkit 2.5.0:
  *USB stick* is in the list when the toolkit has installed it.

## [1.2.1] — 2026-12-27

### Changed
- The start screen and the shared part of the installer are those of qin-f22pro-toolkit 2.4.0:
  *Remote* is in the list when the toolkit has installed it.

### Fixed
- After qin-f22pro-toolkit 2.3.0 or 2.4.0 had been on the phone, its shared files were newer than
  the ones here: with the toolkit taken off, `uninstall.sh` left them there and reported a
  failure, and a start screen that had been removed could not be installed again from here.
- The start screen fits above the T9 keyboard when Termux has no root.
- Letters made smaller by an accidental pinch are big again after an install and, with root,
  after a restart of the phone.

## [1.2.0] — 2026-12-26

### Changed
- One OK starts a game. Its mode stands under the title of the list, and `*` or `#` changes
  it; every game keeps its own, also one set from a computer with `games.sh set`.
- The first line leads back to the game that is still open. Choosing that game in the list
  does the same and does not start it anew. Another game asks first, with No at hand; when
  Android does not tell which game is open, the question says that it may be this one.
- Neoclassic, drawn games: lines keep one thickness wherever they stand. At 240 → 640 a line
  one game pixel wide was 2.5 or 3 screen pixels, now it is 2.67.

### Fixed
- The last game of the list and the oldest copy of the saves were missing from the menu.
- A game that did not start no longer takes the place of the last one played.

## [1.1.0] — 2026-12-25

### Added
- The games mode, only while the list or a game is on the screen: no notification pops up over
  the game, brightness does not jump, the screen stays on for half an hour without a key, T9 is
  off in the list and on in a game. Your settings come back when you leave, also after a crash
  of the menu or a reboot. Calls and alarms come through.
- A game that failed brings you back to the list, which says so. The emulator no longer asks to
  send a report, and sends none.

### Changed
- The list of games: black like the start screen, bigger letters, a digit goes to the next game
  that begins with a letter of that key, left and right turn pages, 0 leads to the top, Back
  leaves.
- No on-screen keys under Termux, and Back leads one step back: from qin-f22pro-toolkit 2.1.1.

## [1.0.1] — 2026-12-25

### Fixed
- Leaving a game led to Android's home screen: the menu had closed when the game started.
  Now it stays under the game, and you are back in the list. A game left with Home and
  closed later does not bring the menu up over another app.

## [1.0.0] — 2026-12-25

The games part of [qin-f22pro-toolkit](https://github.com/morgunovtech/qin-f22pro-toolkit) 1.5.0 as a project of its own.

### Added
- `./install.sh`: one command checks the phone, downloads J2ME Loader and Termux from their
  own sources (a file with another SHA-256 is refused), sets up the menu, the profiles, the
  copies of saves and the start screen, and says what is left for you.
- `./uninstall.sh`: gives every game the settings it had before; games and saves stay.

### Changed
- `qin.sh games` is now `games.sh set`; settings it replaces are kept on the phone.
