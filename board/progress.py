"""Publish a changed decision card, never a desktop or another application's window."""
import hashlib, json, os, re, subprocess, sys, tempfile, time
from pathlib import Path
from threading import Lock, Thread

gate=Lock()
last_check=0

def schedule(panel, report):
    global last_check
    card=report.get('preview')
    if not card or time.monotonic()-last_check<60 or not gate.acquire(False):
        return
    last_check=time.monotonic()
    def run():
        try:
            capture(panel,card)
        except Exception as exc:
            (panel.DATA/'preview-error.log').write_text(str(exc),encoding='utf8')
        finally:
            gate.release()
    Thread(target=run,daemon=True).start()

def capture(panel,card):
    if not re.fullmatch('[a-z0-9-]+',card):
        raise ValueError('Invalid card')
    info=next(c for c in panel.choices() if c['id']==card)
    key=hashlib.sha256(json.dumps(info).encode())
    for path in ('index.html','sunny.css','panel.js'):
        key.update((panel.BASE/path).read_bytes())
    record=panel.DATA/('proof-'+key.hexdigest()+'.json')
    if record.exists():
        return 'Unchanged'
    browser=Path(os.environ['ProgramFiles'])/'BraveSoftware/Brave-Browser/Application/brave.exe'
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as temp:
        image=Path(temp)/'card.png'
        args=[str(browser),'--headless=new','--disable-gpu','--disable-background-networking',
              '--no-first-run','--disable-extensions','--incognito','--mute-audio',
              '--user-data-dir='+str(Path(temp)/'profile'),'--window-size=760,510',
              '--screenshot='+str(image),'--virtual-time-budget=2000',panel.URL+'/#proof-'+card]
        subprocess.run(args,capture_output=True,timeout=25,check=True,
                       creationflags=getattr(subprocess,'CREATE_NO_WINDOW',0))
        data=image.read_bytes()
    if not data.startswith(b'\x89PNG') or len(data)<8000:
        raise ValueError('Missing panel render')
    digest=hashlib.sha256(data).hexdigest()
    path=panel.DATA/(digest+'.png')
    if path.exists():
        return 'Unchanged picture'
    path.write_bytes(data)
    entry=dict(at=panel.stamp(),id=digest,build=panel.build(),task='Panel preview · '+info['title'])
    tmp=record.with_suffix('.tmp')
    tmp.write_text(json.dumps(entry),encoding='utf8')
    tmp.replace(record)
    return str(path)

if __name__=='__main__':
    import panel
    print(capture(panel,sys.argv[1]))
