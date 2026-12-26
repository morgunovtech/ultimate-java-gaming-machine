#!/system/bin/sh
# j2me-set.sh — settings of J2ME Loader games. Runs ON THE PHONE as root; the only place where they are decided.
# `scripts/games.sh install` puts it into /data/adb/j2me-menu; the menu and `games.sh set` both call it.
#
#   list [modes]                               installed games: FOLDER <tab> name; with "modes" also <tab> neo or classic,
#                                              empty for a game without settings
#   mode GAME [neo|classic]                    the mode of a game | remember another one: it is written to the settings
#                                              when the game is started. `set` and `play` remember theirs, the last one wins
#   set [--neo|--classic] [--apply] [GAME...]  settings for the games named, or for all (dry-run unless --apply)
#   play neo|classic GAME                      settings for one game, then start it; a game that is open is closed.
#                                              Exit 3: the settings were not written, nothing was started;
#                                              4: started, but it did not stay on the screen
#   play asis GAME                             start it with the settings it has
#   open [which]                               "yes" when a game is open (perhaps behind other windows); with "which" its
#                                              folder on the next line, when Android tells it
#   back | close                               show the game that is open | close it
#   wait                                       until the open game is left. "menu": it ended on the screen (Termux is
#                                              brought back), or Termux is on the screen; "away": it ended in the
#                                              background, and whoever went on to another app stays there;
#                                              "crash": it ended with an error, and Termux is on the screen
#   reports off|on                             the emulator's window that offers to send a report of an error
#   undo                                       every game gets back the settings it had before the first change here
#
# GAME is the name of its folder. Needs unzip and jq (Termux packages).
HERE=$(cd "$(dirname "$0")/.." && pwd) || exit 1
P=ru.playsoftware.j2meloader
F=${J2ME_FILES:-/data/media/0/Android/data/$P/files}
STATE=${J2ME_STATE:-/data/adb/j2me-menu/state}   # previous settings, sizes found
# The path under which the emulator sees its own files.
SEEN=/storage/emulated/0/Android/data/$P/files
SYS=${J2ME_SYS:-/system/bin}   # am and pidof: Termux has others under the same names
PROC=${J2ME_PROC:-/proc}
DATA=${J2ME_DATA:-/data/data/$P}
[ -d /data/data/com.termux/files/usr/bin ] && PATH=/data/data/com.termux/files/usr/bin:/system/bin
export PATH LC_ALL=C
unset LD_PRELOAD LD_LIBRARY_PATH
umask 007
TAB=$(printf '\t')
FAIL=0; APPLY=0; MODE=""

ok()  { printf '  ok    %s\n' "$*"; }
bad() { printf '  MISS  %s\n' "$*"; FAIL=$((FAIL+1)); }
die() { echo "$*" >&2; exit 1; }

is_owner() { case $1 in *[!0-9:]*|*:*:*|:*|*:) return 1;; *:*) return 0;; *) return 1;; esac; }
mine() { chown "$OWN" "$1" && { [ ! -d "$1" ] || chmod 2770 "$1"; } && { [ ! -f "$1" ] || chmod 660 "$1"; }; }

# Screens J2ME games were made for. 128x128 is left out: it is also the usual 3D texture size.
SCREENS=" 128x160 132x176 176x208 176x220 208x208 208x320 240x320 320x240 240x400 400x240 240x432 352x416 416x352 360x640 640x360 480x640 640x480 480x800 800x480 "

# game_size CONF JAR — print "WxH reason"; nothing when the files do not tell.
game_size() {
  # The size the game was drawn for. Nokia's Target-Display-Size (what the phone stretches it to) is not used.
  for k in Nokia-MIDlet-Original-Display-Size MIDlet-Screen-Size SEMC-Screen-Size; do
    s=$(grep -iE "^$k *:" "$1" 2>/dev/null | head -1 | sed -nE 's/^[^:]*:[^0-9]*([1-9][0-9]{1,3})[^0-9]+([1-9][0-9]{1,3})([^0-9].*)?$/\1x\2/p')
    [ -n "$s" ] && { echo "$s manifest"; return; }
  done
  # Bytes 16-23 of a PNG are its width and height. The most frequent screen-sized picture wins; a tie tells nothing.
  unzip -Z1 "$2" 2>/dev/null | grep -iE '^[^-].*\.png$' | while IFS= read -r f; do
    f=$(printf '%s' "$f" | sed 's/[][*?\\]/\\&/g')  # unzip reads a name as a pattern
    unzip -p "$2" "$f" </dev/null 2>/dev/null | od -An -tu1 -j16 -N8 2>/dev/null | awk 'NF==8 {print ((($1*256+$2)*256+$3)*256+$4) "x" ((($5*256+$6)*256+$7)*256+$8)}'
  done | awk -v ok="$SCREENS" 'index(ok, " " $1 " ") {c[$1]++}
    END {for (k in c) if (c[k]>m) {m=c[k]; b=k; t=0} else if (c[k]==m) t=1
         if (m && !t) print b, m " full-screen picture(s)"}'
}

