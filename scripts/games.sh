#!/bin/bash
# games.sh — J2ME games on a Duoqin Qin F22 Pro: install, check and look after the setup from a Mac or a Linux box.
#   games.sh install [--no-start]   J2ME Loader, its profiles, the games menu, copies of saved games, the start screen;
#                             safe to run again (= ./install.sh). --no-start: Termux opens as before, `games` starts the menu
#   games.sh uninstall        takes it off and puts the previous settings back; apps, games and saves stay (= ./uninstall.sh)
#   games.sh check            read-only: are the apps, profiles and menus in place? (copies of saves: games.sh saves)
#   games.sh backup           copy settings and saved games from the phone into backup/<date>/
#   games.sh set [--neo|--classic] [--apply]   settings of every game at once: size, full screen, speed (dry-run unless --apply)
#   games.sh bench [seconds]  frames per second and processor load of the game on screen now
#   games.sh saves [now]      list the copies of saved games, or make one now
#   games.sh saves restore FILE [GAME]   put back every game in the copy, or one
#   games.sh start install    the start screen: Termux opens after a reboot with games, tools or Android; start remove
# Never flashes, resets, uninstalls apps or changes security settings. No games are here: you add your own .jar files.
set -u
ICON=Игры  # the name under the menu's icon
cd "$(dirname "$0")/.." || exit 1
ROOT=$PWD
J=/sdcard/Android/data/ru.playsoftware.j2meloader/files
PROFILES="QinQVGA Qin128x160 Qin176x220 Qin320x240"

# The start screen and the installer's common part live in qin-f22pro-toolkit. config/toolkit.pin names the commit
# and the SHA-256 of each file; a file that differs is not used.
sum_of() { { if command -v sha256sum >/dev/null; then sha256sum; else shasum -a 256; fi; } < "$1" 2>/dev/null | cut -d' ' -f1; }
commit=$(sed -n 's/^commit //p' config/toolkit.pin)
SHARED=$ROOT/.toolkit/$commit
while read -r sum path <&3; do
  f=$SHARED/$path
  [ -f "$f" ] && [ "$(sum_of "$f")" = "$sum" ] && continue
  mkdir -p "${f%/*}"
  curl -fsSL --proto '=https' --connect-timeout 15 --max-time 60 --retry 2 -o "$f.part" "https://raw.githubusercontent.com/morgunovtech/qin-f22pro-toolkit/$commit/$path" || { echo "not downloaded: $path of qin-f22pro-toolkit"; exit 2; }
  [ "$(sum_of "$f.part")" = "$sum" ] || { echo "REFUSED: $path of qin-f22pro-toolkit is not the file that was tested"; exit 2; }
  mv "$f.part" "$f"
done 3< <(grep -E '^[0-9a-f]{64} ' config/toolkit.pin)
# shellcheck source=/dev/null
. "$SHARED/scripts/qin-host.sh"

# sq TEXT — quote for the phone's shell (game names have spaces and apostrophes).
sq() { printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\\\\''/g")"; }

bench() {
  n=${1:-10}; case $n in *[!0-9]*|0|"") echo "seconds must be a number"; exit 2;; esac
  adb shell 'dumpsys window | grep mCurrentFocus' </dev/null | grep -q "j2meloader.*MicroActivity" || { bad "no J2ME game on the screen — start one and play while this runs"; return; }
  echo "== bench: $n s, keep playing"
  # /proc/PID/stat counts processor time in 1/100 s; after the name in brackets, fields 12 and 13 are user and system time.
  adb shell "cpu() { t=0; for p in \$(ps -A -o PID,NAME | grep j2meloader | awk '{print \$1}'); do set -- \$(sed 's/.*) //' /proc/\$p/stat 2>/dev/null); t=\$((t + \${12:-0} + \${13:-0})); done; echo \$t; }
    dumpsys SurfaceFlinger --timestats -clear -enable >/dev/null; a=\$(cpu); sleep $n; b=\$(cpu)
    echo cpu \$(((b - a) / $n)); dumpsys SurfaceFlinger --timestats -dump; dumpsys SurfaceFlinger --timestats -disable >/dev/null" </dev/null 2>/dev/null | tr -d '\r' |
    awk '$1 == "cpu" {c=$2} /^layerName/ {g=/MicroActivity/} g && /^averageFPS/ && $3 > f {f=$3}
      END {if (c == "") exit 1; if (f == "") print "  the picture did not change"; else printf "  %.0f frames per second\n", f; print "  processor: " c "% of one core of eight"}' || bad "the phone did not answer"
}

