#!/system/bin/sh
# j2me-saves.sh — keeps copies of J2ME Loader's saved games. Runs ON THE PHONE as root:
# `install.sh` puts it into /data/adb/service.d (Magisk starts it at boot).
#
#   (no argument)        copy the saves if they changed and no game is on the screen: looks every
#                        10 minutes, and every minute during a game, so the copy comes soon after it
#   now                  copy at once, even if nothing changed
#   list                 the copies, newest first: FILE <tab> size
#   games FILE           the games in a copy
#   restore FILE [GAME]  put back every game in the copy, or one; what is there now is copied first
#
# Copies: Documents/j2me-saves/saves-DATE.tar.gz, the last 20. Nothing is ever sent anywhere by this script.
M=${J2ME_MEDIA:-/data/media/0}
F=$M/Android/data/ru.playsoftware.j2meloader/files
OUT=$M/Documents/j2me-saves
W=${J2ME_SAVES_WORK:-/data/adb/j2me-saves}
L=${J2ME_SAVES_LOCK:-/dev/j2me-saves.lock}  # in memory: a reboot clears it
KEEP=20
umask 077

die() { echo "$*" >&2; exit 1; }
playing() { pidof ru.playsoftware.j2meloader:midlet >/dev/null; }
# A game left with the Home key stays in memory for hours: it is not being played (0 = on the screen).
on_screen() { p=$(pidof ru.playsoftware.j2meloader:midlet) && [ "$(cat "/proc/${p%% *}/oom_score_adj" 2>/dev/null)" = 0 ]; }

# lock — one copy or restore at a time; a lock left by a process that is gone does not count.
lock() {
  i=0
  until mkdir "$L" 2>/dev/null; do
    p=$(cat "$L/pid" 2>/dev/null); i=$((i+1))
    if [ $i -gt 2 ] && { [ -z "$p" ] || ! kill -0 "$p" 2>/dev/null; }; then rm -rf "$L"; continue; fi
    [ $i -lt 60 ] || { echo "another copy or restore is running"; return 1; }
    sleep 1
  done
  echo $$ > "$L/pid"
}

# state — a fingerprint of every save file, contents included; empty when there are none.
state() {
  l=$(cd "$F" 2>/dev/null && find data -type f ! -path '*/cache/*' -exec sha256sum {} + 2>/dev/null | sort)
  [ -n "$l" ] && printf '%s' "$l" | sha256sum | cut -d' ' -f1
}

