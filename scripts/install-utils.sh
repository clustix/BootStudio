#!/system/bin/sh
# Sourced by customize.sh. Network is used only after an explicit key confirmation.
bs_say() {
  if [ "${BS_LANG:-en}" = ru ]; then ui_print "$1"; else ui_print "$2"; fi
}
bs_abort() {
  if [ "${BS_LANG:-en}" = ru ]; then abort "$1"; else abort "$2"; fi
}
bs_install_language() {
  BS_LANG=en
  bs_locale=$(settings --user current get system system_locales 2>/dev/null | head -n 1)
  case "$bs_locale" in ''|null) bs_locale=$(getprop persist.sys.locale 2>/dev/null);; esac
  [ -n "$bs_locale" ] || bs_locale=$(getprop ro.product.locale 2>/dev/null)
  [ -n "$bs_locale" ] || bs_locale=$(getprop persist.sys.language 2>/dev/null)
  case "$bs_locale" in ru|ru-*|ru_*|ru,*) BS_LANG=ru;; esac
}
bs_prop() { sed -n "s/^$2=//p" "$1/module.prop" 2>/dev/null | head -n 1 | tr -d '\r'; }
bs_is_mount_backend() {
  [ -f "$1/module.prop" ] && [ ! -e "$1/disable" ] && [ ! -e "$1/remove" ] || return 1
  bs_id=$(bs_prop "$1" id | tr '[:upper:]' '[:lower:]')
  case "$bs_id" in
    magic_mount_rs|meta-magic_mount-rs|meta-magic_mount|meta-magicmount|meta-mm|meta-overlay|meta-overlayfs|mountify|hybrid_mount|hybrid-mount|nomount|no_mount) return 0;;
  esac
  # Custom metamodules are accepted if they expose an actual mount hook.
  bs_flag=$(bs_prop "$1" metamodule | tr -d '[:space:]')
  case "$bs_flag" in 1|true) [ -f "$1/metamount.sh" ]; return $?;; esac
  return 1
}
bs_find_mount_backend() {
  # Arguments make fixture testing possible; production uses fixed manager paths.
  if bs_is_mount_backend "$3"; then printf 'active:%s\n' "$(bs_prop "$3" id)"; return 0; fi
  for bs_candidate in "$1"/*; do
    if bs_is_mount_backend "$bs_candidate"; then printf 'installed:%s\n' "$(bs_prop "$bs_candidate" id)"; return 0; fi
  done
  for bs_candidate in "$2"/*; do
    if bs_is_mount_backend "$bs_candidate"; then printf 'pending:%s\n' "$(bs_prop "$bs_candidate" id)"; return 0; fi
  done
  return 1
}
bs_read_mount_choice() (
  # Subshell traps cannot override root manager installer traps.
  bs_eventdir=$1
  bs_deadline_seconds=${2:-45}
  bs_getevent=${3:-/system/bin/getevent}
  mkdir -p "$bs_eventdir" || exit 1
  chmod 700 "$bs_eventdir"
  printf 'skip\n' > "$bs_eventdir/result"
  bs_reader=''; bs_parser=''
  bs_cleanup_keys() {
    [ -z "$bs_reader" ] || kill "$bs_reader" 2>/dev/null || true
    [ -z "$bs_parser" ] || kill "$bs_parser" 2>/dev/null || true
    [ -z "$bs_reader" ] || wait "$bs_reader" 2>/dev/null || true
    [ -z "$bs_parser" ] || wait "$bs_parser" 2>/dev/null || true
    rm -f "$bs_eventdir/events.pipe" "$bs_eventdir/keys" "$bs_eventdir/getevent.err"
  }
  trap bs_cleanup_keys EXIT
  trap 'exit 1' HUP INT TERM
  if [ ! -x "$bs_getevent" ]; then
    bs_say '  Кнопки недоступны: продолжаем без модуля монтирования.' '  Hardware keys unavailable: continuing without a mount backend.'
    exit 0
  fi
  : > "$bs_eventdir/keys"
  mkfifo "$bs_eventdir/events.pipe" || exit 1
  "$bs_getevent" -ql > "$bs_eventdir/events.pipe" 2> "$bs_eventdir/getevent.err" &
  bs_reader=$!
  awk '
    /EV_KEY/ && /[[:space:]]DOWN([[:space:]]|$)/ {
      if (/KEY_VOLUMEUP/) { print "download"; fflush(); }
      else if (/KEY_VOLUMEDOWN/) { print "skip"; fflush(); }
      else if (/KEY_POWER/) { print "confirm"; fflush(); }
    }
  ' < "$bs_eventdir/events.pipe" > "$bs_eventdir/keys" &
  bs_parser=$!
  bs_choice=download
  bs_say '  Выбрано: получить Magic Mount RS.' '  Selected: get Magic Mount RS.'
  bs_say '  Громкость +: получить ZIP; громкость −: установить без него.' '  Volume UP: get ZIP; Volume DOWN: install without it.'
  bs_say '  Короткое нажатие питания: подтвердить выбор.' '  Short POWER press: confirm selection.'
  bs_say '  Через 45 секунд без подтверждения — продолжить без него.' '  After 45 seconds without confirmation: continue without it.'
  bs_deadline=$(( $(date +%s) + bs_deadline_seconds ))
  bs_seen=0
  while [ "$(date +%s)" -lt "$bs_deadline" ]; do
    for bs_key in $(sed -n "$((bs_seen + 1)),\$p" "$bs_eventdir/keys"); do
      bs_seen=$((bs_seen + 1))
      case "$bs_key" in
        download)
          bs_choice=download
          bs_say '  > Получить ZIP Magic Mount RS. Питание — подтвердить.' '  > Get Magic Mount RS ZIP. POWER to confirm.'
          ;;
        skip)
          bs_choice=skip
          bs_say '  > Установить без модуля монтирования. Питание — подтвердить.' '  > Install without a mount backend. POWER to confirm.'
          ;;
        confirm)
          printf '%s\n' "$bs_choice" > "$bs_eventdir/result"
          exit 0
          ;;
      esac
    done
    if ! kill -0 "$bs_reader" 2>/dev/null && ! kill -0 "$bs_parser" 2>/dev/null; then break; fi
    sleep 0.2
  done
  bs_say '  Нет подтверждения: продолжаем без модуля монтирования.' '  No confirmation: continuing without a mount backend.'
)
bs_download_mount_installer() {
  bs_download_dir=$1
  bs_filename=magic_mount_rs-4.2.0-980-arm64.zip
  bs_url=https://github.com/Tools-cx-app/meta-magic_mount-rs/releases/download/v4.2.0/magic_mount_rs-4.2.0-980-arm64.zip
  bs_expected=c993fdf40a47a902e70600ed6f1c2902ef382d71c8b165c6197857d1a6dec074
  bs_temporary="$MODPATH/tmp/$bs_filename.part"
  bs_download_log="$MODPATH/state/mount-download.log"
  bs_fetched=0
  mkdir -p "$MODPATH/tmp" "$MODPATH/state" || return 1
  : > "$bs_download_log"
  if command -v curl >/dev/null 2>&1; then
    if curl -fL --connect-timeout 10 --max-time 60 --retry 1 -o "$bs_temporary" "$bs_url" >> "$bs_download_log" 2>&1; then bs_fetched=1; fi
  fi
  if [ "$bs_fetched" -eq 0 ] && command -v wget >/dev/null 2>&1; then
    if timeout 65 wget -T 20 -O "$bs_temporary" "$bs_url" >> "$bs_download_log" 2>&1; then bs_fetched=1; fi
  fi
  if [ "$bs_fetched" -eq 0 ]; then
    # The bundled static FFmpeg supports HTTPS + raw data demux/mux. This is
    # a byte-for-byte download, not media conversion. No curl binary is bundled.
    if timeout 65 "$MODPATH/bin/ffmpeg" -hide_banner -nostdin -loglevel error -y \
      -rw_timeout 20000000 -protocol_whitelist https,http,tcp,tls \
      -f data -i "$bs_url" -map 0:0 -c copy -f data "$bs_temporary" >> "$bs_download_log" 2>&1; then bs_fetched=1; fi
  fi
  if [ "$bs_fetched" -eq 0 ] || [ ! -s "$bs_temporary" ]; then rm -f "$bs_temporary"; return 1; fi
  bs_actual=$(sha256sum "$bs_temporary" | awk '{print $1}')
  if [ "$bs_expected" != "$bs_actual" ]; then
    printf '%s\n' 'SHA-256 verification failed. Download discarded.' >> "$bs_download_log"
    rm -f "$bs_temporary"; return 1
  fi
  mkdir -p "$bs_download_dir" || { rm -f "$bs_temporary"; return 1; }
  if cp "$bs_temporary" "$bs_download_dir/$bs_filename.partial" && mv -f "$bs_download_dir/$bs_filename.partial" "$bs_download_dir/$bs_filename"; then
    rm -f "$bs_temporary"
    ui_print "  $bs_download_dir/$bs_filename"
    return 0
  fi
  rm -f "$bs_temporary" "$bs_download_dir/$bs_filename.partial"
  return 1
}
bs_check_mount_backend() {
  if [ "${KSU:-}" != true ] && [ "${APATCH:-}" != true ] && [ -n "${MAGISK_VER_CODE:-}" ]; then
    bs_say '  Magisk: встроенное монтирование.' '  Magisk: built-in mounting is available.'
    return 0
  fi
  if bs_found=$(bs_find_mount_backend /data/adb/modules /data/adb/modules_update /data/adb/metamodule); then
    bs_say "  Найден модуль монтирования: $bs_found" "  Mount backend detected: $bs_found"
    case "$bs_found" in pending:*) bs_say '  Для активации нужна перезагрузка.' '  Reboot to activate the pending backend.';; esac
    printf '%s\n' "$bs_found" > "$MODPATH/state/mount-backend"
    return 0
  fi
  bs_say '  Модуль монтирования не найден или отключён.' '  No enabled mount backend was found.'
  bs_say '  Без него видео можно обработать, но подмена может не примениться.' '  You can render without it, but the animation override may not apply.'
  bs_say '  Можно скачать Magic Mount RS с GitHub.' '  You can download Magic Mount RS from GitHub.'
  bs_say '  Скачивание начнётся только после подтверждения. Нужен интернет.' '  Download starts only after confirmation. Internet is required.'
  if bs_read_mount_choice "$MODPATH/tmp/installer-keys"; then
    bs_result=$(cat "$MODPATH/tmp/installer-keys/result" 2>/dev/null)
  else bs_result=skip; fi
  if [ "$bs_result" = download ]; then
    bs_say '  Скачиваем Magic Mount RS с GitHub…' '  Downloading Magic Mount RS from GitHub…'
    if bs_download_mount_installer /sdcard/Download; then
      bs_say '  После завершения установите этот ZIP отдельно через root-менеджер.' '  After this installation, install that ZIP separately in your root manager.'
      printf 'installer_downloaded\n' > "$MODPATH/state/mount-backend"
    else
      bs_say '  Скачивание или сохранение не удалось. Продолжаем без него. Страница:' '  Download or save failed. Continuing without it. Download page:'
      ui_print '  https://github.com/Tools-cx-app/meta-magic_mount-rs/releases/latest'
      printf 'missing\n' > "$MODPATH/state/mount-backend"
    fi
  else
    bs_say '  Продолжаем установку без модуля монтирования.' '  Continuing installation without a mount backend.'
    printf 'skipped\n' > "$MODPATH/state/mount-backend"
  fi
  rm -rf "$MODPATH/tmp/installer-keys"
}
