#!/system/bin/sh
. "$(dirname -- "$0")/common.sh"
CMD=${1:-}; shift || true
# Read-only polling never takes the mutation gate.
if [ "$CMD" = snapshot ]; then
  cat "$STATE/status" 2>/dev/null || echo idle
  echo '---PROGRESS---'
  tail -n 16 "$STATE/progress" 2>/dev/null || true
  echo '---LOG---'
  tail -n 100 "$STATE/job.log" 2>/dev/null || true
  exit 0
fi
# Serialize all upload/start/reset actions, including between WebUI windows.
mkdir "$TMP/gate" 2>/dev/null || fail "Another command is running; retry shortly"
trap 'rmdir "$TMP/gate" 2>/dev/null || true' EXIT
trap 'exit 1' HUP INT TERM
case "$CMD" in
  begin)
    [ "$#" -eq 1 ] || fail "Expected file size"
    number "$1"; [ "$1" -gt 0 ] && [ "$1" -le 536870912 ] || fail "Video limit: 512 MiB"
    [ -x "$MODDIR/bin/ffmpeg" ] && [ -x "$MODDIR/bin/zip" ] || fail "Install both binaries first"
    target; space
    mkdir "$JOB" 2>/dev/null || fail "A job exists. Finish it or discard the interrupted upload."
    token=$(od -An -N16 -tx1 /dev/urandom | tr -d ' \n')
    printf '%s\n' "$token" > "$JOB/token"
    printf '%s\n' "$1" > "$JOB/size"
    : > "$JOB/input.video"; : > "$STATE/job.log"; : > "$STATE/progress"
    status uploading
    printf '%s\n' "$token"
    ;;
  append)
    [ "$#" -eq 3 ] || fail "Expected token, offset, base64"
    check_token "$1"; number "$2"
    [ "$(cat "$STATE/status")" = uploading ] || fail "Not uploading"
    [ "$(wc -c < "$JOB/input.video" | tr -d ' ')" -eq "$2" ] || fail "Upload offset mismatch"
    [ "${#3}" -le 32768 ] && [ -n "$3" ] || fail "Chunk too large or empty"
    case "$3" in *[!A-Za-z0-9+/=]*) fail "Invalid base64";; esac
    space
    printf '%s' "$3" | base64 -d > "$JOB/chunk" || fail "Base64 decode failed"
    n=$(wc -c < "$JOB/chunk" | tr -d ' ')
    [ "$n" -gt 0 ] && [ $(( $2 + n )) -le "$(cat "$JOB/size")" ] || fail "Wrong chunk size"
    cat "$JOB/chunk" >> "$JOB/input.video"
    rm -f "$JOB/chunk"
    echo $(( $2 + n ))
    ;;
  start)
    [ "$#" -eq 7 ] || [ "$#" -eq 9 ] || fail "Expected token width height fps scale mode split [trimStartMs trimEndMs]"
    check_token "$1"
    [ "$(cat "$STATE/status")" = uploading ] || fail "Not uploading"
    [ "$(wc -c < "$JOB/input.video" | tr -d ' ')" -eq "$(cat "$JOB/size")" ] || fail "Upload incomplete"
    for value in "$2" "$3" "$4" "$5" "$7"; do number "$value"; done
    [ "$2" -ge 64 ] && [ "$2" -le 4096 ] && [ "$3" -ge 64 ] && [ "$3" -le 4096 ] || fail "Resolution must be 64..4096"
    case "$4" in 24|30|60) ;; *) fail "Invalid FPS";; esac
    case "$5" in 100|75|50) ;; *) fail "Invalid scale";; esac
    case "$6" in loop|split) ;; *) fail "Invalid mode";; esac
    [ "$7" -le 119000 ] || fail "Split out of range"
    TRIM_START=${8:-0}; TRIM_END=${9:-0}
    validate_trim
    if [ "$6" = split ] && [ "$TRIM_END" -gt 0 ]; then
      [ "$7" -gt 0 ] && [ "$7" -lt $((TRIM_END - TRIM_START)) ] || fail "Split outside selected clip"
    fi
    status starting
    # Detached process: no WebView-bound stdout/stderr or stdin handles.
    nohup /system/bin/sh "$MODDIR/scripts/generate.sh" "$@" </dev/null >>"$STATE/job.log" 2>&1 &
    echo started
    ;;
  discard)
    # Explicitly discard an abandoned upload, even after WebView recreation.
    [ -d "$JOB" ] || { echo idle; exit 0; }
    phase=$(cat "$STATE/status" 2>/dev/null || echo unknown)
    case "$phase" in uploading) ;; *) fail "Worker may be active. Reboot to recover an interrupted worker.";; esac
    rm -rf "$JOB"; status idle; echo discarded
    ;;
  reset)
    [ ! -d "$JOB" ] || fail "Finish/discard the current job first"
    # Never overwrite a physical partition. Removing our overlay reveals stock next boot.
    rm -f "$MODDIR/system/product/media/bootanimation.zip" "$MODDIR/system/media/bootanimation.zip"
    status stock
    printf '%s\n' 'Overlay removed. Reboot to reveal the original animation. Backup retained.' > "$STATE/job.log"
    echo stock
    ;;
  *) fail "Unknown command";;
esac
