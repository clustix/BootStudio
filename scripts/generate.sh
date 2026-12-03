#!/system/bin/sh
. "$(dirname -- "$0")/common.sh"
[ "$#" -eq 7 ] || [ "$#" -eq 9 ] || fail "Use control.sh start"
check_token "$1"
[ "$(cat "$STATE/status")" = starting ] || fail "Not scheduled"
# Prevent a second worker even if somebody invokes this script directly.
mkdir "$JOB/worker" 2>/dev/null || fail "Worker already exists"
CHILD=''; MONITOR=''; FINISHED=0; STAGED=''
cleanup() {
  code=$?
  trap - EXIT HUP INT TERM
  if [ -n "$CHILD" ]; then kill "$CHILD" 2>/dev/null || true; wait "$CHILD" 2>/dev/null || true; fi
  if [ -n "$MONITOR" ]; then kill "$MONITOR" 2>/dev/null || true; wait "$MONITOR" 2>/dev/null || true; fi
  [ -z "$STAGED" ] || rm -f "$STAGED"
  if [ "$FINISHED" -ne 1 ]; then
    echo "Generation failed (code $code). Previous animation retained."
    status error
  fi
  rm -rf "$JOB"
  exit "$code"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM
status generating
# Repeat all bounds here; worker arguments must never be trusted.
for v in "$2" "$3" "$4" "$5" "$7"; do number "$v"; done
[ "$2" -ge 64 ] && [ "$2" -le 4096 ] && [ "$3" -ge 64 ] && [ "$3" -le 4096 ] || fail "Resolution out of range"
case "$4" in 24|30|60) ;; *) fail "Invalid FPS";; esac
case "$5" in 100|75|50) ;; *) fail "Invalid scale";; esac
case "$6" in loop|split) ;; *) fail "Invalid mode";; esac
[ "$7" -le 119000 ] || fail "Invalid split"
TRIM_START=${8:-0}; TRIM_END=${9:-0}
validate_trim
W=$(( $2 * $5 / 100 )); H=$(( $3 * $5 / 100 )); FPS=$4; MODE=$6
CUT=$(( ($7 * FPS + 500) / 1000 ))
[ "$MODE" != split ] || [ "$CUT" -gt 0 ] || fail "Intro needs at least one frame"
target; space
DEST="$MODDIR/$REL"
FF="$MODDIR/bin/ffmpeg"; ZIP="$MODDIR/bin/zip"
[ -x "$FF" ] && [ -x "$ZIP" ] || fail "Missing ffmpeg/zip"
# Backup exactly once, before any replacement. Abort on backup failure.
if [ ! -f "$MODDIR/backup/original.zip" ]; then
  [ ! -f "$DEST" ] || fail "Overlay exists without original backup. Disable module and recover backup first."
  cp "$SRC" "$MODDIR/backup/original.zip.new"
  chmod 600 "$MODDIR/backup/original.zip.new"
  mv "$MODDIR/backup/original.zip.new" "$MODDIR/backup/original.zip"
  printf '%s\n' "$SRC" > "$MODDIR/backup/source.txt"
  sha256sum "$MODDIR/backup/original.zip" > "$MODDIR/backup/SHA256SUMS"
fi
mkdir -p "$JOB/frames" "$JOB/archive/part0"
# Bound huge/hostile input duration: 120 s + 1 frame detects overflow.
LIMIT=$((FPS * 120)); MAX=$((LIMIT + 1))
# Only local input is permitted; no nested network/HLS/concat file references.
# A single decode/FPS pass avoids split-seeking gaps and duplicated transition frames.
if [ "$TRIM_END" -gt 0 ]; then
  CLIP_MS=$((TRIM_END - TRIM_START))
  [ "$MODE" != split ] || [ "$7" -lt "$CLIP_MS" ] || fail "Split outside selected clip"
else
  CLIP_MS=120001
