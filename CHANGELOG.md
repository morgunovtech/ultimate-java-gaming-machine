# Changelog

The format follows [Keep a Changelog](https://keepachangelog.com/).

## [Unreleased]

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