# The script that decides the settings of the games, and what it reads: the same files for `set` and for the menu.
MODE=/data/adb/service.d/j2me-mode.sh
SET_FILES="scripts/j2me-set.sh config/j2me-games.tsv config/j2me-templates config/j2me-shaders"
sums() { find scripts/j2me-set.sh config -type f -exec "$@" {} + | LC_ALL=C sort | "$@" | cut -d' ' -f1; }

# send_set — puts them on the phone, into /data/adb/j2me-menu; the old ones are replaced only when the new are whole.
# What the menu keeps there (state: previous settings, sizes found) stays.
send_set() {
  mkdir "$TMP/set" || return 1
  # shellcheck disable=SC2086
  tar -cf - $SET_FILES | tar -xf - -C "$TMP/set"
  if command -v sha256sum >/dev/null; then want=$(cd "$TMP/set" && sums sha256sum); else want=$(cd "$TMP/set" && sums shasum -a 256); fi
  (cd "$TMP/set" && COPYFILE_DISABLE=1 tar -cf "$TMP/set.tar" scripts config) && adb push "$TMP/set.tar" /data/local/tmp/j2me-set.tar >/dev/null 2>&1 </dev/null
  got=$(root <<EOF
umask 077; rm -rf /data/adb/j2me-menu.new; mkdir -p /data/adb/j2me-menu /data/adb/j2me-menu.new && cd /data/adb/j2me-menu.new && tar -xf /data/local/tmp/j2me-set.tar && chown -R 0:0 . && chmod 700 scripts/j2me-set.sh
rm -f /data/local/tmp/j2me-set.tar
export LC_ALL=C; $(declare -f sums)
[ "\$(sums sha256sum)" = $want ] || { echo "the files did not arrive whole"; exit 1; }
rm -rf /data/adb/j2me-menu/scripts /data/adb/j2me-menu/config; mv scripts config /data/adb/j2me-menu/ && rmdir /data/adb/j2me-menu.new && echo moved
EOF
)
  [ "$(printf '%s\n' "$got" | tail -1)" = moved ] || { bad "settings script: $got"; return 1; }
}

# menu_is_new — up to 1.5.0 the menu asked the settings script to hold the screen upright; the new one does not.
menu_is_new() { [ "$(echo "[ ! -e $U/usr/bin/games ] || grep -q SCREEN $U/usr/bin/games || echo old" | termux)" != old ] || { bad "the menu on the phone is from an older release: run ./install.sh first"; return 1; }; }

# set_games — from the computer, for all games. The same files as in the menu, so they are brought up to date first.
set_games() {
  args=''; for a in "$@"; do case $a in --neo|--classic|--apply) args="$args $a";; *) echo "set: --neo, --classic, --apply; not '$a'"; exit 1;; esac; done
  case $args in *--apply*) echo "== settings of the games (APPLY)";; *) echo "== settings of the games (dry-run; add --apply)";; esac
  menu_is_new || return
  send_set || return
  # "end CODE" proves the phone answered to the last: a lost connection must not look like success.
  echo "sh /data/adb/j2me-menu/scripts/j2me-set.sh set$args </dev/null; echo end \$?" | root > "$TMP/out"
  sed '/^end [0-9]*$/d' "$TMP/out"
  case $(grep '^end [0-9]*$' "$TMP/out" | tail -1) in
    "end 0") ;;
    "end "*) n=$(grep -c '^  MISS' "$TMP/out"); [ "$n" -gt 0 ] || n=1; FAIL=$((FAIL+n));;
    *) bad "the phone stopped answering";;
  esac
  echo "  previous settings: on the phone, /data/adb/j2me-menu/state/previous"
}

