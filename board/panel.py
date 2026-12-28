"""Loopback-only Design Decision Panel. Run with py board/panel.py."""
import datetime as dt
import hashlib, json, os, re, secrets, subprocess, sys, time, webbrowser
from pathlib import Path
from http.server import BaseHTTPRequestHandler, HTTPServer
from urllib.request import Request, urlopen

BASE = Path(__file__).resolve().parent
DATA = BASE/'private'
HOST = '127.0.0.1'
PORT = 47833
URL = f'http://{HOST}:{PORT}'
TOKEN = secrets.token_hex(24)
archive = json.loads((BASE/'archive.json').read_text())
cards = json.loads((BASE/'choices.json').read_text())
seen = {}


def stamp():
    return dt.datetime.now(dt.timezone.utc).isoformat()

def git(*args):
    return subprocess.run(['git', *args], cwd=BASE, capture_output=True, text=True,
                          creationflags=getattr(subprocess,'CREATE_NO_WINDOW',0)).stdout.strip()

def build():
    head = (BASE.parent/'.git/HEAD')
    if not head.exists():
        return 'unknown'
    ref = head.read_text().strip()
    path = head.parent/ref[5:] if ref.startswith('ref: ') else head
    return (path.read_text().strip() if path.exists() else git('rev-parse','HEAD'))[:7]

def records(name):
    file = DATA/(name+'.jsonl')
    return [json.loads(line) for line in file.read_text('utf8').splitlines() if line] if file.exists() else []

def append(name,item):
    with (DATA/(name+'.jsonl')).open('a', encoding='utf8') as f:
        f.write(json.dumps(item)+'\n')
        f.flush()
        os.fsync(f.fileno())

def scan():
    # Only the named rendering outputs from poses.gd and verify.gd are accepted.
    for stem, meta in archive.items():
        p = BASE/(stem+'.png')
        if not p.exists() or p.is_symlink():
            continue
        stat = p.stat()
        if seen.get(stem)==stat.st_mtime_ns or time.time()-stat.st_mtime<1:
            continue
        buf = p.read_bytes()
        if not buf.startswith(b'\x89PNG') or not buf.endswith(b'IEND\xaeB\x60\x82'):
            continue
        digest = hashlib.sha256(buf).hexdigest()
        seen[stem] = stat.st_mtime_ns
        if any(x['id']==digest for x in records('frames')):
            continue
        old = digest == meta['digest']
        source = p.with_suffix('.capture.json')
        info = json.loads(source.read_text()) if source.exists() else {}
        sha = info.get('build','unknown') if info.get('digest')==digest else 'unknown'
        at = meta['at'] if old else dt.datetime.fromtimestamp(stat.st_mtime,dt.timezone.utc).isoformat()
        (DATA/(digest+'.png')).write_bytes(buf)
        append('frames',dict(id=digest,stage=meta['stage'],at=at,build='pre-Git' if old else sha))

def state():
    scan()
    report=BASE/'astra.json'
    return dict(token=TOKEN, frames=sorted(records('frames'),key=lambda x:x['at'],reverse=True),
                events=records('decisions'), cards=cards, head=build(), report=json.loads(report.read_text('utf8')))

def decide(d):
    card=next(c for c in cards if c['id']==d['card'])
    choice=d['option']
    action=d['action']
    note=d['note'].strip()
    if choice not in [x[0] for x in card['options']] or action not in ['Approve','Reject','Revise']:
        raise ValueError()
    if len(note)>1500 or (action=='Revise' and not note):
        raise ValueError()
    prior=[e for e in records('decisions') if e['card']==card['id']]
    if len(prior)!=d['revision']:
        return False
    append('decisions',dict(at=stamp(),card=card['id'],title=card['title'],option=choice,
                            action=action,note=note,build=build()))
    return True

class Handler(BaseHTTPRequestHandler):
    def log_message(self,*args): pass
    def reply(self,obj,code=200,mime='application/json'):
        self.send_response(code)
        data = obj if isinstance(obj,bytes) else json.dumps(obj).encode()
        self.send_header('Content-Type',mime)
        self.send_header('Content-Length',str(len(data)))
        self.send_header('Cache-Control','no-store')
        self.send_header('Content-Security-Policy',"default-src 'self'; frame-ancestors 'none'; base-uri 'none'")
        self.send_header('X-Content-Type-Options','nosniff')
        self.end_headers()
        self.wfile.write(data)
    def valid(self):
        return self.headers.get('Host')==URL[7:]
    def do_GET(self):
        if not self.valid(): return self.reply({},403)
        if self.path=='/state': return self.reply(state())
        static={'/':('index.html','text/html; charset=utf-8'),'/sunny.css':('sunny.css','text/css'),
                '/panel.js':('panel.js','text/javascript')}
        if self.path in static:
            name,mime=static[self.path]
            return self.reply((BASE/name).read_bytes(),200,mime)
        if re.fullmatch('/[a-f0-9]{64}.png',self.path):
            p=DATA/self.path[1:]
            if p.exists():return self.reply(p.read_bytes(),200,'image/png')
        return self.reply({},404)
    def do_POST(self):
        if not (self.valid() and self.path=='/decision' and self.headers.get('Origin')==URL
                and self.headers.get('X-Panel')==TOKEN):
            return self.reply({},403)
        try:
            n=int(self.headers['Content-Length'])
            if not 0<n<=10000:raise ValueError()
            ok=decide(json.loads(self.rfile.read(n)))
            return self.reply({'saved':ok},200 if ok else 409)
        except (ValueError,TypeError,KeyError,StopIteration,AttributeError):
            return self.reply({},400)

def test():
    import tempfile,threading
    global DATA, URL
    with tempfile.TemporaryDirectory() as tmp:
        DATA=Path(tmp)
        with HTTPServer((HOST,0), Handler) as srv:
            URL=f'http://{HOST}:{srv.server_port}'
            threading.Thread(target=srv.serve_forever,daemon=True).start()
            def get(path='/state'):
                return urlopen(URL+path,timeout=4).read()
            landing=archive.pop('ko')
            before=json.loads(get())
            archive['ko']=landing
            first=json.loads(get())
            assert len(first['frames'])==len(before['frames'])+1 and any(x['id']==landing['digest'] for x in first['frames'])
            print('New KO frame appeared on refresh')
            assert b'Design Decision Panel' in get('/')
            card=cards[0]
            payload=dict(card=card['id'],option=card['options'][0][0],action='Revise',note='QA only',revision=0)
            req=Request(URL+'/decision',json.dumps(payload).encode(),{'Origin':URL,'X-Panel':first['token']})
            assert json.loads(urlopen(req).read())['saved']
            assert json.loads(get())['events']==records('decisions') and records('decisions')[0]['note']=='QA only'
            print('Decision saved, reloaded and read from isolated log')
            latest=first['frames'][0]
            assert hashlib.sha256(get('/'+latest['id']+'.png')).hexdigest()==latest['id']
            assert len(json.loads(get())['frames'])==len(first['frames'])
            print('Verified actual frame bytes and unchanged refresh',len(first['frames']))
            srv.shutdown()

if __name__=='__main__':
    if '--check' in sys.argv:
        test()
    else:
        DATA.mkdir(exist_ok=True)
        try:
            server=HTTPServer((HOST,PORT),Handler)
        except OSError:
            if b'Design Decision Panel' not in urlopen(URL,timeout=2).read(): raise
            server=None
        if '--background' not in sys.argv: webbrowser.open(URL)
        if server: server.serve_forever()
