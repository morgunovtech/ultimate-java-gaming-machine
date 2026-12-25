#!/bin/bash
# Checks that need no phone. The settings script runs here on made-up games; `adb` is a stand-in.
cd "$(dirname "$0")/.." || exit 1
T=$(mktemp -d) || exit 1; trap 'rm -r "${T:?}"' EXIT
F=0
is() { if [ "$2" = "$3" ]; then echo "ok    $1"; else echo "FAIL  $1: got '$2', want '$3'"; F=1; fi; }

# --- settings: change, then undo
export J2ME_FILES="$T/sd/Android/data/ru.playsoftware.j2meloader/files" J2ME_STATE="$T/state" J2ME_SYS="$T/bin" TMPDIR="$T"
mkdir -p "$T/bin" "$J2ME_FILES/shaders" "$J2ME_FILES/data/old"
printf '#!/bin/sh\nexit 0\n' > "$T/bin/am"; cp "$T/bin/am" "$T/bin/pidof"; chmod +x "$T/bin/"*
for g in old new; do
  mkdir -p "$J2ME_FILES/converted/$g" "$J2ME_FILES/configs"
  printf 'MIDlet-Name: %s\nNokia-MIDlet-Original-Display-Size: 176,208\n' $g > "$J2ME_FILES/converted/$g/converted.dex.conf"
  echo x > "$J2ME_FILES/converted/$g/converted.dex"; echo x > "$J2ME_FILES/converted/$g/res.jar"
done
mkdir -p "$J2ME_FILES/configs/old" "$J2ME_FILES/templates/QinQVGA"
jq '.ScreenWidth = 111' config/j2me-templates/QinQVGA/config.json > "$J2ME_FILES/configs/old/config.json"
cp config/j2me-templates/QinQVGA/config.json "$J2ME_FILES/templates/QinQVGA/"; mkdir -p "$J2ME_FILES/templates/Qin128x160" "$J2ME_FILES/configs/broken" "$J2ME_FILES/converted/broken"; echo "{}" > "$J2ME_FILES/templates/Qin128x160/config.json"
: > "$J2ME_FILES/configs/broken/config.json"; echo x > "$J2ME_FILES/converted/broken/res.jar"
echo save > "$J2ME_FILES/data/old/rms"; echo mine > "$J2ME_FILES/shaders/mine.fsh"
before=$(jq -cS . "$J2ME_FILES/configs/old/config.json")
sh scripts/j2me-set.sh set --neo --apply > "$T/out" && { echo "FAIL  a broken settings file was not reported"; F=1; }
is "settings changed" "$(jq -r '"\(.ScreenWidth) \(.Shader.fragment)"' "$J2ME_FILES/configs/old/config.json")" "176 qin-smooth.fsh"
sh scripts/j2me-set.sh set --classic --apply > /dev/null; sh scripts/j2me-set.sh set --neo --apply > /dev/null
sh scripts/j2me-set.sh undo > "$T/out" || { cat "$T/out"; F=1; }
is "undo: the first settings are back" "$(jq -cS . "$J2ME_FILES/configs/old/config.json")" "$before"
is "undo: a game without earlier settings keeps its own, without our filter" "$(jq -r '"\(.ScreenWidth) \(.Shader)"' "$J2ME_FILES/configs/new/config.json")" "176 null"
is "undo: only the owner's filter is left" "$(ls "$J2ME_FILES/shaders")" mine.fsh
is "undo: our profile is gone, the changed one stays" "$(ls "$J2ME_FILES/templates")" Qin128x160
is "undo: saves are not touched" "$(cat "$J2ME_FILES/data/old/rms")" save
is "undo: an archive of the settings" "$(tar -tzf "$T"/sd/Documents/j2me-settings-*.tar.gz | grep -c 'configs/old/config.json$')" 1

