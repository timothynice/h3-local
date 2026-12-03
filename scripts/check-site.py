#!/usr/bin/env python3
"""Validate the deployable static tree and shipping trailer, without a browser."""
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import urlsplit,unquote
import json,subprocess,zipfile
root=Path(__file__).resolve().parent.parent
public=root/'website/public'
class Links(HTMLParser):
 def __init__(self):super().__init__();self.links=[]
 def handle_starttag(self,tag,attrs):
  self.links += [v for k,v in attrs if k in ('href','src') and v]
for name in ('index.html','privacy.html','style.css'):
 assert (root/'website'/name).read_bytes()==(public/name).read_bytes(),f'Source/public drift: {name}'
for page in public.glob('*.html'):
 parser=Links();parser.feed(page.read_text())
 for url in parser.links:
  parts=urlsplit(url)
  if parts.scheme or parts.netloc or not parts.path:continue
  path=public/unquote(parts.path.lstrip('/')) if parts.path.startswith('/') else page.parent/unquote(parts.path)
  if path.is_dir():path=path/'index.html'
  assert path.is_file(),f'Missing local link: {page.name}: {url}'
movie=public/'assets/stud0gen-trailer.mp4'
meta=json.loads(subprocess.check_output(['ffprobe','-v','error','-show_format','-show_streams','-of','json',str(movie)]))
assert abs(float(meta['format']['duration'])-15)<.02
video=next(s for s in meta['streams'] if s['codec_type']=='video')
assert (video['width'],video['height'],video['codec_name'])==(1920,1080,'h264')
assert any(s['codec_type']=='audio' for s in meta['streams'])
with zipfile.ZipFile(public/'downloads/Stud0Gen-Sources.zip') as z:
 names=z.namelist()
 assert 'Stud0Gen-Source/vendor/ffmpeg-8.0.1.tar.xz' in names
 assert 'Stud0Gen-Source/docs/agent-control.md' in names
assert 'H3 Local —' not in (public/'index.html').read_text()
print('Source/public files, local links, source archive and 15-second H.264/AAC trailer passed.')