menu() {
  echo "== games menu"
  send_set && ok "settings script" || return 1
  # A watcher of the older file, if a menu is open now, gives everything back before the file is replaced.
  echo "[ ! -f $MODE ] || sh $MODE off </dev/null" | root >/dev/null
  to_boot scripts/j2me-mode.sh && ok "games mode: no pop-ups over a game, no T9 in the list" || { bad "games mode: $got"; return 1; }
  [ "$(echo 'sh /data/adb/j2me-menu/scripts/j2me-set.sh reports off </dev/null && echo off' | root | tail -1)" = off ] && ok "after an error the emulator asks nothing and sends nothing" || note "the emulator's window about errors stays as it was"
  put scripts/j2me-menu games || return 1
  # An icon on the home screen only for those who have Termux:Widget.
  if [ -z "$(version_of com.termux.widget)" ]; then ok "menu: the command games in Termux"; return; fi
  got=$(termux <<EOF
mkdir -p $U/home/.shortcuts && chmod 700 $U/home/.shortcuts
printf '#!%s/usr/bin/bash\nexec games\n' $U > $U/home/.shortcuts/$ICON && chmod 700 $U/home/.shortcuts/$ICON && echo in-place
EOF
)
  [ "$got" = in-place ] && ok "menu: the command games in Termux, and $ICON in Termux:Widget" || bad "menu: $got"
}

# profiles — for games added by hand in J2ME Loader. One that is there stays: it may carry the owner's changes.
profiles() {
  echo "== profiles"
  if ! adb shell "[ -d $J/templates ]" </dev/null; then
    adb shell am start -n ru.playsoftware.j2meloader/.MainActivity </dev/null >/dev/null 2>&1
    i=0; until adb shell "[ -d $J ]" </dev/null || [ $i -ge 10 ]; do i=$((i+1)); sleep 1; done
  fi
  # uid:gid for the new folder: of templates/, or of the app's files/ when templates/ is not there yet.
  # It goes into a root shell, so only digits are accepted.
  own=$(adb shell "stat -c %u:%g $J/templates 2>/dev/null || stat -c %u:%g $J" </dev/null 2>/dev/null | tr -d '\r')
  [[ $own =~ ^[0-9]+:[0-9]+$ ]] || { todo "Open J2ME Loader once, then run the installer again: it adds four screen profiles"; return; }
  new=''
  for t in $PROFILES; do
    if adb shell "[ -s $J/templates/$t/config.json ]" </dev/null; then ok "$t"; continue; fi
    # Readable for all: without root the folder belongs to the shell, and the emulator only reads it.
    # Through cat: `adb push` may not write into another app's folder.
    adb shell "mkdir -p $J/templates/$t && chmod 755 $J/templates/$t && cat > $J/templates/$t/config.new && chmod 644 $J/templates/$t/config.new" < "config/j2me-templates/$t/config.json"
    # It gets its name only when it is whole: a run that was cut off leaves no half of a profile.
    if adb shell cat "$J/templates/$t/config.new" </dev/null 2>/dev/null | cmp -s - "config/j2me-templates/$t/config.json" && adb shell mv "$J/templates/$t/config.new" "$J/templates/$t/config.json" </dev/null; then ok "$t"; new="$new $t"
    else adb shell "rm -f $J/templates/$t/config.new; rmdir $J/templates/$t" </dev/null 2>/dev/null; bad "profile $t"; fi
  done
  [ -z "$new" ] || [ "$ROOTED" = 0 ] || root <<EOF
cd /data/media/0/Android/data/ru.playsoftware.j2meloader/files/templates && for t in$new; do chown -R $own \$t; chmod 2770 \$t; chmod 660 \$t/config.json; done; chown $own .; chmod 2770 .
EOF
}

saves() {
  R=/data/adb/service.d/j2me-saves.sh; D=/sdcard/Documents/j2me-saves
  case "${1:-}" in
    install)
      echo "== automatic copies of J2ME saves"
      want=$(sha scripts/j2me-saves.sh); to_boot scripts/j2me-saves.sh || { bad "automatic copies — not installed: $got"; return; }
      got=$(root <<EOF
pkill -f $R; setsid sh $R </dev/null >/dev/null 2>&1 &
sleep 1; sha256sum $R | cut -d' ' -f1; pgrep -f $R >/dev/null && echo running
EOF
)
      case $got in *"$want"*running*) ok "installed and running; starts by itself after a reboot";; *) bad "automatic copies — not installed: $got";; esac;;
    now) got=$(echo "sh $R now" | root); case $got in saves-*) ok "$got";; *) bad "no copy made: $got (first: games.sh saves install)";; esac;;
    restore)
      [ -n "${2:-}" ] || { bad "name the copy: games.sh saves shows them"; return; }
      got=$(printf 'sh %s restore %s %s && echo restore-ok\n' "$R" "$(sq "$2")" "$(sq "${3:-}")" | root); echo "$got"
      # A whole line, so no file name in an error can look like it.
      [ "$(printf '%s\n' "$got" | tail -1)" = restore-ok ] && ok "saves are back; those that were there are the newest copy" || bad "not restored";;
    '') echo "== copies in Documents/j2me-saves"; adb shell "ls -lh $D 2>/dev/null" </dev/null | awk '/saves-/ {print "  " $5 "\t" $NF}'
      [ "$(echo "pgrep -f $R >/dev/null && echo yes" | root)" = yes ] && ok "automatic copies are on" || bad "automatic copies are off (games.sh saves install)";;
    *) bad "saves: install, now, restore FILE [GAME]";;
  esac
}