# --- undo when no game has settings yet: filters and profiles go all the same
E=$T/empty/Android/data/x/files; mkdir -p "$E/shaders" "$E/templates"; cp config/j2me-shaders/* "$E/shaders/"; cp -R config/j2me-templates/* "$E/templates/"
J2ME_FILES=$E sh scripts/j2me-set.sh undo > /dev/null; is "undo without settings of games" "$? $(find "$E" -type f | wc -l | tr -d ' ')" "0 0"

J2ME_FILES=$T/closed/Android/data/x/files sh scripts/j2me-set.sh undo > /dev/null 2>&1; is "undo: a closed storage is a failure" "$?" 1

# --- leaving a game. Time is a stand-in: each `sleep` takes the next line of the plan, "GAME TERMUX" — their scores, "-" is gone
export W=$T/wait; mkdir -p "$W/bin" "$W/proc"
cat > "$W/bin/sleep" <<'C'
#!/bin/sh
read -r g t < "$W/plan" || { echo "the plan is over" >&2; kill "$PPID"; exit 1; }
sed 1d "$W/plan" > "$W/plan.new"; mv "$W/plan.new" "$W/plan"
put() { rm -rf "$W/proc/$1"; [ "$2" = - ] || { mkdir "$W/proc/$1"; echo "$2" > "$W/proc/$1/oom_score_adj"; }; }
put 11 "$g"; put 22 "$t"
C
cat > "$W/bin/pidof" <<'C'
#!/bin/sh
case $1 in *:midlet) p=11;; *) p=22;; esac; [ -d "$W/proc/$p" ] && echo $p
C
cat > "$W/bin/am" <<'C'
#!/bin/sh
echo "$*" >> "$W/am"
C
chmod +x "$W/bin/"*
printf '#!/bin/sh\necho priority=0; echo home.app/.Main\n' > "$W/bin/cmd"
cat > "$W/bin/dumpsys" <<'C'
#!/bin/sh
cat "$W/front"
C
chmod +x "$W/bin/"*
# left PLAN... — what `wait` says, and how many times it called Termux
left() { printf '%s\n' "$@" > "$W/plan"; : > "$W/am"; echo "mCurrentFocus=Window{1 u0 ${FRONT:-home.app/.Main}}" > "$W/front"; PATH=$W/bin:$PATH sleep; echo "$(PATH=$W/bin:$PATH J2ME_SYS=$W/bin J2ME_PROC=$W/proc sh scripts/j2me-set.sh wait) $(grep -c TermuxActivity "$W/am")"; }
is "wait: the game ended on the screen" "$(left '900 0' '0 200' '0 200' '- 0' '- 0')" "menu 0"
is "wait: its window went a moment before it" "$(left '0 200' '700 0' '- 0' '- 0')" "menu 0"
is "wait: Termux did not come up by itself" "$(left '0 200' '0 200' '- 200' '- 200')" "menu 1"
is "wait: ended at once, another app is on the screen" "$(FRONT=other.app/.Main left '0 200' '700 200' '- 200' '- 200')" "away 0"
is "wait: the game never showed itself" "$(left '900 0' '900 0' '900 0' '900 0' '900 0' '900 0' '- 0' '- 0')" "menu 0"
is "wait: left with Home, ended at once" "$(left '0 200' '700 200' '700 200' '- 200' '- 200')" "away 0"
is "wait: left with Home, ended later" "$(left '0 200' '700 200' '700 200' '700 200' '700 200' '700 200' '- 200' '- 200')" "away 0"
is "wait: left with Home, then Termux was opened" "$(left '0 200' '700 200' '700 200' '700 200' '700 0' '700 0')" "menu 0"
is "wait: Home, back into the game, ended there" "$(left '0 200' '700 200' '700 200' '700 200' '700 200' '700 200' '0 200' '- 0' '- 0')" "menu 0"
is "wait: one game started another" "$(left '0 200' '- 0' '0 200' '- 0' '- 0')" "menu 0"

# --- the emulator's reports. `pm` keeps what is off, one line for each part
R=$T/reports; mkdir -p "$R/bin"; : > "$R/off"
cat > "$R/bin/pm" <<'C'
#!/bin/sh
echo "$1 ${2##*.}" >> "$R/log"
[ "$1 ${2##*.}" != "${FAILS:-}" ] || exit 1
grep -v "^${2##*.}$" "$R/off" > "$R/new"; [ "$1" != disable ] || echo "${2##*.}" >> "$R/new"; mv "$R/new" "$R/off"
C
chmod +x "$R/bin/pm"; export R
reports() { : > "$R/log"; J2ME_SYS=$R/bin sh scripts/j2me-set.sh reports "$1"; echo "$? $(wc -l < "$R/off" | tr -d ' ') $(sed -n "${2}p" "$R/log")"; }
is "reports off: the window goes last, or a report is sent unasked" "$(reports off '$')" "0 3 disable CrashReportDialog"
is "reports on: the window comes first" "$(reports on 1)" "0 0 enable CrashReportDialog"
is "reports off: a part that does not go off brings all back" "$(FAILS='disable CrashReportDialog' reports off 1)" "1 0 disable JobSenderService"

# --- the menu stays under the game. `dialog` answers from a list, the root part is a stand-in
export N=$T/menu; mkdir -p "$N/bin" "$N/home"; cp scripts/j2me-menu "$N/"
cat > "$N/qin-root.sh" <<'C'
SCREEN=screen; root_open() { :; }
root() { echo "$*" >> "$N/log"; case "$*" in "-c "*) echo yes;; *" list") printf 'g1\tGame\n';; *" wait") cat "$N/left";; esac; }
C
# shellcheck disable=SC2016
printf '#!/bin/sh\necho "dialog $*" >> "$N/log"\n' > "$N/bin/dialog"
printf '#!/bin/sh\n' > "$N/bin/clear"; chmod +x "$N/bin/"*
# menu LEFT KEYS — the end of the menu and how many times it showed the list
DOWN=$'\033[B'
menu() { echo "$1" > "$N/left"; printf '%s' "$2" > "$N/keys"; rm -rf "${N:?}/home"; mkdir "$N/home"; : > "$N/log"; HOME=$N/home PATH=$N/bin:$PATH QIN_START=1 QIN_ROOT='' J2ME_SET=set bash "$N/j2me-menu" < "$N/keys" > /dev/null; echo "$? $(grep -c '^set list' "$N/log")"; }
is "menu: back in the list after the game" "$(menu menu $'\n\n'"$DOWN$DOWN"$'\n')" "0 2"
is "menu: the screen stays upright under the game" "$(grep -E 'as-was|wait|upright' "$N/log" | tr '\n' ,)" "screen upright,set wait,screen upright,"
is "menu: ends when the game ended behind another app" "$(menu away "4"$'\n\n')" "10 1"
is "menu: the phone's settings are given back at the end" "$(grep -c 'mode.sh watch' "$N/log") $(tail -1 "$N/log" | grep -c 'mode.sh off')" "2 1"
is "menu: a game that failed is named so, and the list is back" "$(menu crash "4"$'\n\n'"0$DOWN$DOWN"$'\n') $(grep -c '^dialog.*error' "$N/log")" "0 2 1"

# --- games mode: settings of the phone are kept once, and given back
export G=$T/mode; mkdir -p "$G/bin" "$G/set" "$G/proc"
cat > "$G/bin/settings" <<'C'
#!/bin/sh
f=$G/set/$3
case $1 in get) cat "$f" 2>/dev/null || echo null;; put) [ -e "$G/refuse" ] || echo "$4" > "$f";; delete) rm -f "$f";; esac
C
cat > "$G/bin/ime" <<'C'
#!/bin/sh
case $1 in set) [ ! -e "$G/slow" ] || { rm "$G/slow"; /bin/sleep 0.5; }; echo "$2" > "$G/set/default_input_method";; list) cat "$G/imes";; esac
C
# shellcheck disable=SC2016
printf '#!/bin/sh\ncat "$G/dnd"\n' > "$G/bin/dumpsys"
# shellcheck disable=SC2016
printf '#!/bin/sh\ncase $3 in priority) echo 1;; *) echo 0;; esac > "$G/set/zen_mode"\n' > "$G/bin/cmd"
# shellcheck disable=SC2016
printf '#!/bin/sh\ncase $1 in *:midlet) p=11;; *) p=22;; esac; [ -d "$G/proc/$p" ] && echo $p\n' > "$G/bin/pidof"
# Each `sleep` takes the next line of the plan: the scores of the game and of Termux, or "end" — the menu is gone.
# Waiting for the lock is a real one.
cat > "$G/bin/sleep" <<'C'
#!/bin/sh
[ "${1:-}" != 0.1 ] || exec /bin/sleep 0.1
(cd "$G/set" && for k in heads_up_notifications_enabled screen_off_timeout default_input_method zen_mode; do cat $k 2>/dev/null || echo null; done | tr '\n' ' '; echo) >> "$G/seen"
cat "$G/set/screen_brightness_mode" >> "$G/bright"
read -r g t < "$G/plan" || g=end
sed 1d "$G/plan" > "$G/plan.new"; mv "$G/plan.new" "$G/plan"
[ "$g" != end ] || { rm -rf "$G/proc/33"; exit 0; }
put() { rm -rf "$G/proc/$1"; [ "$2" = - ] || { mkdir "$G/proc/$1"; echo "$2" > "$G/proc/$1/oom_score_adj"; }; }
put 11 "$g"; put 22 "$t"
C
chmod +x "$G/bin/"*
mode() { PATH=$G/bin:$PATH J2ME_SYS=$G/bin J2ME_PROC=$G/proc J2ME_MODE_STATE=$G/state QIN_SCREEN=$G/screen sh scripts/j2me-mode.sh "$@"; }
T9=io.github.sspanak.tt9/.ime.TraditionalT9; PY=com.duoqin.pinyin/.PinyinIME
dnd() { echo "    mConfig=allow(alarms=$1,media=true,system=false,calls=true,callsFrom=$2,repeatCallers=true)" > "$G/dnd"; }
phone() { rm -rf "$G/set" "$G/state" "$G/refuse"; mkdir -p "$G/set" "$G/proc/33"; echo 60000 > "$G/set/screen_off_timeout"; echo $T9 > "$G/set/default_input_method"; echo 0 > "$G/set/zen_mode"; echo 1 > "$G/set/screen_brightness_mode"; printf '%s\n' $T9 $PY > "$G/imes"; dnd true stars; : > "$G/seen"; }
now() { for k in heads_up_notifications_enabled hide_error_dialogs screen_off_timeout default_input_method zen_mode; do cat "$G/set/$k" 2>/dev/null || echo null; done | tr '\n' ' '; }
follow() { printf '%s\n' "$@" end > "$G/plan"; PATH=$G/bin:$PATH sleep; : > "$G/seen"; mode follow 33; }
AS_BEFORE="null null 60000 $T9 0 "
phone; follow '- 0' '900 200' '0 200' '0 200' '- 0'
is "mode: the list, the game, the list" "$(uniq "$G/seen" | tr '\n' ,)" "0 60000 $PY 0 ,0 1800000 $T9 0 ,0 60000 $PY 0 ,"
is "mode: all is back when the menu is gone" "$(now)$(ls "$G/state")" "$AS_BEFORE"
# shellcheck disable=SC2016
echo 'echo "screen $1" >> "$G/seen"' > "$G/screen"
phone; follow '- 0' '- 200' '- 200' '- 200' '- 200' '- 200'
is "mode: and the screen turns there" "$(grep -c 'screen as-was' "$G/seen")" 1
is "mode: all is back while something else is on the screen" "$(tail -1 "$G/seen")" "null 60000 $T9 0 "
phone; follow '- 0' '- 200' '- 200' '- 200' '- 200' '- 0' '- 0'
is "mode: in the list again: quiet, and upright" "$(grep '^screen' "$G/seen" | tr '\n' ,)$(tail -1 "$G/seen")" "screen as-was,screen upright,0 60000 $PY 0 "
phone; dnd false anyone; follow '- 0' '- 0'; is "mode: an alarm that would not ring: no" "$(tail -1 "$G/seen")" "0 60000 $PY 0 "
phone; dnd true anyone; follow '- 0' '- 0'; is "mode: not to be disturbed, when every call comes through" "$(tail -1 "$G/seen")$(now)" "0 60000 $PY 1 $AS_BEFORE"
phone; echo $T9 > "$G/imes"; follow '- 0' '- 0'; is "mode: without the plain keyboard T9 stays" "$(tail -1 "$G/seen")" "0 60000 $T9 0 "
phone; mkdir "$G/state"; printf '%s\n' 'global heads_up_notifications_enabled 1 0' 'system screen_off_timeout 60000 1800000' > "$G/state/was"; echo 0 > "$G/set/heads_up_notifications_enabled"; echo 30000 > "$G/set/screen_off_timeout"
echo "77 33" > "$G/state/watcher"; printf '#!/bin/sh\necho 1\n' > "$G/bin/getprop"; chmod +x "$G/bin/getprop"; mode
is "mode: a reboot gives back the rest; the owner's later choice stays" "$(now)$(ls "$G/state")" "1 null 30000 $T9 0 "
mkdir -p "$G/state"; echo 'system screen_off_timeout 60000 1800000' > "$G/state/was"; echo 1800000 > "$G/set/screen_off_timeout"; : > "$G/refuse"; mode off; r=$?
is "mode: refused by the phone: said, and the record stays" "$r $(cat "$G/state/was")" "1 system screen_off_timeout 60000 1800000"
rm "$G/refuse"; echo "77 33" > "$G/state/watcher"; mode off 34; is "mode: another menu's end changes nothing" "$(cat "$G/set/screen_off_timeout")" 1800000
mode off 33; is "mode: its own does" "$(cat "$G/set/screen_off_timeout")" 60000
phone; : > "$G/slow"; printf '%s\n' '- 0' '- 0' > "$G/plan"; PATH=$G/bin:$PATH sleep; mode follow 33 & i=0
while [ -e "$G/slow" ] && [ $i -lt 100 ]; do i=$((i+1)); /bin/sleep 0.05; done
mode off 33; r=$?; wait $!; is "mode: the menu closes in the middle of a change: all is back" "$r $(now)$(ls "$G/state")" "0 $AS_BEFORE"
phone; mkdir -p "$G/state"; echo "system screen_off_timeout 60000 1800000" > "$G/state/was"; echo > "$G/set/screen_off_timeout"; mode off; r=$?
echo 1800000 > "$G/set/screen_off_timeout"; mode off; is "mode: no answer from the phone: the record waits" "$r $? $(cat "$G/set/screen_off_timeout")" "1 0 60000"
mkdir -p "$G/proc/77"; echo j2me-mode.sh > "$G/proc/77/cmdline"; echo "77 33" > "$G/state/watcher"
# shellcheck disable=SC2016
printf '#!/bin/sh\necho "$*" >> "$G/started"\n' > "$G/bin/setsid"; chmod +x "$G/bin/setsid"; : > "$G/started"
mode watch 33; mode watch 34; i=0; until grep -q "follow 34" "$G/started" || [ $i -ge 100 ]; do i=$((i+1)); /bin/sleep 0.05; done; is "mode: one watcher for a menu, another menu gets its own" "$(sed 's/.* follow/follow/' "$G/started")" "follow 34"
rm -r "$G/proc/77" "$G/state/watcher"

phone; : > "$G/bright"; follow '- 0' '900 200' '0 200'
is "mode: brightness is not automatic, then it is again" "$(sort -u "$G/bright" | tr '\n' ' ')$(cat "$G/set/screen_brightness_mode")" "0 1 1"

# --- saves: restore into an emulator that has saved nothing yet, then over saves that are there
M=$T/media; X=$M/Android/data/ru.playsoftware.j2meloader/files; mkdir -p "$X" "$M/Documents/j2me-saves" "$T/a/data/game" "$T/sbin"
echo old > "$T/a/data/game/rms"; tar -czf "$M/Documents/j2me-saves/saves-1.tar.gz" -C "$T/a" data
printf '#!/bin/sh\nexit 1\n' > "$T/sbin/pidof"; printf '#!/bin/sh\nexit 0\n' > "$T/sbin/am"; cp "$T/sbin/am" "$T/sbin/restorecon"
printf '#!/bin/sh\necho "%s"\n' "$(id -u):$(id -g)" > "$T/sbin/stat"; chmod +x "$T/sbin/"*
back() { PATH="$T/sbin:$PATH" J2ME_MEDIA=$M J2ME_SAVES_WORK=$T/work J2ME_SAVES_LOCK=$T/lock sh scripts/j2me-saves.sh restore saves-1.tar.gz > "$T/out" 2>&1; }
back; is "saves: restored where there was no folder" "$? $(cat "$X/data/game/rms")" "0 old"
echo new > "$X/data/game/rms"; back; is "saves: restored, the present ones copied first" "$? $(cat "$X/data/game/rms") $(for a in "$M"/Documents/j2me-saves/saves-2*; do tar -xzOf "$a" data/game/rms; done)" "0 old new"

# --- files of the other project: a changed one is refused
c=$(sed -n 's/^commit //p' config/toolkit.pin)
is "pin: a full commit" "${#c}" 40
is "pin: every file has a SHA-256" "$(grep -cE '^[0-9a-f]{64}  (scripts|config)/[a-z.-]+$' config/toolkit.pin)" "$(grep -cvE '^(#|commit |$)' config/toolkit.pin)"
mkdir "$T/copy" && cp -R config scripts "$T/copy/"
sed 's/^[0-9a-f]\{64\}/0000000000000000000000000000000000000000000000000000000000000000/' config/toolkit.pin > "$T/copy/config/toolkit.pin"
cat > "$T/bin/curl" <<'C'
#!/bin/sh
while [ $# -gt 0 ]; do [ "$1" != -o ] || { shift; echo changed > "$1"; }; shift; done
C
cp "$T/bin/curl" "$T/bin/adb"; chmod +x "$T/bin/"*
out=$(PATH="$T/bin:$PATH" bash "$T/copy/scripts/games.sh" check); is "a changed file is refused" "$? ${out%%:*}" "2 REFUSED"
is "apps: name, version, https, SHA-256" "$(grep -v '^#' config/apps.tsv | grep -cvE $'^[a-z0-9_.]+\t[^\t]+\t[^\t]+\thttps://[^\t]+\t[0-9a-f]{64}$')" 0
exit $F