# size_of GAME CONF JAR — game_size, remembered: looking through the pictures takes seconds on the phone.
size_of() {
  key=$(stat -c %s:%Y "$3" 2>/dev/null || stat -f %z:%m "$3")
  if [ "$(sed -n 1p "$STATE/sizes/$1" 2>/dev/null)" = "$key" ]; then sed -n 2p "$STATE/sizes/$1"; return; fi
  s=$(game_size "$2" "$3"); echo "$s"
  [ $APPLY = 0 ] || { mkdir -p "$STATE/sizes" && printf '%s\n%s\n' "$key" "$s" > "$STATE/sizes/$1"; }
}

# known NAME COLUMN — a line of config/j2me-games.tsv: 2 = size, 3 = settings of its own (KEY=VALUE, comma-separated), 4 = filter.
known() { NAME=$1 awk -F '\t' -v c="$2" '!/^#/ && $1 == ENVIRON["NAME"] {print $c; exit}' "$HERE/config/j2me-games.tsv" | tr -d '\r'; }

# tune CONF W H EXTRA — KEY=VALUE lines: the settings that measured best on this phone (docs/J2ME.md).
tune() {
  # On its side only when the game says so: otherwise the keypad is turned against the picture.
  o=2; [ "$2" -gt "$3" ] && grep -qiE '^Nokia-MIDlet-App-Orientation *: *landscape' "$1" 2>/dev/null && o=3
  # The game's own values come last and win.
  printf '%s\n' "ScreenWidth=$2" "ScreenHeight=$3" "Orientation=$o" ScreenScaleType=2 ScreenKeepAspectRatio=false GraphicsMode=1 FpsLimit=30
  printf '%s\n' "$4" | tr ',' '\n' | grep .
}

# look DEX EXCEPTION — the filter for a game: smooth outlines for drawn pictures, plain smoothing for 3D.
look() { case ",$2," in *,sharp,*) echo sharp;; *,smooth,*) echo smooth;; *,soft,*) echo soft;; *,none,*) echo none;; *) grep -qE 'microedition/m3g|mascotcapsule/micro3d' "$1" && echo soft || echo smooth;; esac; }

# edit CONF WANT FILTER — the new settings on stdout. jq reads and writes them, so the result is always valid.
# FILTER "" leaves the picture alone; "none" takes off this toolkit's filters only, the others replace any.
edit() {
  jq -c --rawfile want "$2" --arg f "$3" '
    # The author stays the name these filters came out under: another one would count as changed settings in every game.
    def shader($file; $name): {fragment: $file, vertex: "qin.vsh", name: $name, author: "qin-f22pro-toolkit"};
    ([$want | split("\n")[] | select(. != "") | split("=") | {(.[0]): (.[1] | fromjson)}] | add) as $w
    | if ($w | keys) - (keys + ["ScreenFilter"]) != [] then error("no \(($w | keys) - keys | join(" "))") else . end
    | (.Shader.fragment // "") as $old
    | if $f == "" then .
      else (if $f != "none" or ($old | startswith("qin-")) then del(.Shader) else . end)
        | .ScreenFilter = ($f == "sharp" or $f == "soft")
        | if $f == "sharp" then .Shader = shader("qin-sharp.fsh"; "Qin: Clean pixels")
          elif $f == "smooth" then .Shader = shader("qin-smooth.fsh"; "Qin: Smooth outlines") else . end
      end
    | . + $w' "$1"
}

# diff_of OLD NEW — what changed, in words.
diff_of() {
  jq -rn --slurpfile a "$1" --slurpfile b "$2" '
    def show: if type == "object" then .name // "yes" elif . == null then "none" else tostring end;
    [($a[0] + $b[0] | keys_unsorted[]) as $k | select($a[0][$k] != $b[0][$k]) | "\($k) \($a[0][$k] | show)→\($b[0][$k] | show)"] | join(", ")'
}

# keep GAME FILE — a copy of the settings that are about to change: the first one ever and the last ten.
keep() {
  d="$STATE/previous/$1"; mkdir -p "$d" || return 1
  n=$(date +%Y-%m-%d_%H%M%S); i=0
  while [ -e "$d/$n-$i.json" ]; do i=$((i+1)); done
  cp "$2" "$d/$n-$i.json" && cmp -s "$2" "$d/$n-$i.json" || return 1
  set -- "$d"/*.json; shift
  while [ $# -gt 10 ]; do rm -f "$1"; shift; done
}

# filters — the picture filters go next to the emulator's own.
filters() {
  [ $APPLY = 1 ] || return 0
  [ -d "$F/shaders" ] || { mkdir -p "$F/shaders" && mine "$F/shaders"; } || return 1
  for s in "$HERE"/config/j2me-shaders/*; do
    to="$F/shaders/${s##*/}"; cmp -s "$s" "$to" || { cp "$s" "$to" && mine "$to"; } || return 1
  done
}