install() {
  START=1
  for a in "$@"; do case $a in --no-start) START=0;; *) echo "install: --no-start; not '$a'"; exit 1;; esac; done
  echo "== phone"; find_root
  echo "== apps"; apps config/apps.tsv
  [ "$ROOTED" = 0 ] || app com.termux "$SHARED/config/apps.tsv"
  profiles
  if [ "$ROOTED" = 1 ] && ready_termux; then
    packages dialog jq unzip && base_install && menu && saves install && { [ $START = 0 ] || start_install games; }
    termux_root
  elif [ "$ROOTED" = 0 ]; then
    note "without root: J2ME Loader and the profiles only. The menu, settings by themselves and copies of saves need Magisk"
  fi
  n=$(adb shell "ls $J/converted 2>/dev/null | wc -l" </dev/null | tr -dc 0-9)
  [ "${n:-0}" -gt 0 ] || todo "Add your games: put the .jar files into Download, open J2ME Loader, tap + . No games come with this project"
  echo; check
  finish
}

# profiles_off — one that differs from ours carries the owner's changes, and stays.
profiles_off() {
  for t in $PROFILES; do
    # config.new is what a run that was cut off left; a folder with nothing else goes with it.
    adb shell "[ ! -e $J/templates/$t/config.new ] || { rm $J/templates/$t/config.new; rmdir $J/templates/$t; }" </dev/null >/dev/null 2>&1
    adb shell cat "$J/templates/$t/config.json" </dev/null 2>/dev/null | cmp -s - "config/j2me-templates/$t/config.json" || continue
    adb shell "rm $J/templates/$t/config.json && rmdir $J/templates/$t" </dev/null && ok "profile $t is gone" || bad "profile $t"
  done
}

