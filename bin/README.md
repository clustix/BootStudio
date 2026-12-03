# Бинарники уже включены

Ничего скачивать, устанавливать через Termux или компилировать не требуется.

- `ffmpeg`: полностью статический AArch64 ELF для Android 10+ (API 29),
  FFmpeg git ee2eb6c, release build-264 проекта rhythmcache/ffmpeg-android.
- `zip`: полностью статический AArch64 ELF, Info-ZIP 3.0, из проекта
  Magisk-Modules-Repo/zipsigner (osm0sis / topjohnwu).

Точные URL, commit и SHA-256 находятся в `PROVENANCE.json`.
Проверка файлов из этого каталога: `sha256sum -c SHA256SUMS`.
У FFmpeg нет PT_INTERP/DT_NEEDED; внешние .so и окружение Termux не нужны.
Сегменты FFmpeg выровнены на 16 КиБ, zip — на 64 КиБ.
Загрузка и оба режима обработки проверены с этими бинарниками через
qemu-aarch64-static. Монтирование и WebUI проверяются на реальном телефоне.

FFmpeg GPLv3+; уведомление и текст лицензии — в `../licenses/`.
Info-ZIP сохраняет собственную лицензию из `zip -L` в `../licenses/Info-ZIP.txt`.
Исходники FFmpeg: https://github.com/FFmpeg/FFmpeg/tree/ee2eb6c
Рецепт сборки и зависимости: https://github.com/rhythmcache/ffmpeg-android
Исходники Info-ZIP: https://infozip.sourceforge.net/Zip.html
Неизменённые сторонние бинарники включены с указанием происхождения.
