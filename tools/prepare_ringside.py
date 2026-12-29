"""Bake the local original takes into PCM clips for fight_audio.gd (Python stdlib)."""
from array import array
from pathlib import Path
from math import sin, cos, pi, sqrt, tanh
import wave

BASE = Path(__file__).resolve().parents[1] / 'audio'
OUT = BASE / 'ringside'
OUT.mkdir(exist_ok=True)
RATE = 48000


def take(seconds):
    names = {12:'12s-cffa9cfcbb7a', 8:'8s-68e2f8144d3f', 13:'13s-95e564bbbe82', 24:'24s-7f8a90692181'}
    with wave.open(str(BASE/'originals'/f'music-{names[seconds]}.wav')) as w:
        return read_pcm(w)


def read_pcm(w):
    assert w.getparams()[:3] == (2, 2, RATE)
    return array('h', w.readframes(w.getnframes()))


def write(name, samples, channels=1, normalize=True):
    peak = max(map(abs, samples))
    scale = 26028 / peak if normalize else 1
    data = array('h', (round(s * scale) for s in samples))
    with wave.open(str(OUT / (name + '.wav')), 'wb') as w:
        w.setparams((channels, 2, RATE, 0, 'NONE', 'uncompressed'))
        w.writeframes(data.tobytes())


def cut(data, start, end, fade=.09, attack=.002, speed=1):
    pos = round(start * RATE)
    n = round((end - start) * RATE / speed)
    def mono(k):
        return (data[2*k] + data[2*k+1]) * .5
    buf = []
    for i in range(n):
        t = i * speed
        k = pos + int(t)
        x = mono(k) + (mono(k+1) - mono(k)) * (t - int(t))
        buf.append(x * min(1, i / (RATE*attack), (n-1-i) / (RATE*fade)))
    peak = max(map(abs, buf))
    return [s / peak for s in buf]


def strikes():
    gloves, skin = take(12), take(8)
    thuds = [.2, .53, .76, 2.465, 4.14, 6.07, 8.08, 10.165]
    cracks = [.49, 2.68, 4.24, 5.42, 7.37]
    # Each mix pairs different performances. Offset the lower transient by a few ms.
    for cue, variants in {
        'punch': [(0,2,.48,1.04),(2,0,.53,1.03),(3,4,.46,1.07),(1,1,.41,1.0)],
        'hook': [(5,0,.62,.97),(6,3,.54,1.01),(7,1,.57,.99)],
        'kick': [(7,3,.92,.89),(5,4,.80,.91),(6,1,.87,.92)],
        'body': [(3,2,.12,.87),(4,4,.17,.94),(6,2,.14,.95)],
        'teep': [(4,2,.28,.86),(2,4,.21,.9),(7,0,.25,.95)],
        'block': [(1,4,.26,1.14),(0,1,.22,1.11),(2,2,.29,1.09)]
    }.items():
        for letter, (g,p,mix,speed) in zip('abcdefgh',variants):
            at = thuds[g]
            end = min(at + .52, thuds[g+1] - .028 if g+1 < len(thuds) else 11.96)
            hit = cut(gloves, at-.012, end, .074, speed=speed)
            slap = cut(skin, cracks[p]-.007, cracks[p]+.14, .048, speed=speed)
            for i, x in enumerate(slap[:len(hit)]):
                hit[i] += x * mix
            write(cue+'_'+letter, hit)


def ambience():
    data = take(24)
    cross = 2 * RATE
    frames = len(data)//2 - cross
    buf = array('f')
    # Preserve the stereo image and fold the last two seconds into the start.
    for i in range(cross):
        t = (i / cross) * pi / 2
        for c in (0,1):
            buf.append(data[(frames+i)*2+c]*cos(t) + data[i*2+c]*sin(t))
    buf.extend(array('f',data[cross*2:frames*2]))
    gain = 3000 / sqrt(sum(s*s for s in buf)/len(buf))
    limited = array('f', (24500 * tanh(s*gain/24500) for s in buf))
    rms = sqrt(sum(s*s for s in limited)/len(limited))
    write('crowd', [s*(2603/rms) for s in limited], 2, False)
    cheering = take(13)
    for cue, start, end, fade in [('cheer_a',.01,2.4,.4),('cheer_b',2.92,5.48,.5),
                                  ('ko_a',5.96,12.99,1.7),('ko_b',6.26,12.4,1.2)]:
        write(cue,cut(cheering,start,end,fade,.095))


def ringside():
    with wave.open(str(BASE/'originals'/'music-12s-d7843865c879.wav')) as w:
        misc = read_pcm(w)
    write('bell_a',cut(misc,.056,3.06,.53))
    for k,t in zip('abc',[3.29,4.41,6.32]):
        write('swing_'+k,cut(misc,t,t+.56,.12,.046))
    for k,t in zip('ab',[9.09,10.51]):
        write('mat_'+k,cut(misc,t,t+1.23,.25))


def dry_strikes():
    """Apply the approved panel EQ offline, preserving the original variants."""
    (OUT / 'dry').mkdir(exist_ok=True)
    for kind in ('punch','hook','body','kick'):
        for src in OUT.glob(kind + '_?.wav'):
            with wave.open(str(src),'rb') as w:
                assert w.getparams()[:3] == (1, 2, RATE)
                samples = array('h', w.readframes(w.getnframes()))
            bass = 0
            result = []
            for sample in samples:
                bass += .05 * (sample - bass)
                result.append(1.2 * sample - .66 * bass)
            write('dry/' + src.stem, result)


if __name__ == '__main__':
    strikes()
    ringside()
    ambience()
    dry_strikes()