# One `ls`, not a loop: printf is a separate program in the phone's shell, 20 ms for every game.
games() { (cd "$F/converted" 2>/dev/null && ls -d -- */res.jar 2>/dev/null) | sed 's|/res\.jar$||'; }

# names — folders on stdin, "FOLDER <tab> name" on stdout; one process for all, or the list would take seconds.
names() {
  DIR="$F/converted" awk '{
    f=ENVIRON["DIR"] "/" $0 "/converted.dex.conf"; t=""
    while (t == "" && (getline l < f) > 0) if (sub(/^MIDlet-Name *: */, "", l)) {gsub(/[\r\t]/, "", l); sub(/ *$/, "", l); t=l; if (t == "") break}
    close(f); print $0 "\t" (t == "" ? $0 : t)}'
}
title() { printf '%s\n' "$1" | names | cut -f2; }

# with_modes — "FOLDER <tab> name" on stdin, the mode added. Remembered, or read from the settings of a game that no script
# here has written: our filter, or the plain one without somebody else's.
with_modes() {
  DIR="$F/configs" KNOWN="$STATE/modes" awk -F '\t' '{
    f=ENVIRON["KNOWN"] "/" $1; m=""; getline m < f; close(f)
    if (m != "neo" && m != "classic") {
      f=ENVIRON["DIR"] "/" $1 "/config.json"; t=""
      while ((getline l < f) > 0) t=t l
      close(f)
      m=t == "" ? "" : t ~ /"fragment" *: *"qin-/ ? "neo" : t ~ /"fragment" *: *"[^"]/ ? "classic" : t ~ /"ScreenFilter" *: *true/ ? "neo" : "classic"
    }
    print $1 "\t" $2 "\t" m}'
}

