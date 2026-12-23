"""Under Glass | 64 beats. Build the stereo master from Petriverse's own stems."""
import subprocess
import sys
from pathlib import Path
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / "prototype/assets/audio"
RATE, BEAT, FRAMES = 48000, 60/88, 2618
N = FRAMES * RATE // 60
TAU = np.pi*2
rng = np.random.default_rng(1168)
mix, room, orchestra = (np.zeros((N, 2)) for _ in range(3))


def read(name, start=0, length=50):
    buf = subprocess.check_output(["ffmpeg","-v","error","-ss",str(start),"-i",
        str(ASSETS/(name+".ogg")),"-t",str(length),"-ac","2","-ar",str(RATE),"-f","f32le","-"])
    return np.frombuffer(buf, np.float32).reshape(-1, 2).astype(float)


def time(seconds):
    return np.arange(int(seconds*RATE)) / RATE


def smooth(x):
    x = np.clip(x, 0., 1.)
    return x*x*(3-2*x)


def lay(bus, at, wave, volume=1., pan=0., send=0.):
    start = round(at*BEAT*RATE)
    left, right = max(0, start), min(N, start+len(wave))
    if right <= left:
        return
    w = wave[:,None] if wave.ndim == 1 else wave
    w = w[left-start:right-start] * volume * np.sqrt([1.-pan, 1.+pan])
    bus[left:right] += w
    if send:
        room[left:right] += send*w


def fx(name, at, gain, pan=0., speed=1.):
    w = read(name)
    w /= abs(w).max()
    if speed != 1.:
        t = np.arange(0, len(w), speed)
        w = np.array([np.interp(t, np.arange(len(w)), c) for c in w.T]).T
    lay(mix, at, w, gain, pan, .21)


def hz(note):
    return 440*2**((note-69)/12)


def air(t, center, width=1.):
    freq = np.maximum(1., np.fft.rfftfreq(len(t),1/RATE))
    spectrum = np.exp(-.5*(np.log2(freq/center)/width)**2)
    w = np.fft.irfft(np.fft.rfft(rng.normal(size=len(t))) * spectrum, n=len(t))
    return w/np.std(w)


def surge(at, length, volume, pan=.45, freq=680):
    # A band of broad current swells up, then a narrower, faster hiss passes by.
    t = time(length+.8)
    x = t-length
    for side in (-1, 1):
        early = smooth(t/length)**2 * np.exp(-np.maximum(0.,x)*5)
        rush = np.exp(-abs(x-.032*side)*11)
        w = air(t, freq*.35,.82)*early + air(t,freq*2.9,1.1)*rush*.64
        w *= smooth((t[-1]-t)*4)
        lay(mix,at-length/BEAT,w,volume*(.64 if at in (4,6,12,22,26.9,31.86,44,45,46,47) else .92),side*pan,.24)


def drum(b, v, base=47., heavy=False):
    t = time(2.1 if heavy else .91)
    sweep = base*t + 3.5*(1.-np.exp(-20*t)) + .49*(1.-np.exp(-105*t))
    env = smooth(t*280) * np.exp(-t*(2.95 if heavy else 7)) * smooth((t[-1]-t)*5.)
    skin = np.sin(TAU*sweep) + .38*np.sin(TAU*sweep*1.52) + .21*np.sin(TAU*sweep*2.004)
    skin += .22*air(t,280,1.3)*np.exp(-t*22) + .12*air(t,1300)*np.exp(-t*65)
    lay(mix, b, skin*env, v, 0., .27 if heavy else .14)


def bell(b, midi, level, pan=0., length=2.45, slide=0.):
    t = time(length)
    phase = TAU*hz(midi)*(t + .009*slide*(1.-np.exp(-36*t)))
    env = smooth(t*173)*np.exp(-t*4.6/length)*smooth((length-t)*4.)
    w = np.sin(phase)+.49*np.sin(phase*2.002)*np.exp(-t*3)
    w += .29*np.sin(phase*3.984)*np.exp(-t*7)+.19*np.sin(phase*6.727)*np.exp(-t*13)
    w += air(t,2450,1.3)*.24*np.exp(-64*t)
    lay(orchestra,b,w*env,level,pan,.64)


