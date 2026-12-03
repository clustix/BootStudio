#!/system/bin/sh
MODDIR=${0%/*}
rm -rf "$MODDIR/tmp/job" "$MODDIR/tmp/gate"
rm -f "$MODDIR/system/product/media/bootanimation.zip.new" "$MODDIR/system/media/bootanimation.zip.new"
mkdir -p "$MODDIR/state"
case "$(cat "$MODDIR/state/status" 2>/dev/null)" in
  starting|generating|packaging|uploading)
    echo error > "$MODDIR/state/status"
    echo 'Interrupted by reboot. Temporary files cleared; last committed animation retained.' >> "$MODDIR/state/job.log"
    ;;
esac