mode_of() {
  case ${1:-} in ''|*/*|.|..) die "not the name of a game: ${1:-}";; esac
  case ${2:-} in
    '') printf '%s\t\n' "$1" | with_modes | cut -f3;;
    neo|classic) MODE=$2; APPLY=1; remember "$1";;
    *) die "mode GAME [neo|classic]";;
  esac
}

list() {
  [ -d "$F" ] || die "J2ME Loader's folder is not there"
  # Two games of one name are told apart by their folders.
  games | names |
    awk -F '\t' '{g[NR]=$1; t[NR]=$2; c[$2]++} END {for (i=1; i<=NR; i++) print g[i] "\t" (c[t[i]] > 1 && g[i] != t[i] ? t[i] " (" g[i] ")" : t[i])}' |
    sort -f -t "$TAB" -k2 | if [ "$1" = modes ]; then with_modes; else cat; fi
}

# remember GAME — the mode the settings were written in. The settings alone do not tell it: a game may have a filter of its own.
remember() { [ $APPLY = 0 ] || [ -z "$MODE" ] || { mkdir -p "$STATE/modes" && printf '%s\n' "$MODE" > "$STATE/modes/$1"; }; }

# one GAME — settings for one game.
one() {
  g=$1; c="$F/configs/$g"; app="$F/converted/$g"; old=""
  case $g in ''|*/*|.|..) bad "not the name of a game: $g"; return;; esac
  [ -r "$app/res.jar" ] || { bad "$g — game files not readable"; return; }
  if [ -e "$c/config.json" ]; then
    old="$T/old"
    cp "$c/config.json" "$old" 2>/dev/null && jq -e 'type == "object"' "$old" >/dev/null 2>&1 || { bad "$g — its settings are not readable, left as is"; return; }
  fi
  name=$(title "$g")
  size=$(known "$name" 2); why="checked on the phone"
  [ -n "$size" ] || { found=$(size_of "$g" "$app/converted.dex.conf" "$app/res.jar"); size=${found%% *}; why=${found#* }; }
  if [ -z "$size" ]; then
    # Most keypad games were drawn for 240x320; many keep their pictures packed, so the file tells nothing.
    if [ -n "$old" ]; then size=$(jq -r '"\(.ScreenWidth)x\(.ScreenHeight)"' "$old"); why="size unknown, kept"
    else size=240x320; why="size unknown, the usual one — look at the picture"; fi
  fi
  w=${size%x*}; h=${size#*x}
  case $w$h in ''|*[!0-9]*) bad "$g — size '$size' not understood, left as is"; return;; esac
  if [ -n "$old" ]; then src=$old
  else
    min=$w; [ "$h" -lt "$min" ] && min=$h
    if [ "$min" -lt 176 ]; then t=Qin128x160; elif [ "$min" -lt 240 ]; then t=Qin176x220; elif [ "$w" -gt "$h" ]; then t=Qin320x240; else t=QinQVGA; fi
    # The phone's copy of the profile first: it may carry the owner's own changes.
    src="$F/templates/$t/config.json"; jq -e 'type == "object"' "$src" >/dev/null 2>&1 || src="$HERE/config/j2me-templates/$t/config.json"
  fi
  own_set=$(known "$name" 3 | tr -d ' ')
  wrong=$(printf '%s\n' "$own_set" | tr ',' '\n' | grep . | grep -vE '^[A-Za-z0-9]+=(true|false|0|[1-9][0-9]*)$' | tr '\n' ' ')
  [ -z "$wrong" ] || { bad "$g — not understood in config/j2me-games.tsv: ${wrong% }; left as is"; return; }
  tune "$app/converted.dex.conf" "$w" "$h" "$own_set" > "$T/want"
  f=""; [ "$MODE" != classic ] || f=none
  if [ "$MODE" = neo ]; then
    [ -r "$app/converted.dex" ] || { bad "$g — game files not readable"; return; }
    f=$(look "$app/converted.dex" "$(known "$name" 4 | tr -d ' ')")
  fi
  edit "$src" "$T/want" "$f" > "$T/new" 2>"$T/err" && [ -s "$T/new" ] || { bad "$g — settings file not understood ($(head -1 "$T/err" | sed 's/.*): //')), left as is"; return; }
  changed="new settings"; [ -z "$old" ] || changed=$(diff_of "$old" "$T/new")
  [ -n "$changed" ] || { remember "$g"; ok "$g $size ($why)"; return; }
  [ $APPLY = 1 ] || { echo "  would $g: $size ($why): $changed"; return; }
  [ -z "$old" ] || keep "$g" "$old" || { bad "$g — old settings not saved, left as is"; return; }
  # Written aside and moved in place: the emulator never meets half a file.
  if { [ -d "$F/configs" ] || { mkdir "$F/configs" && mine "$F/configs"; }; } && { [ -d "$c" ] || { mkdir "$c" && mine "$c"; }; } && cp "$T/new" "$c/.new" && cmp -s "$T/new" "$c/.new" && mine "$c/.new" && mv "$c/.new" "$c/config.json"
  then remember "$g"; ok "$g: $size ($why): $changed"; else rm -f "$c/.new"; [ -n "$old" ] || rmdir "$c" 2>/dev/null; bad "$g — not written"; fi
}

ready() {
  for x in jq unzip awk; do command -v $x >/dev/null || die "$x not found (in Termux: pkg install $x)"; done
  [ -d "$F" ] || die "J2ME Loader's folder is not there"
  OWN=$(stat -c %u:%g "$F/converted" 2>/dev/null || stat -f %u:%g "$F/converted" 2>/dev/null)
  is_owner "$OWN" || die "no games installed in J2ME Loader"
  T=$(mktemp -d "${TMPDIR:-/data/local/tmp}/j2me-set.XXXXXX") || exit 1
  trap 'rm -rf "$T"' EXIT
}

set_games() {
  while [ $# -gt 0 ]; do case $1 in --neo|--classic) MODE=${1#--};; --apply) APPLY=1;; --) shift; break;; -*) die "set: --neo, --classic, --apply; not '$1'";; *) break;; esac; shift; done
  ready
  [ "$MODE" != neo ] || filters || die "picture filters — not copied"
  if [ $# -gt 0 ]; then for x in "$@"; do one "$x"; done
  else games > "$T/list"; while IFS= read -r x <&3; do one "$x"; done 3< "$T/list"; fi
  [ "$FAIL" = 0 ]
}

# reports off|on — after an error the emulator asks over the menu whether to send a report to its author. Without that
# window it takes the answer for a yes, so what sends the reports goes off first and comes back last.
reports() {
  case $1 in
    off) for c in sender.JobSenderService sender.LegacySenderService dialog.CrashReportDialog; do "$SYS/pm" disable "$P/org.acra.$c" >/dev/null 2>&1 || { reports on; return 1; }; done;;
    on) r=0; for c in dialog.CrashReportDialog sender.JobSenderService sender.LegacySenderService; do "$SYS/pm" enable "$P/org.acra.$c" >/dev/null 2>&1 || r=1; done; return $r;;
    *) die "reports off|on";;
  esac
}
# crashed — the emulator has written a report since the last look. The last one is kept here, not in the emulator.
crashed() {
  c=1
  for r in "$DATA"/app_ACRA-*approved/*.stacktrace; do
    [ -f "$r" ] || continue
    mkdir -p "$STATE" && mv "$r" "$STATE/last-error"; c=0
  done
  return $c
}

is_open() { "$SYS/pidof" $P:midlet >/dev/null; }
which_open() { "$SYS/dumpsys" activity activities 2>/dev/null </dev/null | sed -n "s|.*Intent {.* dat=[^ ]*/converted/\(.*\) cmp=$P/javax.microedition.shell.MicroActivity.*|\1|p" | head -1; }

# stayed — the game has been on the screen for three seconds: it opened, and did not fall at once. Ten seconds to appear.
stayed() {
  i=0; on=0
  while p=$("$SYS/pidof" $P:midlet); do
    if shown "${p%% *}"; then on=$((on+1)); fi
    [ $on -lt 6 ] || return 0
    i=$((i+1)); [ $i -lt 26 ] || return 1
    sleep 0.5
  done
  return 1
}

play() {
  MODE=$1; APPLY=1; g=$2
  case $MODE in
    asis) case $g in */*|.|..) die "not the name of a game: $g";; esac; [ -r "$F/converted/$g/res.jar" ] || die "no such game: $g";;
    neo|classic)
      ready
      [ "$MODE" != neo ] || filters || { bad "picture filters — not copied"; return 3; }
      one "$g"; [ "$FAIL" = 0 ] || return 3;;
    *) die "play neo|classic|asis GAME";;
  esac
  "$SYS/am" force-stop $P
  crashed   # one from before is not about this game
  "$SYS/am" start -a android.intent.action.DEFAULT -n $P/.config.ConfigActivity -d "$SEEN/converted/$g" --es midletName "$(title "$g")" >/dev/null 2>&1
  i=0; until is_open; do i=$((i+1)); [ $i -le 10 ] || { echo "the game did not start"; return 1; }; sleep 1; done
  stayed || return 4
}

# shown PID — its window is on the screen: Android gives such a process the score 0.
shown() { a=''; { read -r a < "$PROC/$1/oom_score_adj"; } 2>/dev/null; [ "$a" = 0 ]; }

termux_shown() { t=$("$SYS/pidof" com.termux) && shown "${t%% *}"; }

home_shown() {
  h=$("$SYS/cmd" package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.HOME 2>/dev/null | tail -1)
  case $h in */*) "$SYS/dumpsys" window | grep mCurrentFocus | grep -qF " ${h%%/*}/";; *) return 1;; esac
}

