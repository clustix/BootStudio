#!/usr/bin/env python3
"""Create source bundle or installable module. Python stdlib only."""
from pathlib import Path
import argparse, hashlib, os, stat, struct, zipfile
ROOT=Path(__file__).resolve().parent
parser=argparse.ArgumentParser()
parser.add_argument('--sources',action='store_true',help='Allow omitted ARM64 binaries; not installable')
parser.add_argument('--output',type=Path)
a=parser.parse_args()
if not a.sources:
 for name in ('ffmpeg','zip'):
  f=ROOT/'bin'/name
  if not f.is_file(): parser.error(f'Missing {f}; read bin/README.md')
  header=f.read_bytes()[:64]
  if len(header)<64 or header[:6]!=b'\x7fELF\x02\x01' or struct.unpack_from('<H',header,18)[0]!=183:
   parser.error(f'{name}: expected ELF64 little-endian AArch64')
 # Runtime linking/support must still be checked on the device by customize.sh.
out=(a.output or ROOT.parent/('video_bootanim_maker_sources.zip' if a.sources else 'video_bootanim_maker.zip')).resolve()
with zipfile.ZipFile(out,'w',zipfile.ZIP_DEFLATED) as z:
 for path in sorted(ROOT.rglob('*')):
  if not path.is_file() or path.resolve()==out or '__pycache__' in path.parts: continue
  rel=path.relative_to(ROOT)
  if rel.parts[0] in ('state','tmp','backup','system'): continue
  executable=path.suffix=='.sh' or rel.as_posix()=='META-INF/com/google/android/update-binary' or rel.as_posix() in ('bin/ffmpeg','bin/zip')
  info=zipfile.ZipInfo(rel.as_posix())
  info.create_system=3;info.external_attr=(stat.S_IFREG|(0o755 if executable else 0o644))<<16
  info.compress_type=zipfile.ZIP_DEFLATED
  z.writestr(info,path.read_bytes())
print(out)
print('SHA256',hashlib.sha256(out.read_bytes()).hexdigest())
