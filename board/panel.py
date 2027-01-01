"""Loopback-only Design Decision Panel. Run with py board/panel.py."""
import datetime as dt
import hashlib, json, os, re, secrets, subprocess, sys, time, webbrowser
from pathlib import Path
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from threading import RLock
from functools import lru_cache
import array, wave, io, socket
from urllib.request import Request, urlopen

BASE = Path(__file__).resolve().parent
DATA = BASE/'private'
HOST = '127.0.0.1'
PORT = 47833
server_port=None
URL = f'http://{HOST}:{PORT}'
TOKEN = secrets.token_hex(24)
archive = json.loads((BASE/'archive.json').read_text())
lock=RLock()
class PanelServer(ThreadingHTTPServer):
    # Windows SO_REUSEADDR can let a stale worker keep answering on the same port.
    allow_reuse_address = os.name!='nt'
    def server_bind(self):
        if os.name=='nt':
            self.socket.setsockopt(socket.SOL_SOCKET,socket.SO_EXCLUSIVEADDRUSE,1)
        super().server_bind()

def choices():
    return json.loads((BASE/'choices.json').read_text('utf8'))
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

def copied_count(events):
    marker=DATA/'copied.txt'
    if not marker.exists():
        return 0
    last=marker.read_text('utf8').strip()
    return next((i for i,e in enumerate(events,1) if e['at']==last),0)

def mark_copied(payload):
    # A decision saved during a clipboard write belongs to the next batch.
    events=records('decisions')
    end=payload['end']
    if type(end)!=int or not 0<end<=len(events) or events[end-1]['at']!=payload['at']:
        return False
    if end>copied_count(events):
        temp=DATA/'copied.tmp'
        temp.write_text(events[end-1]['at'],encoding='utf8')
        temp.replace(DATA/'copied.txt')
    return True

def state():
    with lock:
        scan()
        report=json.loads((BASE/'astra.json').read_text('utf8'))
        if PORT==server_port and report.get('preview'):
            import progress
            progress.schedule(sys.modules[__name__],report)
        updates=records('updates')
        if not updates or updates[-1]['at']!=report['at']:
            append('updates',report)
            updates.append(report)
        shots=[json.loads(p.read_text('utf8')) for p in DATA.glob('proof-*.json')]
        events=records('decisions')
        return dict(token=TOKEN, frames=sorted(records('frames'),key=lambda x:x['at'],reverse=True),
                    events=events, copied=copied_count(events), cards=choices(), head=build(), report=report,
                    updates=updates+shots)

@lru_cache(maxsize=4)
def preview(name):
    """Isolate the decision being auditioned. Keep the game assets untouched."""
    rate=48000
    def read(stem,channels=1,start=0):
        with wave.open(str(BASE.parent/'audio'/'ringside'/(stem+'.wav'))) as f:
            assert f.getparams()[:3]==(channels,2,rate)
            f.setpos(start*rate)
            return array.array('h',f.readframes(5*rate))
    if name in ('mix-1-a','mix-1-b'):
        # Two different stretches of the stands, with separate call recordings.
        close=name=='mix-1-b'
        bed=read('crowd',2,2 if close else 14)
        data=array.array('h',(round(s*(.74 if close else .58)) for s in bed))
        call=read('cheer_b' if close else 'cheer_a')
        offset=round((1.85 if close else 1.15)*rate)
        for i,sample in enumerate(call):
            k=2*(offset+i)
            data[k]+=round(sample*(.33 if close else .08))
            data[k+1]+=round(sample*(.27 if close else .11))
    elif name in ('impact-1-a','impact-1-b'):
        # Matched strike order and timing, different source takes, no arena bed.
        heavy=name=='impact-1-b'
        clips=('punch_c','hook_b','body_c','kick_a') if heavy else ('punch_a','hook_a','body_a','kick_c')
        data=array.array('h',[0])*(rate*10)
        for clip,t,level in zip(clips,(.35,1.35,2.55,3.85),(.53,.73,.68,.85)):
            bass=0
            samples=[]
            for s in read(clip):
                bass+=.05*(s-bass)
                samples.append(.35*s+1.25*bass if heavy else 1.2*s-.66*bass)
            gain=level*27000/max(map(abs,samples))
            for i,sample in enumerate(samples):
                k=2*(round(t*rate)+i)
                data[k]=data[k+1]=round(sample*gain)
    else:
        raise ValueError('Unknown preview')
    for i in range(9600):
        data[i]=round(data[i]*i/9600)
        data[-1-i]=round(data[-1-i]*i/9600)
    buf=io.BytesIO()
    with wave.open(buf,'wb') as f:
        f.setparams((2,2,48000,0,'NONE','uncompressed'))
        f.writeframes(data.tobytes())
    return buf.getvalue()

