#!/system/bin/sh
. "$MODPATH/scripts/install-utils.sh"
bs_install_language
[ "$ARCH" = arm64 ] || bs_abort 'Поддерживается только arm64-v8a.' 'Only arm64-v8a is supported.'
[ "${API:-0}" -ge 29 ] || bs_abort 'Нужен Android 10 (API 29) или новее.' 'Android 10 (API 29) or newer is required.'
ui_print 'Boot Studio 1.2.0 · clustix'

set_perm "$MODPATH/module.prop" 0 0 0644
set_perm "$MODPATH/service.sh" 0 0 0755
set_perm_recursive "$MODPATH/scripts" 0 0 0755 0755
set_perm_recursive "$MODPATH/bin" 0 0 0755 0755
for tool in ffmpeg zip; do
  [ -f "$MODPATH/bin/$tool" ] || bs_abort "Отсутствует bin/$tool." "Missing bin/$tool."
done
"$MODPATH/bin/ffmpeg" -version >/dev/null 2>&1 || bs_abort 'FFmpeg не запускается на устройстве.' 'FFmpeg cannot run on this device.'
"$MODPATH/bin/zip" -v >/dev/null 2>&1 || bs_abort 'ZIP не запускается на устройстве.' 'ZIP cannot run on this device.'
OLD=/data/adb/modules/video_bootanim_maker
if [ "$OLD" != "$MODPATH" ] && [ -d "$OLD" ]; then
  [ ! -d "$OLD/tmp/job" ] || bs_abort 'Закончите текущую обработку или удалите прерванную загрузку.' 'Finish the current job or discard the interrupted upload before updating.'
  for dir in backup state system; do
    if [ -d "$OLD/$dir" ]; then
      cp -a "$OLD/$dir" "$MODPATH/" || bs_abort "Не удалось сохранить $dir." "Could not preserve $dir."
    fi
  done
fi
mkdir -p "$MODPATH/state" "$MODPATH/backup" "$MODPATH/tmp"
chmod 700 "$MODPATH/state" "$MODPATH/backup" "$MODPATH/tmp"
bs_check_mount_backend
bs_say 'Откройте WebUI. После применения или сброса анимации перезагрузитесь.' 'Open the WebUI. Reboot after applying or restoring an animation.'
