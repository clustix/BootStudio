#!/usr/bin/env python3
"""Read-only fixture tests for detection, physical-key parsing and optional download."""
from pathlib import Path
import subprocess,tempfile,shlex,hashlib,os,threading,functools
from http.server import ThreadingHTTPServer,SimpleHTTPRequestHandler
SOURCE=Path(__file__).resolve().parents[1]
LIB=SOURCE/'scripts/install-utils.sh'
q=shlex.quote
def shell(code):
 r=subprocess.run(['sh','-c',f'. {q(str(LIB))}\nui_print() {{ printf "%s\\n" "$*"; }}\n'+code],capture_output=True,text=True,timeout=12)
 assert r.returncode==0,r.stdout+r.stderr
 return r.stdout
with tempfile.TemporaryDirectory(prefix='bs-install-test-') as d:
 root=Path(d);installed=root/'modules';pending=root/'modules_update';active=root/'metamodule'
 installed.mkdir();pending.mkdir()
 def detect(expected=None):
  output=shell(f'bs_find_mount_backend {q(str(installed))} {q(str(pending))} {q(str(active))} || echo none').strip()
  if expected is None:assert output=='none',output
  else:assert output==expected,output
 detect()
 for name in ['magic_mount_rs','meta-overlay','mountify','hybrid_mount','nomount']:
  f=installed/name;f.mkdir();(f/'module.prop').write_text('id='+name+'\n')
  detect('installed:'+name)
  (f/'disable').touch();detect();(f/'disable').unlink()
  (f/'remove').touch();detect();(f/'remove').unlink()
  (f/'module.prop').unlink();f.rmdir()
 f=installed/'custom';f.mkdir();(f/'module.prop').write_text('id=custom\nmetamodule=1\n')
 detect();(f/'metamount.sh').touch();active.symlink_to(f,target_is_directory=True);detect('active:custom')
 active.unlink();(f/'disable').touch();detect()
 f=pending/'magic_mount_rs';f.mkdir();(f/'module.prop').write_text('id=magic_mount_rs\nmetamodule=1\n')
 detect('pending:magic_mount_rs')
 print('PASS enabled/disabled/removed, five popular backends, active link, custom hook and pending backend')
 # Feed labelled getevent DOWN/UP/repeat events to the actual FIFO parser.
 def keytest(name,events,expected,seconds=3):
  eventdir=root/name; reader=root/(name+'.sh')
  reader.write_text('#!/bin/sh\nsleep 0.15\n'+''.join('printf "%s\\n" '+q(e)+'\n' for e in events))
  reader.chmod(0o755)
  shell(f'BS_LANG=en; bs_read_mount_choice {q(str(eventdir))} {seconds} {q(str(reader))}')
  assert (eventdir/'result').read_text().strip()==expected
  assert not (eventdir/'events.pipe').exists()
 keytest('download',['/dev/input/event1: EV_KEY KEY_VOLUMEUP DOWN','/dev/input/event1: EV_KEY KEY_POWER DOWN'],'download')
 keytest('skip',['/dev/input/event1: EV_KEY KEY_VOLUMEDOWN DOWN','/dev/input/event1: EV_KEY KEY_POWER DOWN'],'skip')
 keytest('ignore',['/dev/input/event1: EV_KEY KEY_VOLUMEUP UP','/dev/input/event1: EV_KEY KEY_POWER REPEAT'],'skip')
 keytest('change',['EV_KEY KEY_VOLUMEDOWN DOWN','EV_KEY KEY_VOLUMEUP DOWN','EV_KEY KEY_POWER DOWN'],'download')
 # No input must never initiate a download.
 reader=root/'idle.sh';reader.write_text('#!/bin/sh\nexec sleep 5\n');reader.chmod(0o755)
 eventdir=root/'timeout';shell(f'bs_read_mount_choice {q(str(eventdir))} 1 {q(str(reader))}')
 assert (eventdir/'result').read_text().strip()=='skip'
 print('PASS volume up/down + power, switching, ignoring release/repeat, no-input timeout; FIFO/process cleanup')
 # Mock curl with a fixed fixture. Verify hash checking, atomic save and cleanup.
 fixture=root/'fixture.zip';fixture.write_bytes(b'PK\x03\x04fixture bytes for download')
 checksum=hashlib.sha256(fixture.read_bytes()).hexdigest()
 mod=root/'module';(mod/'tmp').mkdir(parents=True);(mod/'state').mkdir()
 libcopy=root/'download-utils.sh'
 text=LIB.read_text().replace('c993fdf40a47a902e70600ed6f1c2902ef382d71c8b165c6197857d1a6dec074',checksum)
 libcopy.write_text(text)
 binpath=root/'fakebin';binpath.mkdir()
 curl=binpath/'curl';curl.write_text('#!/bin/sh\nwhile [ "$1" != "-o" ]; do shift; done\ncp '+q(str(fixture))+' "$2"\n');curl.chmod(0o755)
 dest=root/'Download'
 r=subprocess.run(['sh','-c',f'. {q(str(libcopy))}; ui_print() {{ :; }}; MODPATH={q(str(mod))}; PATH={q(str(binpath))}:"$PATH"; bs_download_mount_installer {q(str(dest))}'],capture_output=True,text=True)
 assert r.returncode==0,r.stderr
 target=dest/'magic_mount_rs-4.2.0-980-arm64.zip'
 assert target.read_bytes()==fixture.read_bytes()
 assert not list((mod/'tmp').iterdir())
 target.unlink();fixture.write_bytes(b'corrupted response')
 r=subprocess.run(['sh','-c',f'. {q(str(libcopy))}; ui_print() {{ :; }}; MODPATH={q(str(mod))}; PATH={q(str(binpath))}:"$PATH"; bs_download_mount_installer {q(str(dest))}'],capture_output=True,text=True)
 assert r.returncode!=0 and not target.exists()
 assert not list((mod/'tmp').iterdir())
 print('PASS opt-in download fixture, SHA-256, atomic save, corrupt download rejection and cleanup')
 # Optional: check actual bundled ARM64 FFmpeg raw-download fallback on local HTTP.
 if os.environ.get('VBA_QEMU'):
  fixture.write_bytes(os.urandom(20000))
  class Quiet(SimpleHTTPRequestHandler):
   def log_message(self,*a):pass
  server=ThreadingHTTPServer(('127.0.0.1',0),functools.partial(Quiet,directory=str(root)))
  threading.Thread(target=server.serve_forever,daemon=True).start()
  output=root/'http-copy.zip'
  r=subprocess.run([os.environ['VBA_QEMU'],str(SOURCE/'bin/ffmpeg'),'-hide_banner','-nostdin','-loglevel','error','-y','-rw_timeout','20000000','-protocol_whitelist','https,http,tcp,tls','-f','data','-i',f'http://127.0.0.1:{server.server_port}/fixture.zip','-map','0:0','-c','copy','-f','data',str(output)],capture_output=True,text=True,timeout=12)
  server.shutdown();assert r.returncode==0,r.stderr
  assert output.read_bytes()==fixture.read_bytes()
  print('PASS bundled ARM64 FFmpeg raw HTTP download preserves exact bytes (QEMU)')
