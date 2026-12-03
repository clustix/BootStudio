'use strict';
// Russian is used for ru-* locales. English is the fallback for all others.
const ENGLISH = {
  "ВИДЕО → БУТАНИМАЦИЯ": "VIDEO → BOOT ANIMATION",
  "Новая анимация": "New animation",
  "Выбери момент, который встречает тебя.": "Choose the moment that welcomes you.",
  "Подключение к устройству…": "Connecting to your device…",
  "Добавить видео": "Add a video",
  "Из галереи или файлов устройства": "From your gallery or device storage",
  "Выбрать видео": "Choose a video",
  "До 512 МиБ · фрагмент до 2 минут": "Up to 512 MiB · clips up to 2 minutes",
  "Заменить видео": "Replace video",
  "Предпросмотр выбранного фрагмента": "Preview of the selected clip",
  "WebView не поддерживает предпросмотр этого формата. Обрезку всё равно можно задать вручную.": "WebView cannot preview this format. You can still enter trim times manually.",
  "На экране устройства": "On your device screen",
  "Воспроизвести фрагмент": "Play selected clip",
  "Приостановить": "Pause",
  "Оригинал": "Source",
  "Звук отключён": "Audio muted",
  "МОНТАЖ": "EDIT",
  "Оставь нужный момент": "Keep the right moment",
  "0 с": "0 s",
  "Начало фрагмента": "Clip start",
  "Конец фрагмента": "Clip end",
  "НАЧАЛО": "START",
  "КОНЕЦ": "END",
  "От, секунды": "From, seconds",
  "До, секунды": "To, seconds",
  "Потяни края выделения или укажи точное время.": "Drag the handles or enter exact times.",
  "Посмотреть фрагмент": "Preview clip",
  "ИЗОБРАЖЕНИЕ": "PICTURE",
  "Качество и плавность": "Quality & smoothness",
  "Частота кадров": "Frame rate",
  "Разрешение анимации": "Animation resolution",
  "От экрана": "Of screen size",
  "Масштаб разрешения": "Resolution scale",
  "Легче": "Lighter",
  "Баланс": "Balanced",
  "Детальнее": "Sharper",
  "Определяем экран…": "Detecting screen…",
  "Разрешение дисплея": "Display resolution",
  "Авто": "Auto",
  "Определяем физический размер экрана.": "Detecting physical screen size.",
  "Ширина, px": "Width, px",
  "Высота, px": "Height, px",
  "ВОСПРОИЗВЕДЕНИЕ": "PLAYBACK",
  "Как повторять": "Loop behavior",
  "Режим повторения": "Loop mode",
  "Весь фрагмент": "Entire clip",
  "Повторять от начала до конца": "Repeat from start to finish",
  "Вступление и хвост": "Intro & loop",
  "Начало один раз, затем повтор": "Play the intro once, then loop the tail",
  "Начало повтора, секунды": "Loop starts at, seconds",
  "Считается от начала обрезанного фрагмента.": "Relative to the start of the trimmed clip.",
  "Выбери видео для начала": "Choose a video to get started",
  "Создать анимацию": "Create animation",
  "Состояние": "Status",
  "Ожидание": "Idle",
  "Прогресс обработки": "Processing progress",
  "Анимация появится после перезагрузки.": "Your animation takes effect after a reboot.",
  "Журнал обработки": "Processing log",
  "Здесь появятся подробности обработки.": "Processing details will appear here.",
  "Удалить прерванную загрузку": "Discard interrupted upload",
  "Вернуть исходную анимацию": "Restore original animation",
  "Изображение заполняет экран с обрезкой по центру.": "The video fills the screen with a centered crop.",
  "Для KSU / ReSukiSU нужен активный модуль монтирования.": "KSU / ReSukiSU requires an active mounting module.",
  "Вернуть исходную анимацию?": "Restore original animation?",
  "Текущая подмена будет удалена. Изменение вступит в силу после перезагрузки.": "The current override will be removed. Reboot to apply this change.",
  "Отмена": "Cancel",
  "Сбросить": "Restore",
  "Загрузка": "Uploading",
  "Запуск": "Starting",
  "Обработка": "Rendering",
  "Упаковка": "Packaging",
  "Готово": "Done",
  "Ошибка": "Error",
  "Исходная": "Original",
  "Откройте страницу через root WebUI менеджера.": "Open this page in your root manager's WebUI.",
  "Ошибка root-shell: ": "Root shell error: ",
  "Укажи разрешение экрана": "Enter your screen resolution",
  "Вручную": "Manual",
  "Выбери видео и нужный фрагмент": "Choose a video and trim your clip",
  "Выбери отрезок от начала до конца длиной не более 120 секунд.": "Choose a valid start and end, no more than 120 seconds apart.",
  "Не удалось включить предпросмотр. Можно продолжить создание анимации.": "Preview could not start. You can still create the animation.",
  "Выбери видео размером до 512 МиБ.": "Choose a video no larger than 512 MiB.",
  "Читаем видео…": "Reading video…",
  "Выбраны первые 120 секунд. Передвинь границы, чтобы оставить нужный момент.": "The first 120 seconds are selected. Move the handles to choose your clip.",
  "Настрой фрагмент и создай анимацию.": "Trim your clip and create an animation.",
  "Предпросмотр недоступен": "Preview unavailable",
  "Укажи начало и конец фрагмента вручную. FFmpeg попробует обработать видео.": "Enter the start and end manually. FFmpeg will try to process the video.",
  "Упаковываем кадры…": "Packaging frames…",
  "Создаём анимацию…": "Creating animation…",
  "Готово. Перезагрузи устройство для применения.": "Done. Reboot your device to apply.",
  "Не удалось завершить обработку. Подробности в журнале.": "Processing failed. Check the log for details.",
  "Готово! Перезагрузи устройство, чтобы увидеть новую анимацию.": "Done! Reboot your device to see your new animation.",
  "Обработка прервана. Предыдущая готовая анимация сохранена.": "Processing stopped. Your previous animation has been kept.",
  "Подмена удалена. После перезагрузки вернётся исходная анимация.": "Override removed. Your original animation will return after a reboot.",
  "Есть незавершённая загрузка. Удали её, чтобы выбрать другое видео.": "An upload was interrupted. Discard it to choose another video.",
  "Проверь границы обрезки: фрагмент должен быть не длиннее 120 секунд.": "Check the trim range. The clip must be no longer than 120 seconds.",
  "Начало повтора должно находиться внутри обрезанного фрагмента.": "The loop must start inside the trimmed clip.",
  "Передаём видео на устройство…": "Uploading video to your device…",
  "Некорректный ответ сервера.": "Invalid server response.",
  "Не совпал размер переданного блока.": "Uploaded chunk size mismatch.",
  "Видео передано. Создаём выбранный фрагмент — WebUI можно закрыть.": "Video uploaded. Rendering your clip — you can close the WebUI.",
  " Если загрузка прервалась, удали её кнопкой ниже.": " If the upload was interrupted, discard it using the button below.",
  "Незавершённая загрузка удалена.": "Interrupted upload discarded.",
  "Физический размер экрана. При необходимости можно изменить.": "Physical screen size. You can adjust it if needed.",
  "Введи ширину и высоту дисплея вручную.": "Enter the display width and height manually.",
  "Выбери видео, а затем оставь нужный фрагмент.": "Choose a video, then trim the moment you want.",
  "Введи разрешение дисплея вручную.": "Enter the screen resolution manually.",
  "Предпросмотр доступен здесь. Для создания анимации открой WebUI в root-менеджере.": "You can preview here. Open the WebUI in your root manager to create an animation.",
  "Автоопределение недоступно — укажи физический размер экрана.": "Automatic detection is unavailable — enter the physical screen size."
};
let uiLanguage = /^ru(?:[-_]|$)/i.test(navigator.language || '') ? 'ru' : 'en';
function tr(value) {
  if (uiLanguage === 'ru') return value;
  if (Object.prototype.hasOwnProperty.call(ENGLISH, value)) return ENGLISH[value];
  return value.replace(/МиБ/g, 'MiB').replace(/(\d) с(?= |$)/g, '$1 s')
    .replace(/^Подготовлено кадров: /, 'Frames rendered: ')
    .replace(/^Загрузка видео · /, 'Uploading video · ')
    .replace(/^Передаём видео · /, 'Uploading video · ');
}
const staticText = [];
const staticAttributes = [];
function captureTranslations() {
  const walker = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT);
  let node;
  while ((node = walker.nextNode())) {
    if (node.parentElement && /^(SCRIPT|STYLE)$/.test(node.parentElement.tagName)) continue;
    const key = node.nodeValue.trim();
    if (Object.prototype.hasOwnProperty.call(ENGLISH,key)) staticText.push([node,node.nodeValue,key]);
  }
  for(const el of document.querySelectorAll('[aria-label],[title]')) {
    for(const attr of ['aria-label','title']) {
      const key=el.getAttribute(attr);
      if(key && Object.prototype.hasOwnProperty.call(ENGLISH,key))staticAttributes.push([el,attr,key]);
    }
  }
}
function applyLanguage(locale) {
  uiLanguage=/^ru(?:[-_]|$)/i.test(locale || '')?'ru':'en';
  document.documentElement.lang=uiLanguage;
  for(const [node,raw,key] of staticText)node.nodeValue=raw.replace(key,tr(key));
  for(const [el,attr,key] of staticAttributes)el.setAttribute(attr,tr(key));
}
async function detectSystemLanguage(run) {
  try {
    // Prefer the current user's locale list; do not mistake app/WebView locale for system locale.
    const query='settings --user current get system system_locales 2>/dev/null; getprop persist.sys.locale; getprop ro.product.locale; getprop persist.sys.language';
    const raw=await Promise.race([run(query),new Promise(resolve=>setTimeout(()=>resolve(''),3000))]);
    const candidate=String(raw).split(/[\n,]+/).map(s=>s.trim()).find(s=>/^[a-z]{2,3}(?:[-_][a-z0-9]+)*$/i.test(s));
    if(candidate)applyLanguage(candidate);
  } catch (_) { /* Browser language remains the offline fallback. */ }
}
captureTranslations();
applyLanguage(navigator.language || 'en');