def bowed(b, note, length, volume, spread=.65, attack=.38):
    t = time(length*BEAT)
    amp = smooth(t/attack)*smooth((t[-1]-t)/min(.59,t[-1]*.5))*(.82+.18*np.sin(4*t))
    for side in (-1,1):
        f = hz(note)*2**((side*.068)/12)
        phase = TAU*f*(t+.00012*np.sin(t*TAU*4.7+side)+.00038*np.sin(t*3.1+side))
        w = sum(np.sin(n*phase+rng.uniform(0,TAU))*n**(-1.19) for n in range(1,12))
        w += .077*air(t,830,1.17)
        lay(orchestra,b,w*amp,volume,side*spread,.36)


def pulse(b, note, vol, pan):
    t = time(.42)
    p = TAU*hz(note)*t
    wave = np.sin(p)+.47*np.sin(2*p)+.31*np.sin(3*p)+.17*np.sin(4*p)
    env = smooth(t/.035) * np.exp(-t*10.2) * smooth((.42-t)*9.)
    lay(orchestra,b,(wave+.14*air(t,1390))*env,vol,pan,.23)


# Catch the rubato between the two main phrases in Blue Deep, then let the
# title resolve to a sustained B flat while the original piano recedes.
original = read("petriverse-blue-deep", 76.54, 44.)
b = np.arange(N)/RATE/BEAT
indices = np.arange(N)+RATE*np.interp(b,[0,4,8,12,16,26,40,56,64],[0,0,.04,.12,.201,.19,.16,.13,.12])
piano = np.array([np.interp(indices, np.arange(len(c)), c) for c in original.T]).T
fader = np.interp(b,[0,.12,4,10,15,17,21,27.5,28,31,36,39,42,47,52,55,56,58,60,64],
                   [0,1.15,1.11,1.22,1.28,1.10,1.,.61,.75,.73,.97,.98,1.05,.96,.93,.5,1.,.91,.0,.0])
orchestra += piano * fader[:,None]
# The same descending fifths as the piano, with a gradually widening field.
chords = [(34,53,62),(29,53,60),(39,55,65),(39,55,62),
          (31,58,65),(39,58,65),(34,53,62),(29,53,60),
          (31,58,65),(39,55,62),(34,53,62),(29,53,60),
          (31,58,65),(39,55,67),(34,53,62)]
for k,(root,mid,high) in enumerate(chords):
    beat = k*4
    length = 7.55 if k==14 else 4.52
    dyn = [.67,.51,.65,.54,.88,.82,.95,1.17,1.,1.04,1.,1.27,1.39,1.26,.91][k]
    bowed(beat-.14,root,length,.035*dyn,.18,.16)
    bowed(beat+.06,mid,length-.14,.019*dyn)
    bowed(beat+.48,high,length-.44,.015*dyn,.87,.83)
    if 4<=k<=13:
        seq = (root+12, mid, root+19, mid+12, root+12, root+19, mid, high)
        for j,note in enumerate(seq):
            at = beat+.5*j
            if 27.3<at<28 or 38.25<at<40 or at>54.5:
                continue
            v = .060 * dyn * [1.,.63,.79,.47,.84,.54,.71,.615][j]
            pulse(at,note,v,(-1)**j*.46)
            if 43.5<=at<52 and j%2==1:
                pulse(at+.25,mid,.031,(-1)**j*.62)


# Wide water, then glass harmonics and low, close impacts.
for at,length,level,pan,freq in [
    (.74,.5,.020,.75,740),(4,1.46,.019,.9,605),(6,.69,.013,.7,1310),
    (8,1.13,.028,.78,910),(12,1.55,.021,.95,670),(16,1.24,.019,.85,1250),
    (20,1.72,.026,.71,490),(22,.63,.021,.89,540),(24,1.31,.029,.8,1850),
    (26.9,.7,.015,.7,1170),(28,1.1,.027,.91,370),(31.86,.86,.023,.85,450),
    (35.62,2.5,.013,.92,650),(38.64,1.8,.015,.8,1550),(42,1.,.025,.87,920),
    (44,.74,.022,.62,1780),(45,.39,.014,.82,620),(46,.38,.016,.79,1260),
    (47,.4,.019,.81,810),(48,1.57,.032,.86,525),(51.9,1.63,.040,.93,1100),
    (54.89,1.69,.023,.86,1370),(56.42,.97,.034,.82,705)]:
    surge(at,length,level,pan,freq)

for at,vol,note in [(0,.20,34),(4,.17,29),(8,.19,39),(16,.22,31),
                    (20,.21,39),(24,.26,34),(28,.27,29),(32,.24,31),
                    (39,.28,39),(42,.21,34),(44,.22,29),(48,.28,31),
                    (52,.30,39),(56.34,.26,34)]:
    drum(at,vol,hz(note),True)