copy() {
  s=$(state); [ -n "$s" ] || { echo "no saves"; return 1; }
  mkdir -p "$W" "$OUT" || return 1
  own=$(stat -c %u:%g "$M/Documents"); chown "$own" "$OUT"; chmod u=rwx,g=rwxs,o= "$OUT"
  while n=saves-$(date +%Y-%m-%d_%H%M%S).tar.gz; [ -e "$OUT/$n" ]; do sleep 1; done
  # A copy counts only when it reads back whole; the folder is synced, so it appears there finished.
  (cd "$F" && tar -czf "$W/$n" data) && tar -tzf "$W/$n" >/dev/null || { rm -f "$W/$n"; echo "copy failed"; return 1; }
  cp "$W/$n" "$OUT/.$n.tmp" && cmp -s "$W/$n" "$OUT/.$n.tmp" && chown "$own" "$OUT/.$n.tmp" && chmod 660 "$OUT/.$n.tmp" && mv "$OUT/.$n.tmp" "$OUT/$n"
  r=$?; rm -f "$W/$n" "$OUT/.$n.tmp"
  [ $r = 0 ] || { echo "copy failed"; return 1; }
  # Saves written while the copy was made are not in it: keep the old mark and copy again next time.
  [ "$(state)" = "$s" ] && echo "$s" > "$W/state"
  # Names carry the date, so the oldest come first.
  set -- "$OUT"/saves-*.tar.gz; while [ $# -gt $KEEP ]; do rm -f "$1"; shift; done
  echo "$n"
}

# keep_old DIR — saves that have nowhere to go back to: out of the way of the next restore.
keep_old() {
  k=$W/kept-$(date +%Y-%m-%d_%H%M%S); while [ -e "$k" ]; do k=$k-; done
  mv "$1" "$k" && echo "earlier saves are kept in $k"
}

restore() {
  a=$OUT/${1##*/}; [ -f "$a" ] || die "no such copy: $1"
  only=${2%/}; case $only in */*|.|..) die "not the name of a game: $2";; esac
  playing && die "a game is running: close it first"
  # The folder is synced, so the archive is not trusted: plain files under data/ only. What is checked and
  # unpacked is a private copy: nobody can change it in between.
  t=$W/restore
  # A restore that was cut short may have left the only copy of someone's saves here.
  if [ -n "$(ls -A "$t/old" 2>/dev/null)" ]; then keep_old "$t/old" || die "saves of an interrupted restore are in $t/old: move them first"; fi
  rm -rf "$t"; mkdir -p "$t" && cp "$a" "$t/a.tar.gz" || die "the copy is not readable"
  a=$t/a.tar.gz
  tar -tzf "$a" >/dev/null || die "the copy is damaged"
  tar -tzf "$a" | grep -qE '^/|(^|/)\.\.(/|$)' && die "the copy has paths outside its folder"
  tar -tzf "$a" | grep -qvE '^data(/|$)' && die "the copy has something besides saves"
  tar -tvzf "$a" | grep -qE '^[^-d]| link to | -> ' && die "the copy has links or devices"
  tar -xzf "$a" -C "$t" || { rm -rf "$t"; die "the copy does not unpack"; }
  # A hard link may be listed as a plain file: look again at what came out, before touching owners and rights.
  odd=$(find "$t" ! -type d ! -type f -o -type f -links +1) && [ -z "$odd" ] || { rm -rf "$t"; die "the copy has links or devices"; }
  [ -z "$only" ] || [ -d "$t/data/$only" ] || { rm -rf "$t"; die "no such game in this copy: $only"; }
  # Stopped first, so that the copy of the present saves is the last word on them.
  am force-stop ru.playsoftware.j2meloader
  if [ -n "$(state)" ]; then
    copy >/dev/null && [ "$(state)" = "$(cat "$W/state")" ] || { rm -rf "$t"; die "the present saves were not copied: nothing changed"; }
  fi
  # A freshly installed emulator has no folder for saves yet.
  [ -d "$F/data" ] || { mkdir "$F/data" && chown "$(stat -c %u:%g "$F")" "$F/data" && chmod 2770 "$F/data"; } || { rm -rf "$t"; die "J2ME Loader's folder is not there: open it once"; }
  own=$(stat -c %u:%g "$F/data"); bad=0; count=0
  for g in "$t"/data/*/; do
    g=${g%/}; n=${g##*/}; [ -d "$g" ] || continue; [ -z "$only" ] || [ "$n" = "$only" ] || continue
    chown -R "$own" "$g"; find "$g" -type d -exec chmod 2770 {} +; find "$g" -type f -exec chmod 660 {} +
    # The old folder goes away only after the new one is in place.
    rm -rf "$F/data/.new"; mkdir -p "$t/old"
    if cp -a "$g" "$F/data/.new" && { [ ! -d "$F/data/$n" ] || mv "$F/data/$n" "$t/old/$n"; } && mv "$F/data/.new" "$F/data/$n"; then
      echo "restored: $n"; count=$((count+1)); rm -rf "$t/old"; rm -rf "$F/data/.new"
    else
      # Stop here: the next game would only add to the trouble. Under its own name, so games never mix.
      rm -rf "$F/data/.new"
      if [ -d "$t/old/$n" ]; then { [ ! -e "$F/data/$n" ] && mv "$t/old/$n" "$F/data/$n"; } || keep_old "$t/old"; fi
      echo "NOT restored: $n"; bad=1; break
    fi
  done
  restorecon -R "$F/data" 2>/dev/null
  [ $count -gt 0 ] || { echo "nothing restored"; return 1; }
  return $bad
}

case $1 in
  list) for a in "$OUT"/saves-*.tar.gz; do [ -f "$a" ] && printf '%s\t%s\n' "${a##*/}" "$(du -h "$a" | cut -f1)"; done | sort -r;;
  games) tar -tzf "$OUT/${2##*/}" 2>/dev/null | sed -nE 's|^data/([^/]+)/.*|\1|p' | sort -u;;
  now) lock || exit 1; trap 'rm -rf "$L"' EXIT; copy;;
  restore) [ -n "$2" ] || die "restore FILE [GAME]"; lock || exit 1; trap 'rm -rf "$L"; [ -n "$(ls -A "$W/restore/old" 2>/dev/null)" ] || rm -rf "$W/restore"' EXIT; restore "$2" "$3";;
  '') while :; do
        # The storage appears only after the first unlock. A sleeping phone is not woken for this.
        if on_screen; then sleep 60; continue; fi
        if [ -d "$F/data" ]; then s=$(state); [ -n "$s" ] && [ "$s" != "$(cat "$W/state" 2>/dev/null)" ] && lock >/dev/null && { copy >/dev/null 2>&1; rm -rf "$L"; }; fi
        # Ten minutes, cut short when a game starts.
        i=0; while [ $i -lt 10 ] && ! on_screen; do sleep 60; i=$((i+1)); done
      done;;
  *) die "list | games FILE | now | restore FILE [GAME]";;
esac
