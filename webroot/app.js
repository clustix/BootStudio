'use strict';
const MOD = '/data/adb/modules/video_bootanim_maker';
const $ = id => document.getElementById(id);
const quote = value => "'" + String(value).replace(/'/g, "'\\''") + "'";
let serial = 0, busy = false, connected = false, phase = 'idle', polling = false;
let selectedFile = null, objectURL = null, sourceDuration = 0, metadataReady = false;
const phaseLabels = () => ({idle:tr('Ожидание'),uploading:tr('Загрузка'),starting:tr('Запуск'),generating:tr('Обработка'),packaging:tr('Упаковка'),done:tr('Готово'),error:tr('Ошибка'),stock:tr('Исходная')});
function exec(command) {
  return new Promise((resolve, reject) => {
    const bridge = window.ksu;
    if (!bridge || typeof bridge.exec !== 'function') return reject(new Error(tr('Откройте страницу через root WebUI менеджера.')));
    const callback = '__vba_' + Date.now() + '_' + (++serial);
    window[callback] = (errno, stdout, stderr) => {
      delete window[callback];
      const result = {errno: Number(errno), stdout: String(stdout || ''), stderr: String(stderr || '')};
      if (result.errno !== 0) reject(new Error(result.stderr || result.stdout || tr('Ошибка root-shell: ') + result.errno));
      else resolve(result.stdout);
    };
    // Do not retry a timed-out mutation: its outcome could be unknown.
    try { bridge.exec(command, '{}', callback); }
    catch (error) { delete window[callback]; reject(error); }
  });
}
function command(...args) {
  return exec(['/system/bin/sh', MOD + '/scripts/control.sh', ...args].map(quote).join(' '));
}

function notify(text, error = false) { $('notice').textContent = text; $('notice').classList.toggle('error', error); }
function seconds(value) { return Math.round(Number(value) * 1000); }
function trim() {
  const start = seconds($('trimStart').value), end = seconds($('trimEnd').value);
  return {start, end, length: end - start};
}
function validTrim() {
  const t = trim();
  if (!$('trimStart').value.trim() || !$('trimEnd').value.trim()) return false;
  return Number.isInteger(t.start) && Number.isInteger(t.end) && t.start >= 0 && t.end <= 999999999 && t.length > 0 && t.length <= 120000 && (!sourceDuration || t.end <= Math.round(sourceDuration*1000));
}
function controls() {
  const active = ['starting','generating','packaging'].includes(phase);
  const locked = busy || active || phase === 'uploading';
  for (const field of $('settings').querySelectorAll('input,button')) field.disabled = locked;
  // Editing/preview work without root. Generation always requires the native bridge.
  $('generate').disabled = locked || !connected || !selectedFile || !validTrim();
  $('reset').disabled = locked || !connected;
  $('discard').disabled = busy || phase !== 'uploading' || !connected;
  $('trimStartRange').disabled = locked || !sourceDuration;
  $('trimEndRange').disabled = locked || !sourceDuration;
  $('play').disabled = locked || !metadataReady;
  $('previewClip').disabled = locked || !metadataReady || !validTrim();
}
function timestamp(secondsValue) {
  const v = Math.max(0, secondsValue || 0);
  const m = Math.floor(v/60), s = Math.floor(v%60);
  return `${m}:${String(s).padStart(2,'0')}`;
}
function nice(n) { return Number(n.toFixed(3)); }
function dimensions() {
  const w=Number($('width').value), h=Number($('height').value), scale=Number($('scale').value);
  const out = w && h ? `${Math.floor(w*scale/100)} × ${Math.floor(h*scale/100)} · ${$('fps').value} FPS` : tr('Укажи разрешение экрана');
  $('output').textContent=out;
  $('screenSize').textContent=w && h ? `${w} × ${h}` : tr('Вручную');
  if(w && h) document.documentElement.style.setProperty('--screen-ratio',`${w}/${h}`);
  const t=trim();
  $('renderSummary').textContent=selectedFile && validTrim() ? tr(`${nice(t.length/1000)} с · ${out}`) : tr('Выбери видео и нужный фрагмент');
}
function updateTrim(origin) {
  let start=Number($('trimStart').value), end=Number($('trimEnd').value);
  if(origin==='startRange' || origin==='endRange') {
    const gap=1/Number($('fps').value);
    if(origin==='startRange') {
      start=Math.min(Number($('trimStartRange').value),Math.max(0,sourceDuration-gap));
      end=Math.min(sourceDuration,Math.max(end,start+gap));
      if(end-start>120) end=start+120;
    } else {
      end=Math.max(Number($('trimEndRange').value),Math.min(gap,sourceDuration));
      start=Math.max(0,Math.min(start,end-gap));
      if(end-start>120) start=end-120;
    }
    $('trimStart').value=nice(start);$('trimEnd').value=nice(end);
  }
  $('trimStartRange').value=Number.isFinite(start)?start:0;
  $('trimEndRange').value=Number.isFinite(end)?end:0;
  const max=sourceDuration || Math.max(end,120);
  const left=Math.max(0,Math.min(100,start/max*100)),right=Math.max(0,Math.min(100,end/max*100));
  $('timeline').style.setProperty('--start',`${left}%`);
  $('timeline').style.setProperty('--end',`${right}%`);
  const t=trim();
  $('clipDuration').textContent=Number.isFinite(t.length)?tr(`${nice(Math.max(0,t.length)/1000)} с`):'—';
  const valid=validTrim();
  $('trimHint').textContent=valid?tr('Потяни края выделения или укажи точное время.'):tr('Выбери отрезок от начала до конца длиной не более 120 секунд.');
  $('trimHint').classList.toggle('invalid',!valid);
  if(origin && metadataReady && valid && !$('preview').seeking) {
    $('preview').pause();
    $('preview').currentTime=origin==='endRange'?Math.max(start,end-1/Number($('fps').value)):start;
  }
  const maxSplit=nice(Math.max(0.001,t.length/1000-1/Number($('fps').value)));
  $('split').max=maxSplit;
  if(valid && Number($('split').value)>=t.length/1000) $('split').value=nice(Math.max(0.001,t.length/2000));
  dimensions();controls();
}
function setPlayIcon(playing) {
  $('play').querySelector('use').setAttribute('href',playing?'#i-pause':'#i-play');
  $('play').setAttribute('aria-label',playing?tr('Приостановить'):tr('Воспроизвести фрагмент'));
  $('preview').parentElement.classList.toggle('playing',playing);
}
async function playClip(restart=false) {
  const v=$('preview'),t=trim();
  if(!metadataReady || !validTrim())return;
  if(!restart && !v.paused){v.pause();return;}
  if(restart || v.currentTime<t.start/1000 || v.currentTime>=t.end/1000-.02) v.currentTime=t.start/1000;
  try {await v.play();} catch(_) {notify(tr('Не удалось включить предпросмотр. Можно продолжить создание анимации.'),true);}
}
$('play').addEventListener('click',()=>playClip());
$('previewClip').addEventListener('click',()=>playClip(true));
$('preview').addEventListener('click',()=>playClip());
$('preview').addEventListener('play',()=>setPlayIcon(true));
$('preview').addEventListener('pause',()=>setPlayIcon(false));
$('preview').addEventListener('timeupdate',()=>{
  const v=$('preview'),t=trim();
  $('previewTime').textContent=`${timestamp(Math.max(0,v.currentTime-t.start/1000))} / ${timestamp(t.length/1000)}`;
  if(sourceDuration)$('playhead').style.left=`${Math.max(0,Math.min(100,v.currentTime/sourceDuration*100))}%`;
  if(!v.paused && validTrim() && v.currentTime>=t.end/1000){v.pause();v.currentTime=t.start/1000;}
});
function pickVideo() { $('video').click(); }
$('chooseVideo').addEventListener('click',pickVideo);
$('replaceVideo').addEventListener('click',pickVideo);
$('video').addEventListener('change',()=>{
  const file=$('video').files[0];
  if(!file)return;
  if(file.size<=0 || file.size>512*1048576){$('video').value='';notify(tr('Выбери видео размером до 512 МиБ.'),true);return;}
  const v=$('preview');v.pause();v.removeAttribute('src');v.load();
  if(objectURL)URL.revokeObjectURL(objectURL);
  selectedFile=file;sourceDuration=0;metadataReady=false;
  $('fileName').textContent=file.name;
  $('fileInfo').textContent=tr(`${(file.size/1048576).toFixed(1)} МиБ`);
  $('chooseVideo').hidden=true;$('selectedMedia').hidden=false;$('trimCard').hidden=false;
  $('previewFallback').hidden=true;v.hidden=false;$('play').hidden=false;
  $('trimStart').value='0';$('trimEnd').value='10';
  $('previewTime').textContent='0:00';$('videoDimensions').textContent=tr('Читаем видео…');
  objectURL=URL.createObjectURL(file);v.src=objectURL;v.load();
  updateTrim();
});
$('preview').addEventListener('loadedmetadata',()=>{
  const v=$('preview');
  metadataReady=Number.isFinite(v.duration) && v.duration>0;
  sourceDuration=metadataReady ? v.duration : 0;
  if(metadataReady){
    $('trimStartRange').max=sourceDuration;$('trimEndRange').max=sourceDuration;
    $('trimStart').value='0';$('trimEnd').value=nice(Math.min(120,sourceDuration));
    $('fileInfo').textContent=tr(`${(selectedFile.size/1048576).toFixed(1)} МиБ · ${timestamp(sourceDuration)}`);
    $('videoDimensions').textContent=`${v.videoWidth} × ${v.videoHeight}`;
    if(sourceDuration>120)notify(tr('Выбраны первые 120 секунд. Передвинь границы, чтобы оставить нужный момент.'));
    else if(connected)notify(tr('Настрой фрагмент и создай анимацию.'));
  }
  updateTrim();
});
$('preview').addEventListener('error',()=>{
  if(!selectedFile || !$('preview').getAttribute('src'))return;
  metadataReady=false;sourceDuration=0;
  $('previewFallback').hidden=false;$('preview').hidden=true;$('play').hidden=true;
  $('videoDimensions').textContent=tr('Предпросмотр недоступен');
  notify(tr('Укажи начало и конец фрагмента вручную. FFmpeg попробует обработать видео.'));
  updateTrim();
});
for(const id of ['trimStart','trimEnd'])$(id).addEventListener('input',()=>updateTrim('time'));
$('trimStartRange').addEventListener('input',()=>updateTrim('startRange'));
$('trimEndRange').addEventListener('input',()=>updateTrim('endRange'));
for(const button of document.querySelectorAll('[data-group]'))button.addEventListener('click',()=>{
  const group=button.dataset.group;$(group).value=button.dataset.value;
  for(const other of document.querySelectorAll(`[data-group="${group}"]`))other.setAttribute('aria-pressed',String(other===button));
  $('splitRow').hidden=$('mode').value!=='split';updateTrim();
});
for(const id of ['width','height'])$(id).addEventListener('input',dimensions);
async function poll() {
  if(!connected || polling)return;polling=true;
  try {
    const snapshot=await command('snapshot');
    const [head,log='']=snapshot.split('---LOG---\n');
    const [state,progress='']=head.split('---PROGRESS---\n');
    const previous=phase;phase=state.trim();$('phase').textContent=phaseLabels()[phase] || phase;
    const wasNearEnd=$('logs').scrollHeight-$('logs').scrollTop-$('logs').clientHeight<50;
    $('logs').textContent=log.trim() || tr('Здесь появятся подробности обработки.');
    if(wasNearEnd)$('logs').scrollTop=$('logs').scrollHeight;
    if(!busy){
      const frames=progress.match(/(?:^|\n)frame=(\d+)/g);
      const frame=frames?Number(frames[frames.length-1].split('=')[1]):0;
      if(['generating','packaging','starting'].includes(phase)){
        $('progress').removeAttribute('value');
        $('progressText').textContent=phase==='packaging'?tr('Упаковываем кадры…'):tr(`Подготовлено кадров: ${frame}`);
        $('generate').querySelector('span').textContent=tr('Создаём анимацию…');
      }else{
        $('progress').value=phase==='done'?100:0;
        $('progressText').textContent=phase==='done'?tr('Готово. Перезагрузи устройство для применения.'):phase==='error'?tr('Не удалось завершить обработку. Подробности в журнале.'):tr('Анимация появится после перезагрузки.');
        $('generate').querySelector('span').textContent=tr('Создать анимацию');
      }
      if(phase!==previous){
        if(phase==='done')notify(tr('Готово! Перезагрузи устройство, чтобы увидеть новую анимацию.'));
        else if(phase==='error')notify(tr('Обработка прервана. Предыдущая готовая анимация сохранена.'),true);
        else if(phase==='stock')notify(tr('Подмена удалена. После перезагрузки вернётся исходная анимация.'));
        else if(phase==='uploading')notify(tr('Есть незавершённая загрузка. Удали её, чтобы выбрать другое видео.'));
      }
    }
    controls();
  }catch(error){notify(error.message,true);}finally{polling=false;}
}
$('settings').addEventListener('submit',async event=>{
  event.preventDefault();if(busy || !connected || !selectedFile)return;
  if(!validTrim())return notify(tr('Проверь границы обрезки: фрагмент должен быть не длиннее 120 секунд.'),true);
  const t=trim(),split=seconds($('split').value),fps=Number($('fps').value);
  if($('mode').value==='split' && (!Number.isInteger(split) || Math.round(split*fps/1000)<1 || split>=t.length))return notify(tr('Начало повтора должно находиться внутри обрезанного фрагмента.'),true);
  const file=selectedFile,args=[$('width').value,$('height').value,$('fps').value,$('scale').value,$('mode').value,String($('mode').value==='split'?split:0),String(t.start),String(t.end)];
  $('preview').pause();busy=true;controls();notify(tr('Передаём видео на устройство…'));
  try {
    const token=(await command('begin',file.size)).trim();
    if(!/^[a-f0-9]{32}$/.test(token))throw new Error(tr('Некорректный ответ сервера.'));
    const CHUNK=24*1024;
    for(let offset=0;offset<file.size;offset+=CHUNK){
      const bytes=new Uint8Array(await file.slice(offset,offset+CHUNK).arrayBuffer());
      let binary='';for(let i=0;i<bytes.length;i++)binary+=String.fromCharCode(bytes[i]);
      const end=Math.min(offset+CHUNK,file.size);
      const received=Number((await command('append',token,offset,btoa(binary))).trim());
      if(received!==end)throw new Error(tr('Не совпал размер переданного блока.'));
      const percent=Math.floor(end/file.size*100);$('progress').value=percent;
      $('progressText').textContent=tr(`Загрузка видео · ${percent}%`);
      $('generate').querySelector('span').textContent=tr(`Передаём видео · ${percent}%`);
    }
    await command('start',token,...args);phase='starting';
    notify(tr('Видео передано. Создаём выбранный фрагмент — WebUI можно закрыть.'));
  }catch(error){notify(error.message+tr(' Если загрузка прервалась, удали её кнопкой ниже.'),true);}
  finally{busy=false;await poll();controls();}
});
$('discard').addEventListener('click',async()=>{
  if(busy)return;busy=true;controls();
  try{await command('discard');notify(tr('Незавершённая загрузка удалена.'));}
  catch(error){notify(error.message,true);}finally{busy=false;await poll();controls();}
});
$('reset').addEventListener('click',()=>{if(!busy)$('resetDialog').showModal();});
$('cancelReset').addEventListener('click',()=>$('resetDialog').close());
$('confirmReset').addEventListener('click',async()=>{
  $('resetDialog').close();if(busy)return;busy=true;controls();
  try{await command('reset');}catch(error){notify(error.message,true);}finally{busy=false;await poll();controls();}
});
(async()=>{
  await detectSystemLanguage(exec);
  try{
    const wm=await exec('wm size');connected=true;
    const match=wm.match(/Physical size:\s*(\d+)x(\d+)/i);
    if(match){$('width').value=match[1];$('height').value=match[2];$('resolution').textContent=tr('Физический размер экрана. При необходимости можно изменить.');}
    else{$('resolution').textContent=tr('Введи ширину и высоту дисплея вручную.');document.querySelector('.screen-details').open=true;}
    notify(tr('Выбери видео, а затем оставь нужный фрагмент.'));
  }catch(error){
    try{await exec('id -u');connected=true;notify(tr('Введи разрешение дисплея вручную.'));}catch(_){notify(tr('Предпросмотр доступен здесь. Для создания анимации открой WebUI в root-менеджере.'));}
    $('resolution').textContent=tr('Автоопределение недоступно — укажи физический размер экрана.');document.querySelector('.screen-details').open=true;
  }
  dimensions();controls();await poll();setInterval(poll,1500);
})();
