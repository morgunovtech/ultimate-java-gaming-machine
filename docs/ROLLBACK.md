# Rollback — undo every change

`./uninstall.sh` does all of this:

1. puts today's settings of the games, and those they replaced, into
   `Documents/j2me-settings-<date>.tar.gz`;
2. gives every game the settings it had before the first change, without our filters. A
   game first set up by the menu keeps its settings;
3. removes the filters `shaders/qin*`, and the four profiles, if you did not change them;
4. stops and removes the copies of saves. Those made stay in `Documents/j2me-saves`;
5. stops the games mode, gives back the settings it had changed, and switches the
   emulator's reports on again;
6. removes the menu, and the start screen with its settings of Termux and rotation,
   unless [qin-f22pro-toolkit](https://github.com/morgunovtech/qin-f22pro-toolkit) still uses it.

Without root it removes the profiles only. With root it needs `jq` in Termux, so do not remove Termux first. J2ME Loader, games and
saves stay. **Removing J2ME Loader deletes your games and saves.** `scripts/games.sh backup`
copies saves and settings, not the games: keep your `.jar` files yourself.

## By hand

- `adb shell "su -c 'pkill -f service.d/j2me-save[s].sh; rm -r /data/adb/service.d/j2me-save?.sh /data/adb/j2me-save?'"`
- `adb shell "su -c 'sh /data/adb/service.d/j2me-mode.sh off; rm -r /data/adb/service.d/j2me-mode.sh /data/adb/j2me-mode'"`:
  the games mode; its settings come back first.
- `adb shell "su -c 'sh /data/adb/j2me-menu/scripts/j2me-set.sh reports on'"`: the emulator's
  window about errors and its reports. Before the next step, which removes that script.
- `adb shell "su -c 'rm -r /data/adb/j2me-menu'"`: this also deletes the settings the
  menu had replaced (`state/previous`).
- In Termux: `rm $PREFIX/bin/games ~/.shortcuts/Игры; rm -r ~/.config/j2me-menu`.
- In `/sdcard/Android/data/ru.playsoftware.j2meloader/files/` remove `shaders/qin*` and
  `templates/Qin*`.
- The start screen: [ROLLBACK of qin-f22pro-toolkit](https://github.com/morgunovtech/qin-f22pro-toolkit/blob/main/docs/ROLLBACK.md).
- In Magisk → Superuser switch Termux off.
