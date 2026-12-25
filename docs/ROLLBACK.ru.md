# Откат — отменить каждое изменение

Всё это делает `./uninstall.sh`:

1. кладёт нынешние настройки игр и те, что были до них, в
   `Documents/j2me-settings-<дата>.tar.gz`;
2. возвращает каждой игре настройки, которые были до первого изменения, без наших
   фильтров. Игра, которую впервые настроило меню, остаётся со своими настройками;
3. убирает фильтры `shaders/qin*` и четыре профиля, если вы их не меняли;
4. останавливает и убирает копирование сохранений. Готовые копии остаются в
   `Documents/j2me-saves`;
5. убирает меню, а также стартовый экран с его настройками Termux и поворота, если им
   не пользуется [qin-f22pro-toolkit](https://github.com/morgunovtech/qin-f22pro-toolkit).

Без root команда убирает только профили. С root ей нужен `jq` в Termux, поэтому не удаляйте Termux раньше. J2ME Loader, игры и
сохранения остаются. **Вместе с J2ME Loader удалятся ваши игры и сохранения.** `scripts/games.sh backup`
копирует сохранения и настройки, но не игры: файлы `.jar` сберегите сами.

## Вручную

- `adb shell "su -c 'pkill -f service.d/j2me-save[s].sh; rm -r /data/adb/service.d/j2me-save?.sh /data/adb/j2me-save?'"`
- `adb shell "su -c 'rm -r /data/adb/j2me-menu'"`: вместе с этим удалятся и настройки,
  которые меню заменило (`state/previous`).
- В Termux: `rm $PREFIX/bin/games ~/.shortcuts/Игры; rm -r ~/.config/j2me-menu`.
- В `/sdcard/Android/data/ru.playsoftware.j2meloader/files/` удалите `shaders/qin*` и
  `templates/Qin*`.
- Стартовый экран: [ROLLBACK в qin-f22pro-toolkit](https://github.com/morgunovtech/qin-f22pro-toolkit/blob/main/docs/ROLLBACK.ru.md).
- В Magisk → Superuser выключите Termux.
