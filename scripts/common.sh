#!/system/bin/sh
set -eu
umask 077
MODDIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd -P)
STATE="$MODDIR/state"
TMP="$MODDIR/tmp"
JOB="$TMP/job"
mkdir -p "$STATE" "$TMP" "$MODDIR/backup"
chmod 700 "$STATE" "$TMP" "$MODDIR/backup"
fail() { echo "ERROR: $*" >&2; exit 1; }
uint() { case "$1" in ''|*[!0-9]*) return 1;; esac; [ "${#1}" -le 9 ]; }
# Avoid arithmetic octal interpretation, leading zeroes and unbounded values.
number() { uint "$1" || fail "Invalid integer"; case "$1" in 0|[1-9]) ;; 0*) fail "Leading zero";; esac; }
status() { printf '%s\n' "$1" > "$STATE/status.new"; mv -f "$STATE/status.new" "$STATE/status"; }
free_kb() { df -Pk "$MODDIR" | awk 'END {print $4}'; }
space() { k=$(free_kb); uint "$k" && [ "$k" -ge 262144 ] || fail "Less than 256 MiB free"; }
target() {
  # product is represented as system/product for root-manager mounting.
  if [ -f /system/product/media/bootanimation.zip ]; then
    SRC=/system/product/media/bootanimation.zip; REL=system/product/media/bootanimation.zip
  elif [ -f /product/media/bootanimation.zip ]; then
    SRC=/product/media/bootanimation.zip; REL=system/product/media/bootanimation.zip
  elif [ -f /system/media/bootanimation.zip ]; then
    SRC=/system/media/bootanimation.zip; REL=system/media/bootanimation.zip
  else fail "No supported AOSP bootanimation.zip found"; fi
}
check_token() {
  case "${1:-}" in ''|*[!a-f0-9]*) fail "Invalid session";; esac
  [ "${#1}" -eq 32 ] || fail "Invalid session length"
  [ -f "$JOB/token" ] && [ "$(cat "$JOB/token")" = "$1" ] || fail "Session expired"
}

# Shared validation: legacy 7-argument calls mean full source; 9 args include trim ms.
validate_trim() {
  number "$TRIM_START"; number "$TRIM_END"
  if [ "$TRIM_END" -eq 0 ]; then
    [ "$TRIM_START" -eq 0 ] || fail "Trim end is required"
  else
    [ "$TRIM_END" -gt "$TRIM_START" ] || fail "Trim end must be after start"
    [ $((TRIM_END - TRIM_START)) -le 120000 ] || fail "Selected clip exceeds 120 seconds"
  fi
}
ms_seconds() { printf '%d.%03d' "$(( $1 / 1000 ))" "$(( $1 % 1000 ))"; }