# Looks twice a second, with next to no work for the processor: the game needs it.
wait_game() {
  # Was the game on the screen; for how many looks it has not been since. One that is gone at the first look ended
  # while nobody looked, perhaps after Home: Termux is not called over that.
  seen=no; off=2; any=no
  while p=$("$SYS/pidof" $P:midlet); do
    [ $any = yes ] || { any=yes; off=0; }
    p=${p%% *}
    while [ -e "$PROC/$p" ]; do
      if shown "$p"; then seen=yes; off=0; else off=$((off+1)); fi
      # A game needs a moment to appear, and one that ends is off the screen a moment before its process is gone.
      if [ $off -ge 20 ] || { [ $seen = yes ] && [ $off -ge 3 ]; }; then
        termux_shown && { echo menu; return; }
      fi
      sleep 0.5
    done
    sleep 0.5   # a game may start another one in its place
  done
  # Termux is right under the game and comes up by itself; so it does when the game never showed itself.
  termux_shown && { echo menu; return; }
  # A game opened again from the recent apps leaves the home screen behind: Termux is called over that, never over
  # another app. A look earlier the game was still there; if not, the owner had left it. (A game that ends within
  # half a second after Home looks the same as one that was left: the menu comes up then.)
  [ $off -le 1 ] && home_shown || { echo away; return; }
  "$SYS/am" start -n com.termux/.app.TermuxActivity >/dev/null 2>&1
  echo menu
}