def decide(d):
    card=next(c for c in choices() if c['id']==d['card'])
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
    def setup(self):
        super().setup()
        self.connection.settimeout(8)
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
        if self.path=='/proof-state':
            return self.reply(dict(cards=choices(),frames=[x for x in records('frames')
                                    if x['stage']=='Opening guard'],events=[]))
        route=self.path.partition('?')[0]
        if re.fullmatch(r'/(mix|impact)-1-[ab]\.wav',route):
            return self.reply(preview(route[1:-4]),200,'audio/wav')
        static={'/':('index.html','text/html; charset=utf-8'),'/sunny.css':('sunny.css','text/css'),
                '/panel.js':('panel.js','text/javascript')}
        static.update({'/looks.js':('looks.js','text/javascript; charset=utf-8'),
                       '/looks.css':('looks.css','text/css; charset=utf-8')})
        for asset in ('arena','blue','red','fight'):
            static[f'/art-{asset}.webp']=(f'art-{asset}.webp','image/webp')
        if self.path in static and (BASE/static[self.path][0]).is_file():
            name,mime=static[self.path]
            return self.reply((BASE/name).read_bytes(),200,mime)
        if re.fullmatch('/[a-f0-9]{64}.png',self.path):
            p=DATA/self.path[1:]
            if not p.exists(): p=BASE/'previews'/self.path[1:]
            if p.exists():return self.reply(p.read_bytes(),200,'image/png')
        return self.reply({},404)
    def do_POST(self):
        if not (self.valid() and self.path in ('/decision','/copied') and self.headers.get('Origin')==URL
                and self.headers.get('X-Panel')==TOKEN):
            return self.reply({},403)
        try:
            n=int(self.headers['Content-Length'])
            if not 0<n<=10000:raise ValueError()
            payload=json.loads(self.rfile.read(n))
            with lock:
                ok=mark_copied(payload) if self.path=='/copied' else decide(payload)
            return self.reply({'saved':ok},200 if ok else 409)
        except (ValueError,TypeError,KeyError,StopIteration,AttributeError):
            return self.reply({},400)

def test():
    import tempfile,threading
    global DATA, URL
    with tempfile.TemporaryDirectory() as tmp:
        DATA=Path(tmp)
        with PanelServer((HOST,0), Handler) as srv:
            URL=f'http://{HOST}:{srv.server_port}'
            try:
                with PanelServer(srv.server_address,Handler):
                    raise AssertionError('Two board servers bound the same port')
            except OSError:
                print('Duplicate board listener blocked')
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
            cards=first['cards']
            assert len({c['id'] for c in cards})==len(cards)
            digests=set()
            for kind in ('mix','impact'):
                for side in 'ab':
                    clip=get('/'+kind+'-1-'+side+'.wav?v=2')
                    with wave.open(io.BytesIO(clip)) as w:
                        assert w.getparams()[:4]==(2,2,48000,240000)
                        pcm=w.readframes(w.getnframes())
                    digests.add(hashlib.sha256(pcm).digest())
                    samples=array.array('h',pcm)
                    assert 0<max(map(abs,samples))<32767
                    assert any(samples[:24000]) == (kind=='mix')
                    assert (samples[::2]==samples[1::2]) == (kind=='impact')
            assert len(digests)==4, 'Duplicate audio across decision cards'
            print(len(cards),'unique cards, four distinct crowd-only / strike-only previews')
            # A completed project can have an empty queue. Test persistence in isolation.
            from unittest.mock import patch
            card=dict(id='qa',title='Test choice',options=[['Test','Only in this check']])
            payload=dict(card=card['id'],option=card['options'][0][0],action='Revise',note='QA only',revision=0)
            req=Request(URL+'/decision',json.dumps(payload).encode(),{'Origin':URL,'X-Panel':first['token']})
            with patch(__name__+'.choices',return_value=[card]):
                assert json.loads(urlopen(req).read())['saved']
            assert json.loads(get())['events']==records('decisions') and records('decisions')[0]['note']=='QA only'
            print('Decision saved, reloaded and read from isolated log')
            batch=json.loads(get())
            assert batch['copied']==0
            def acknowledge(snapshot):
                data={'end':len(snapshot['events']),'at':snapshot['events'][-1]['at']}
                request=Request(URL+'/copied',json.dumps(data).encode(),{'Origin':URL,'X-Panel':first['token']})
                assert json.loads(urlopen(request).read())['saved']
            with lock:
                append('decisions',dict(batch['events'][0],at=stamp(),note='Later edit'))
            acknowledge(batch)
            newer=json.loads(get())
            assert [e['note'] for e in newer['events'][newer['copied']:]]==['Later edit']
            acknowledge(newer)
            acknowledge(batch)
            final=json.loads(get())
            assert final['copied']==len(final['events'])==2
            print('Copy boundary survived reload and stale acknowledgement, kept later edit and history')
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
            server=PanelServer((HOST,PORT),Handler)
            server_port=server.server_port
        except OSError:
            if b'Design Decision Panel' not in urlopen(URL,timeout=2).read(): raise
            server=None
        if '--background' not in sys.argv: webbrowser.open(URL)
        if server: server.serve_forever()
