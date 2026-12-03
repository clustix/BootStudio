#!/usr/bin/env python3
"""Host integration tests. Production paths are changed ONLY in a disposable copy.
Requires Python 3, ffmpeg and Info-ZIP on a Linux host; does not access /system.
"""
from pathlib import Path
import base64, os, re, shlex, shutil, struct, subprocess, tempfile, time, zipfile
SOURCE=Path(__file__).resolve().parents[1]
def run(*args,ok=True):
 r=subprocess.run([str(a) for a in args],capture_output=True,text=True)
 if ok and r.returncode: raise AssertionError(r.stderr+r.stdout)
 if not ok: assert r.returncode != 0, r.stdout
 return r.stdout.strip()
with tempfile.TemporaryDirectory(prefix='vba-test-') as d:
 root=Path(d); mod=root/'module'; shutil.copytree(SOURCE,mod)
 fs=root/'fake_system'; stock=fs/'system/product/media/bootanimation.zip'; stock.parent.mkdir(parents=True)
 with zipfile.ZipFile(stock,'w') as z: z.writestr('stock.txt','original')
 original=stock.read_bytes()
 # Rewrite ONLY absolute device source paths in common.sh, never REL mirror strings.
 for f in (mod/'scripts').glob('*.sh'):
  s=f.read_text().replace('/system/bin/sh','/bin/sh')
  if f.name=='common.sh':
   s=re.sub(r'(?<![A-Za-z0-9_/])(?:/system/product/media/bootanimation.zip|/product/media/bootanimation.zip|/system/media/bootanimation.zip)', lambda m: str(fs/m[0].lstrip('/')),s)
  f.write_text(s)
 for binary in ('ffmpeg','zip'):
  f=mod/'bin'/binary
  if f.exists(): f.unlink()
  if os.environ.get('VBA_QEMU'):
   f.write_text('#!/bin/sh\nexec '+shlex.quote(os.environ['VBA_QEMU'])+' '+shlex.quote(str(SOURCE/'bin'/binary))+' "$@"\n')
   f.chmod(0o755)
  else: f.symlink_to(shutil.which(binary))
 ctl=mod/'scripts/control.sh'
 def control(*args,ok=True): return run('sh',ctl,*args,ok=ok)
 video=root/'sample.mp4'
 run('ffmpeg','-hide_banner','-loglevel','error','-f','lavfi','-i','testsrc2=size=96x64:rate=30','-t','1','-c:v','mpeg4','-y',video)
 data=video.read_bytes()
 def upload(blob=data):
  token=control('begin',len(blob)); assert len(token)==32
  for i in range(0,len(blob),24576):
   end=min(i+24576,len(blob))
   assert int(control('append',token,i,base64.b64encode(blob[i:end]).decode()))==end
  assert (mod/'tmp/job/input.video').read_bytes()==blob
  return token
 def wait():
  for _ in range(300):
   state=(mod/'state/status').read_text().strip()
   if state in ('done','error') and not (mod/'tmp/job').exists(): return state
   time.sleep(.05)
  raise AssertionError('worker timeout')
 def generate(mode='loop',cut=0):
  token=upload(); control('start',token,96,128,30,50,mode,cut)
  state=wait()
  assert state=='done',(mod/'state/job.log').read_text()
  dest=mod/'system/product/media/bootanimation.zip'
  with zipfile.ZipFile(dest) as z:
   assert z.testzip() is None
   assert all(i.compress_type==zipfile.ZIP_STORED for i in z.infolist())
   desc=z.read('desc.txt'); assert desc.startswith(b'48 64 30\n') and desc.endswith(b'\n\n')
   assert b'\r' not in desc and not desc.startswith(b'\xef\xbb\xbf')
   frames=[n for n in z.namelist() if n.endswith('.png')]; assert len(frames)==30,len(frames)
   for f in frames:
    png=z.read(f); assert png[:8]==b'\x89PNG\r\n\x1a\n'; assert struct.unpack('>II',png[16:24])==(48,64)
   if mode=='split':
    assert b'p 1 0 part0\np 0 0 part1' in desc
    assert sum(n.startswith('part0/') for n in frames)==12
    assert sum(n.startswith('part1/') for n in frames)==18
   else: assert b'p 0 0 part0' in desc
  assert (mod/'backup/original.zip').read_bytes()==original
  assert dest.stat().st_mode & 0o777 == 0o644
  assert not (mod/'tmp/job').exists()
  return dest.read_bytes()
 # Upload validation, concurrent requests and injection reject.
 token=control('begin',len(data)); control('begin',1,ok=False)
 control('append',token,1,'YWJj',ok=False)
 control('append','f'*32,0,'YWJj',ok=False)
 control('append',token,0,'$(id)',ok=False)
 control('start',token,96,128,30,50,'loop',0,ok=False)
 control('reset',ok=False); control('discard')
 print('PASS upload bounds, token, offset, incomplete upload, concurrency, reset lock')
 generate(); previous=generate('split',400)
 print('PASS loop + split: 30 PNGs, 12/18 split, dimensions, stored ZIP, LF desc, backup, 0644, cleanup')
 # Decode failure preserves prior committed archive.
 token=upload(b'invalid video')
 control('start',token,96,128,30,50,'loop',0)
 assert wait()=='error'
 assert (mod/'system/product/media/bootanimation.zip').read_bytes()==previous
 print('PASS decode failure retains previous animation')
 # Transition outside actual duration must fail after decoding without replacement.
 token=upload(); control('start',token,96,128,30,50,'split',3000)
 assert wait()=='error'
 assert (mod/'system/product/media/bootanimation.zip').read_bytes()==previous
 # Exact temporal selection: a three-colour source makes wrong seek visible.
 colour=root/'colours.mp4'
 run('ffmpeg','-hide_banner','-loglevel','error',
     '-f','lavfi','-i','color=c=red:s=96x64:r=30:d=1',
     '-f','lavfi','-i','color=c=green:s=96x64:r=30:d=1',
     '-f','lavfi','-i','color=c=blue:s=96x64:r=30:d=1',
     '-filter_complex','[0:v][1:v][2:v]concat=n=3:v=1:a=0[v]',
     '-map','[v]','-c:v','mpeg4','-y',colour)
 token=upload(colour.read_bytes()); control('start',token,96,128,30,50,'loop',0,1000,2000)
 assert wait()=='done',(mod/'state/job.log').read_text()
 from PIL import Image
 import io
 dest=mod/'system/product/media/bootanimation.zip'
 with zipfile.ZipFile(dest) as z:
  frames=[n for n in z.namelist() if n.endswith('.png')];assert len(frames)==30,len(frames)
  for n in frames:
   rgb=Image.open(io.BytesIO(z.read(n))).getpixel((24,32))
   assert rgb[1]>90 and rgb[0]<20 and rgb[2]<20,(n,rgb)
 token=upload(colour.read_bytes()); control('start',token,96,128,30,50,'split',200,1200,1600)
 assert wait()=='done',(mod/'state/job.log').read_text()
 with zipfile.ZipFile(dest) as z:
  assert len([n for n in z.namelist() if n.startswith('part0/') and n.endswith('.png')])==6
  assert len([n for n in z.namelist() if n.startswith('part1/') and n.endswith('.png')])==6
  assert all(i.compress_type==zipfile.ZIP_STORED for i in z.infolist())
 previous=dest.read_bytes()
 # Invalid ranges rejected before detaching a worker.
 for start,end in [(1000,1000),(2000,1000),(0,120001),(-1,1000),('1;id',1000),(1,0)]:
  token=upload();control('start',token,96,128,30,50,'loop',0,start,end,ok=False);control('discard')
 token=upload();control('start',token,96,128,30,50,'split',500,1000,1400,ok=False);control('discard')
 token=upload();control('start',token,96,128,30,50,'loop',0,5000,6000)
 assert wait()=='error';assert dest.read_bytes()==previous
 print('PASS exact temporal trim: correct colour, 30 frames, fractional 12-frame clip, relative 6/6 split, invalid bounds, seek past EOF')
 # Force archive failure after successful frame generation.
 (mod/'bin/zip').unlink(); (mod/'bin/zip').write_text('#!/bin/sh\nexit 9\n'); (mod/'bin/zip').chmod(0o755)
 token=upload(); control('start',token,96,128,30,50,'loop',0)
 assert wait()=='error'
 assert (mod/'system/product/media/bootanimation.zip').read_bytes()==previous
 print('PASS bad transition + archive failure retain previous animation')
 control('reset'); assert not (mod/'system/product/media/bootanimation.zip').exists()
 assert (mod/'backup/original.zip').read_bytes()==original and stock.read_bytes()==original
 print('PASS reset removes module overlay only, keeps backup and system source')