uninstall() {
  echo "== uninstall"; find_root
  may_remove || { finish; return; }
  # Without root there were only profiles.
  if [ "$ROOTED" = 0 ]; then profiles_off; finish; return; fi
  if [ "$(echo '[ ! -d /data/adb/j2me-menu ] || echo there' | root)" = there ]; then
    # The settings of the games first, while jq of Termux is still there, and by the script of this release.
    send_set || { finish; return; }
    got=$(root <<'EOF'
sh /data/adb/j2me-menu/scripts/j2me-set.sh undo </dev/null || { echo failed; exit 1; }
rm -rf /data/adb/j2me-menu; [ -e /data/adb/j2me-menu ] || echo gone
EOF
)
    printf '%s\n' "$got" | grep -v '^gone$'
    [ "$(printf '%s\n' "$got" | tail -1)" = gone ] && ok "settings of the games as before" || { bad "stopped: the menu and the copies of saves are still there"; finish; return; }
  fi
  profiles_off   # those of a run that stopped before the menu
  got=$(root <<'EOF'
M=/data/adb/service.d/j2me-mode.sh
if [ -f $M ]; then sh $M off </dev/null && rm -rf $M /data/adb/j2me-mode || { echo "the phone's settings were not given back"; exit 1; }; fi
R=/data/adb/service.d/j2me-saves.sh
pkill -f $R; rm -f $R
# Saves set aside by a restore that was cut off are not ours to remove.
left=''; for x in /data/adb/j2me-saves/kept-* /data/adb/j2me-saves/restore/old/*; do [ ! -e "$x" ] || left=1; done
if [ -n "$left" ]; then echo "  note  left: /data/adb/j2me-saves has saved games of an unfinished restore"; else rm -rf /data/adb/j2me-saves; fi
[ -e $R ] || echo gone
EOF
)
  printf '%s\n' "$got" | grep -v '^gone$'
  [ "$(printf '%s\n' "$got" | tail -1)" = gone ] && ok "automatic copies are off; those made stay in Documents/j2me-saves" || bad "automatic copies: $got"
  if [ -n "$(version_of com.termux)" ]; then
    [ "$(echo "rm -f $U/usr/bin/games $U/home/.shortcuts/$ICON $U/home/.config/j2me-menu/last $U/home/.config/j2me-menu/modes $U/home/.config/j2me-menu/dialogrc $U/home/.config/j2me-menu/dialogrc.list; rmdir $U/home/.shortcuts $U/home/.config/j2me-menu 2>/dev/null; [ -e $U/usr/bin/games ] || echo gone" | termux)" = gone ] && ok "the menu is gone" || bad "the menu is still there"
  fi
  base_remove games qt
  echo "  J2ME Loader stays with your games and saves: removing it would remove them too."
  finish
}

check() {
  echo "== apps"; check_apps config/apps.tsv
  for t in $PROFILES; do adb shell "[ -s $J/templates/$t/config.json ]" </dev/null && ok "profile $t" || bad "profile $t"; done
  echo "  games in J2ME Loader: $(adb shell "ls $J/converted 2>/dev/null | wc -l" </dev/null | tr -dc 0-9)"
  if [ "$(echo 'echo yes' | termux)" != yes ]; then note "no games menu (needs root and Termux)"; return; fi
  in_termux usr/bin/games && { ok "games menu installed"; note "automatic copies of saves are not looked at here, that takes root: games.sh saves"; } || note "no games menu (needs root: install.sh)"
  in_termux usr/bin/qin-start && ok "start screen installed" || note "no start screen (games.sh start install)"
  in_termux usr/bin/qt && ok "tools installed" || note "no tools: https://github.com/morgunovtech/qin-f22pro-toolkit"
}

backup() {
  # The phone must say yes or no itself: its storage is closed until the first unlock, and a cable may come loose.
  there() { adb shell "[ -d $1 ] && echo yes || echo no" </dev/null 2>/dev/null | tr -d '\r'; }
  [ "$(there $J)" = yes ] || { bad "J2ME Loader's folder is not readable: unlock the phone, open J2ME Loader once. Nothing was copied"; finish; return; }
  B="$ROOT/backup/$(date +%Y-%m-%d_%H%M%S)"; mkdir -p "$B"
  echo "== into $B"
  for d in templates data configs shaders; do
    case $(there $J/$d) in yes) ;; no) note "no $d in J2ME Loader"; continue;; *) bad "J2ME $d: the phone did not answer"; continue;; esac
    want=$(adb shell "find $J/$d -type f | wc -l" </dev/null | tr -dc 0-9)
    adb pull "$J/$d" "$B/j2me-$d" >/dev/null 2>&1 </dev/null
    n=$(find "$B/j2me-$d" -type f 2>/dev/null | wc -l | tr -dc 0-9)
    [ "$n" = "$want" ] && ok "J2ME $d: $n files" || bad "J2ME $d: $n of $want files copied"
  done
  adb shell "[ ! -d $J/converted ] || ls $J/converted; echo end" </dev/null 2>/dev/null | tr -d '\r' > "$B/j2me-games.txt"
  if [ "$(tail -1 "$B/j2me-games.txt")" = end ]; then sed -i.bak '$d' "$B/j2me-games.txt" && rm "$B/j2me-games.txt.bak"; ok "list of games"; else bad "list of games"; fi
  note "the games themselves are not copied: keep your .jar files"
  finish
}

case "${1:-}" in
  install) preflight; shift; install "$@";;
  uninstall) preflight; uninstall;;
  check) preflight; check; finish;;
  backup) preflight; backup;;
  set) preflight; shift; set_games "$@"; finish;;
  bench) preflight; bench "${2:-}"; [ "$FAIL" = 0 ];;
  saves) preflight; saves "${2:-}" "${3:-}" "${4:-}"; [ "$FAIL" = 0 ];;
  start) preflight; find_root; [ "${2:-}" = install ] && ! menu_is_new || start games "${2:-}"; finish;;
  *) sed -n '2,14p' scripts/games.sh; exit 1;;
esac