for at in [2, 6, 11.5, 12, 14, 18,19.5,21.5,22,23.5,25,26,26.75,27,
           29.5,30,31.5,33,33.5,34,35,35.5,36,37,37.5,38,
           40,41.5,43.5,44.5,45,45.75,46,46.5,47,47.5,49,49.5,50,50.5,51,51.5,53,53.5,54]:
    drum(at, (.106 if at%1==0 else .068)*(1.27 if at>42 else 1.), 68 if at%1==0 else 87)

# A falling/answering figure on the title, varied over the three actions.
for at,note,gain,pan in [
    (.16,82,.062,-.25),(.43,89,.04,.4),(2.,77,.045,.21),(4.,72,.05,-.42),(4.51,77,.046,.45),
    (6.,81,.048,-.19),(6.51,84,.038,.47),(8.,79,.076,.48),(9.,70,.041,-.51),(11.,74,.039,-.18),
    (16.05,74,.069,.31),(16.5,77,.052,-.41),(17.01,82,.073,.43),
    (20.,79,.051,.61),(22.,75,.061,-.29),(24.,82,.048,.39),(25.5,77,.038,-.43),
    (27.02,70,.064,.08),(28.,65,.064,.53),
    (39.,75,.082,.32),(39.5,79,.068,-.32),(40.,82,.077,.37),(42.,86,.079,-.35),
    (44.,72,.069,-.45),(45.,77,.063,.27),(46.,81,.069,-.17),(47.,84,.082,.26),
    (48.,86,.081,.04),(49.5,82,.058,.29),(50.,81,.064,-.4),(51.,77,.06,.26),
    (52.,79,.094,-.44),(52.5,82,.068,.36),(53.,87,.067,.42),
    (56.36,70,.086,-.11),(56.43,77,.067,.39),(56.54,82,.077,-.33),
    (57.,86,.047,.47),(59.,77,.043,-.32),(60.,82,.049,.11)]:
    bell(at,note,gain,pan,3.46 if at>55 else 2.56)
for at in (.26,4.11,7.75,17.33,22.,33.8,40.76,53.2,61.01):
    for i in range(rng.integers(3,7)):
        bell(at+i*.083+rng.random()*.08, rng.choice([65,70,77,82,89]),rng.uniform(.008,.021),
             rng.uniform(-.83,.83),rng.uniform(.14,.32),rng.uniform(-.85,-.36))

# Hit times from the 60 Hz capture. Both loops pay out 42 frames after release.
for first,points,close in [(491,[21,62,103],164),(1309,[153,190,227],286)]:
    for i,index in enumerate(points):
        fx("connect",(first+index)/60/BEAT,.176,[-.41,-.24,.37][i],.90*2**(i*2/12))
    fx("close",(first+close)/60/BEAT,.206)
    fx("absorb",(first+close+42)/60/BEAT,.151,.07)
for at in [0.,2.,8.,30.,32.,34.,36.,54.]:
    fx("heartbeat",at,.094)
fx("swell",6.16,.071,-.34)
fx("fracture",26.93,.12,-.17,.84)
fx("fracture",48.11,.17,.21,.74)
fx("evolve",51.78,.17,.11,.97)
fx("swell",55.65,.118)

# Diffuse returns, with a different delay on the two sides.
for i in range(29):
    seconds = .059+.029*i+.0013*i*i
    delay = int(seconds*RATE)
    gain = .139*np.exp(-1.88*seconds)
    mix[delay:] += gain * room[:-delay,::(-1 if i%2 else 1)]
for start,low,end in [(27.16,.34,28.),(38.1,.19,39.),(54.31,.06,56.)]:
    orchestra *= (1.-(1.-low)*smooth((b-start)/(end-start-.16))*smooth((end-b)/.115))[:,None]
mix += orchestra
mix *= (smooth(b*42)*smooth((64-b)/2.18))[:,None]
mix = .98*np.tanh(mix*1.63)
out = Path(sys.argv[1])
subprocess.run(["ffmpeg","-y","-v","error","-f","f32le","-ac","2","-ar",str(RATE),
                "-i","-","-c:a","pcm_s24le",str(out)],input=mix.astype("<f4").tobytes(),check=True)
print("Wrote",out,N,"samples. Peak %.1f dBFS" % (20*np.log10(abs(mix).max())))