fi
# Always cap decoding at the requested duration; legacy full-video mode keeps
# one extra millisecond/frame to detect sources over the 120 s limit.
SEEK=$(ms_seconds "$TRIM_START")
DURATION=$(ms_seconds "$CLIP_MS")
echo "Render ${W}x${H} @ $FPS FPS; trim start=$SEEK, duration=$DURATION seconds."
"$FF" -hide_banner -nostdin -nostats -loglevel warning -y \
  -protocol_whitelist file -threads 2 -ss "$SEEK" -i "$JOB/input.video" -t "$DURATION" \
  -map 0:v:0 -an -sn -dn -vf "fps=$FPS,scale=$W:$H:force_original_aspect_ratio=increase,crop=$W:$H,setsar=1,format=rgb24" \
  -threads 2 -filter_threads 1 -frames:v "$MAX" -start_number 0 \
  -progress "$STATE/progress" "$JOB/frames/%05d.png" &
CHILD=$!
# Guard the disk both while rendering and while ZIP duplicates PNG data.
guarded_wait() {
  (
    elapsed=0
    while kill -0 "$CHILD" 2>/dev/null; do
      k=$(free_kb)
      if ! uint "$k" || [ "$k" -lt 262144 ] || [ "$elapsed" -ge 1800 ]; then
        echo "Resource guard: disk reserve <256 MiB or stage exceeded 30 minutes."
        : > "$JOB/guard_failed"
        kill "$CHILD" 2>/dev/null || true
        exit
      fi
      sleep 1; elapsed=$((elapsed + 1))
    done
  ) &
  MONITOR=$!
  rc=0; wait "$CHILD" || rc=$?
  kill "$MONITOR" 2>/dev/null || true; wait "$MONITOR" 2>/dev/null || true
  CHILD=''; MONITOR=''
  [ "$rc" -eq 0 ] && [ ! -f "$JOB/guard_failed" ] || fail "Processing failed"
}
guarded_wait
N=0
for frame in "$JOB/frames/"*.png; do
  [ -f "$frame" ] || continue
  N=$((N + 1))
done
[ "$N" -gt 0 ] && [ "$N" -le "$LIMIT" ] || fail "No video frames or video exceeds 120 seconds"
if [ "$MODE" = split ]; then
  [ "$CUT" -lt "$N" ] || fail "Split must precede the last frame"
  mkdir "$JOB/archive/part1"
fi
I=0
for frame in "$JOB/frames/"*.png; do
  PART=part0
  if [ "$MODE" = split ] && [ "$I" -ge "$CUT" ]; then PART=part1; fi
  mv "$frame" "$JOB/archive/$PART/"
  I=$((I + 1))
done
# printf writes UTF-8/ASCII, no BOM, LF, and an extra empty line at EOF.
{
  printf '%s %s %s\n' "$W" "$H" "$FPS"
  if [ "$MODE" = split ]; then printf 'p 1 0 part0\np 0 0 part1\n\n'; else printf 'p 0 0 part0\n\n'; fi
} > "$JOB/archive/desc.txt"
echo "Frames: $N. Packaging without compression…"
status packaging
(
  cd "$JOB/archive"
  # Fresh archive only; Info-ZIP required, BusyBox zip is not supported.
  exec "$ZIP" -0 -r -Z store "$JOB/bootanimation.zip" desc.txt part* 
) &
CHILD=$!
guarded_wait
[ -s "$JOB/bootanimation.zip" ] || fail "Empty ZIP output"
space
mkdir -p "$(dirname "$DEST")"
chmod 755 "$MODDIR/system" "$(dirname "$DEST")"
[ ! -d "$MODDIR/system/product" ] || chmod 755 "$MODDIR/system/product"
# Same filesystem rename; old valid animation stays in place until final commit.
STAGED="$DEST.new"
mv "$JOB/bootanimation.zip" "$STAGED"
chmod 644 "$STAGED"
# Use the original file's context; fail if SELinux is enabled and neither method works.
if command -v getenforce >/dev/null 2>&1 && [ "$(getenforce)" != Disabled ]; then
  chcon --reference="$SRC" "$STAGED" 2>/dev/null || chcon u:object_r:system_file:s0 "$STAGED"
fi
mv -f "$STAGED" "$DEST"
STAGED=''
# Remove obsolete location only AFTER the replacement succeeded.
case "$REL" in
  system/product/*) rm -f "$MODDIR/system/media/bootanimation.zip";;
  *) rm -f "$MODDIR/system/product/media/bootanimation.zip";;
esac
echo "Ready: $REL ($(wc -c < "$DEST") bytes). Reboot to apply."
FINISHED=1
status done