undo_games() {
  ready
  "$SYS/am" force-stop $P
  D=${F%/Android/data/*}/Documents; a="j2me-settings-$(date +%Y-%m-%d_%H%M%S).tar.gz"
  set -- -C "$F" configs; [ ! -d "$STATE/previous" ] || set -- "$@" -C "$STATE" previous
  mkdir -p "$D" && tar -czf "$T/$a" "$@" && tar -tzf "$T/$a" >/dev/null && cp "$T/$a" "$D/$a" && cmp -s "$T/$a" "$D/$a" || die "today's settings were not saved: nothing changed"
  chown "$(stat -c %u:%g "$D" 2>/dev/null || stat -f %u:%g "$D")" "$D/$a"; chmod 660 "$D/$a"
  echo "  today's settings of the games: Documents/$a"
  games > "$T/list"
  while IFS= read -r g <&3; do
    c="$F/configs/$g/config.json"; [ -f "$c" ] || continue
    # The names are dates: the first one is the oldest.
    set -- "$STATE/previous/$g"/*.json; was=$c; [ ! -f "$1" ] || was=$1
    # The filters are about to go, so no settings may name them.
    jq -c 'if (.Shader.fragment // "") | startswith("qin-") then del(.Shader) else . end' "$was" > "$T/new" 2>/dev/null && [ -s "$T/new" ] || { echo "  note  $g — settings not understood, left as they are"; continue; }
    cmp -s "$T/new" "$c" && continue
    cp "$T/new" "$c.new" && mine "$c.new" && mv "$c.new" "$c" && ok "$g: settings as before" || bad "$g — not written"
  done 3< "$T/list"
}

# undo — for uninstalling. Today's settings, and those that were replaced, go into an archive in Documents first.
undo() {
  APPLY=1; MODE=classic
  reports on || echo "  note  the emulator's window about errors stays off: it comes back when J2ME Loader is installed again"
  # Until the first unlock after a reboot the storage is closed: that is not "no settings".
  [ -d "${F%/data/*}" ] || die "the phone's storage is closed: unlock the phone and run this again"
  if [ -d "$F/configs" ]; then undo_games; else echo "  no settings of games to put back"; fi
  for s in "$HERE"/config/j2me-shaders/*; do rm -f "$F/shaders/${s##*/}"; done
  # A profile that differs from ours carries the owner's changes.
  for t in "$HERE"/config/j2me-templates/*; do
    p="$F/templates/${t##*/}"
    ! cmp -s "$t/config.json" "$p/config.json" || { rm -f "$p/config.json"; rmdir "$p" 2>/dev/null; ok "profile ${t##*/} is gone"; }
  done
  rm -rf "$STATE/modes"
  [ "$FAIL" = 0 ]
}

cmd=${1:-}; [ $# = 0 ] || shift
case $cmd in
  list) list "${1:-}";;
  mode) mode_of "$@";;
  set) set_games "$@";;
  play) [ -n "${2:-}" ] || die "play neo|classic|asis GAME"; play "$1" "$2";;
  open) is_open && { echo yes; [ "${1:-}" != which ] || which_open; };;
  close) "$SYS/am" force-stop $P;;
  back) "$SYS/am" start -n $P/javax.microedition.shell.MicroActivity --activity-single-top >/dev/null 2>&1;;
  wait) w=$(wait_game); if crashed && [ "$w" = menu ]; then echo crash; else echo "$w"; fi;;
  reports) reports "${1:-}";;
  undo) undo;;
  *) die "list [modes] | mode GAME [neo|classic] | set [--neo|--classic] [--apply] [GAME...] | play neo|classic|asis GAME | open [which] | back | close | wait | reports off|on | undo";;
esac
