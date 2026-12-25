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

# --- the menu stays under the game. `dialog` answers from a list, the root part is a stand-in
export N=$T/menu; mkdir -p "$N/bin" "$N/home"; cp scripts/j2me-menu "$N/"
cat > "$N/qin-root.sh" <<'C'
SCREEN=screen; root_open() { :; }
root() { echo "$*" >> "$N/log"; case "$*" in "-c "*) echo yes;; *" list") printf 'g1\tGame\n';; *" wait") cat "$N/left";; esac; }
C
cat > "$N/bin/dialog" <<'C'
#!/bin/sh
case "$*" in *--menu*) sed -n 1p "$N/keys"; sed 1d "$N/keys" > "$N/keys.new"; mv "$N/keys.new" "$N/keys";; esac
C
printf '#!/bin/sh\n' > "$N/bin/clear"; chmod +x "$N/bin/"*
# menu LEFT KEY... — the end of the menu and how many times it showed the list
menu() { echo "$1" > "$N/left"; shift; printf '%s\n' "$@" > "$N/keys"; : > "$N/log"; HOME=$N/home PATH=$N/bin:$PATH QIN_START=1 QIN_ROOT='' J2ME_SET=set bash "$N/j2me-menu" > /dev/null; echo "$? $(grep -c '^set list' "$N/log")"; }
is "menu: back in the list after the game" "$(menu menu 0 classic exit)" "0 2"
is "menu: the screen may turn during the game, not after it" "$(grep -E 'as-was|wait|upright' "$N/log" | tr '\n' ,)" "screen upright,screen as-was,set wait,screen upright,"
is "menu: ends when the game ended behind another app" "$(menu away 0 classic exit)" "10 1"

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
