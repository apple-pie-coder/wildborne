#!/usr/bin/env python3
"""Synthesises every sound in the game. Original work: no recordings are used."""
import os, wave
import numpy as np
OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "assets", "audio")); SR = 44100; rng = np.random.default_rng(7)
def noise(n): return rng.normal(0, 1, n)
def band(x, lo, hi, soft=.35):
    f = np.fft.rfftfreq(len(x), 1/SR)+1e-9; g = 1/(1+(lo/f)**(2/soft))/(1+(f/hi)**(2/soft)); return np.fft.irfft(np.fft.rfft(x)*g, len(x))
def slow(n, period, lo=0., hi=1.):
    """Smooth random movement that joins up at the ends, so loops have no seam."""
    k = max(int(n/SR/period), 2); c = rng.random(k); t = np.arange(n)/n*k; i = t.astype(int) % k; f = t % 1; f = f*f*(3-2*f); return lo+(hi-lo)*(c[i]*(1-f)+c[(i+1) % k]*f)
def env(n, a, d, p=2.): t = np.arange(n)/SR; return np.minimum(t/a, 1)*np.exp(-np.maximum(t-a, 0)/d*p)
def save(name, x, peak=.8):
    x = x/np.max(np.abs(x))*peak; os.makedirs(OUT, exist_ok=True)
    with wave.open(f"{OUT}/{name}.wav", "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x*32767).astype("<i2").tobytes())
def sec(s): return int(s*SR)
def tone(f, n, decay): t = np.arange(n)/SR; return np.sin(2*np.pi*f*t)*np.exp(-t/decay)
def thud_like(n, i): return band(noise(n), 50, 240)*env(n, .006, .07)+tone(78+i*6, n, .05)*.5
def grains(n, count, lo, hi, length, start=0., spread=1., p=2.):
    """Many tiny crackles: leaves, gravel, splintering wood."""
    x = np.zeros(n)
    for _ in range(count):
        m = sec(length*rng.uniform(.4, 1.6)); at = int((start+spread*rng.random()**p)*n)
        if at+m < n: x[at:at+m] += band(noise(m), lo, hi)*np.hanning(m)*rng.uniform(.2, 1)
    return x
# ---- ambience, all seamless loops
n = sec(16); save("wind_loop", band(noise(n), 90, 420)*slow(n, 2.6, .25, 1)+.35*band(noise(n), 700, 2600)*slow(n, 1.7, 0, 1)**2, .6)
n = sec(12); w = band(noise(n), 250, 1400)*slow(n, .9, .1, 1)**2+.6*band(noise(n), 120, 420)*slow(n, 1.6, .2, 1); save("water_loop", w, .55)
n = sec(8); t = np.arange(n)/SR; x = np.zeros(n)
for f, r, ph, a in ((4300, 2.25, 0, 1), (4720, 2.75, .4, .6), (3900, 1.875, .7, .5)): x += a*np.sin(2*np.pi*f*t)*np.clip(np.sin(2*np.pi*(r*t+ph)), 0, 1)**.6*(.5+.5*np.sin(2*np.pi*r*16*t))
save("crickets_loop", x, .35)
def bird(notes, wob=0.):
    o = []
    for f0, f1, d, gap in notes: m = sec(d); s = np.linspace(0, 1, m); f = f0+(f1-f0)*s+wob*np.sin(2*np.pi*28*s*d); o += [np.sin(2*np.pi*np.cumsum(f)/SR)*np.sin(np.pi*s)**.7+.12*np.sin(4*np.pi*np.cumsum(f)/SR)*np.sin(np.pi*s), np.zeros(sec(gap))]
    o = np.concatenate(o+[np.zeros(sec(.8))]); e = o.copy()
    for d, g in ((.09, .18), (.17, .12), (.31, .07)): e[sec(d):] += o[:-sec(d)]*g
    return e
save("bird_1", bird([(3100, 3900, .09, .05), (3900, 3200, .12, .06), (3300, 4300, .08, .04), (4300, 3000, .20, .1)]), .5); save("bird_2", bird([(2600, 2450, .28, .10), (2100, 2050, .34, .1)]), .45); save("bird_3", bird([(4600+i*30, 4100, .045, .035) for i in range(9)], 120), .4)
n = sec(1.8); s = np.arange(n)/SR; save("owl", sum(np.where((s > a) & (s < a+d), np.sin(2*np.pi*(385-18*(s-a)/d)*s)*np.sin(np.pi*np.clip((s-a)/d, 0, 1))**.8, 0) for a, d in ((.0, .16), (.32, .14), (.52, .75))), .5)
# ---- footsteps
for i in range(4):
    n = sec(.32); thud = band(noise(n), 50, 170)*env(n, .006, .07)
    save(f"step_grass_{i+1}", thud*1.1+.5*grains(n, 46, 900, 5200, .012, .02, .55), .5); save(f"step_forest_{i+1}", thud+.75*grains(n, 34, 1400, 7000, .008, .02, .6), .55)
    save(f"step_stone_{i+1}", band(noise(n), 350, 2200)*env(n, .002, .035)+.4*grains(n, 14, 2000, 8000, .006, .05, .5)+.5*thud, .5); save(f"step_shore_{i+1}", .7*thud+grains(n, 60, 1500, 6500, .007, .01, .55, 1.4), .55)
    n = sec(.6); save(f"step_water_{i+1}", band(noise(n), 300, 2400)*env(n, .02, .16)+sum(np.roll(tone(rng.uniform(500, 1300), n, .02), sec(rng.uniform(.05, .35))) for _ in range(6))*.25, .5)
# ---- actions
for i in range(3):
    n = sec(.55); save(f"chop_{i+1}", band(noise(n), 700, 4200)*env(n, .001, .03)*1.6+tone(170+i*14, n, .07)*1.1+tone(410+i*31, n, .045)*.7+.35*grains(n, 16, 1500, 6000, .006, .04, .5), .85)
    n = sec(.6); save(f"gather_{i+1}", grains(n, 90, 900, 5600, .016, .0, .85, 1.1), .5)
n = sec(3.4); fall = np.zeros(n); fall[:] = grains(n, 60, 500, 3200, .02, .0, .42, .8)*1.2+band(noise(n), 300, 2800)*np.interp(np.arange(n)/SR, [0, .8, 1.7, 1.8, 2.3, 3.4], [0, .15, .8, .9, .15, 0]); hit_ = sec(1.75); fall[hit_:] += (band(noise(n-hit_), 35, 160)*env(n-hit_, .008, .35))*7; save("tree_fall", fall, .9)
n = sec(.28); save("pickup", band(noise(n), 500, 3000)*env(n, .015, .07)+tone(240, n, .04)*.8, .45); n = sec(.5); save("tool_break", tone(1850, n, .10)+.7*tone(2790, n, .06)+band(noise(n), 800, 6000)*env(n, .001, .05)*1.5, .6)
n = sec(1.1); s = np.zeros(n)
for k in range(3): at = sec(.08+k*.32); m = sec(.16); f = np.linspace(260, 520, m); s[at:at+m] += np.sin(2*np.pi*np.cumsum(f)/SR)*np.hanning(m)
save("drink", s+.25*band(noise(n), 400, 2600)*slow(n, .16, 0, 1), .5); n = sec(1.0); s = np.zeros(n)
for k in range(4): at = sec(.02+k*.23); m = sec(.15); s[at:at+m] += grains(m, 26, 700, 5200, .010, 0, .8, 1.2)
save("eat", s, .5); n = sec(1.4); save("splash", band(noise(n), 250, 3200)*env(n, .02, .42)+.5*band(noise(n), 60, 260)*env(n, .01, .2), .8)
n = sec(.45); save("hurt", band(noise(n), 60, 300)*env(n, .004, .10)*1.4+tone(95, n, .09), .7); n = sec(.35); save("swing", band(noise(n), 400, 1700)*np.hanning(n)**2, .4); n = sec(.5); save("land", band(noise(n), 45, 220)*env(n, .004, .10)*1.6+.3*grains(n, 24, 1000, 5000, .01, .02, .5), .65)
n = sec(.07); save("ui_move", tone(620, n, .012)+.3*band(noise(n), 1500, 5000)*env(n, .001, .008), .22); n = sec(.16); save("ui_accept", tone(420, n, .035)+.6*tone(630, n, .05), .3); n = sec(.2); save("ui_back", tone(360, n, .05)+.5*tone(270, n, .06), .3)
# ---- added in version 0.2. New sounds go at the end, so the random numbers of older ones stay the same
for i in range(4):
    n = sec(.42); save(f"step_snow_{i+1}", .5*thud_like(n, i)+.9*grains(n, 70, 1800, 6500, .010, .03, .62, 1.2)+.35*band(noise(n), 500, 1800)*env(n, .05, .12), .5); save(f"step_mud_{i+1}", .7*thud_like(n, i)+.6*band(noise(n), 180, 1100)*env(n, .03, .09)+sum(np.roll(tone(rng.uniform(260, 620), n, .025), sec(rng.uniform(.08, .22))) for _ in range(4))*.22, .5)
# ---- added in version 0.3
n = sec(9); base = band(noise(n), 60, 420)*slow(n, .35, .35, 1)*.9+band(noise(n), 420, 1500)*slow(n, .22, .05, .6)*.25; snaps = grains(n, 170, 1400, 8000, .005, .01, .97, 1.)*1.5+grains(n, 26, 500, 3500, .014, .01, .97, 1.)*2.2; save("fire_loop", base/np.std(base)+snaps/np.std(snaps)*.75, .6)
n = sec(1.3); save("ignite", band(noise(n), 160, 1300)*np.interp(np.arange(n)/SR, [0, .10, .32, 1.3], [0, .2, 1, 0])**1.4+.5*grains(n, 40, 1500, 7000, .006, .15, .8, 1.), .55); n = sec(1.5); save("extinguish", band(noise(n), 2200, 9000)*env(n, .02, .65), .4)
for i in range(3):
    n = sec(.5); save(f"pick_{i+1}", band(noise(n), 1500, 8000)*env(n, .0008, .018)*1.7+tone(1180+i*140, n, .035)*.7+tone(2330+i*210, n, .022)*.5+tone(150, n, .04)*.9+.3*grains(n, 18, 2000, 8000, .005, .05, .6), .8)
n = sec(1.7); save("rock_break", band(noise(n), 40, 260)*env(n, .004, .22)*3+band(noise(n), 500, 4000)*env(n, .002, .09)*1.3+1.3*grains(n, 60, 300, 2600, .022, .03, .75, 1.5), .9)
n = sec(.55); save("craft_done", tone(196, n, .05)*.9+band(noise(n), 500, 3200)*env(n, .002, .03)+np.roll(tone(262, n, .07)*.7+band(noise(n), 700, 3600)*env(n, .002, .025)*.7, sec(.13)), .45); n = sec(.7); save("place", thud_like(n, 1)*1.4+grains(n, 50, 600, 4200, .014, .0, .7, 1.3), .6)
for i in range(2): n = sec(.45); save(f"cloth_{i+1}", band(noise(n), 600, 5200)*np.hanning(n)**2*slow(n, .06, .2, 1)+.5*grains(n, 40, 1500, 6500, .008, .05, .8, 1.), .4)
# ---- added in version 0.4
def knock(n, f, at=0.): return np.roll(band(noise(n), 350, 2600)*env(n, .001, .03)*1.5+tone(f, n, .06)+.6*tone(f*2.35, n, .035), sec(at))
for i in range(3):
    n = sec(.6); save(f"build_{i+1}", knock(n, 205+i*17)+.35*knock(n, 235+i*13, .11)+.2*grains(n, 14, 1200, 5000, .007, .05, .5), .8)
    n = sec(.7); save(f"build_stone_{i+1}", band(noise(n), 900, 6000)*env(n, .001, .022)*1.3+tone(900+i*90, n, .03)*.5+1.1*thud_like(n, i)+.5*grains(n, 30, 700, 4200, .016, .06, .6), .8)
    n = sec(.9); save(f"take_down_{i+1}", knock(n, 180+i*15)+.7*knock(n, 260+i*20, .16)+.8*grains(n, 34, 400, 3000, .02, .1, .7, 1.2), .75)
n = sec(2.0); save("collapse", band(noise(n), 40, 260)*env(n, .02, .5)*2.4+sum(knock(n, rng.uniform(140, 320), rng.uniform(.02, .9))*rng.uniform(.4, 1) for _ in range(12))+grains(n, 90, 400, 3400, .022, .02, .7, 1.2)*1.3, .9)
def creak(n, f0, f1): t = np.linspace(0, 1, n); f = f0+(f1-f0)*t+6*np.sin(2*np.pi*3.1*t); p = 2*np.pi*np.cumsum(f)/SR; return band(np.sign(np.sin(p))*np.clip(np.sin(p*.5), 0, 1)**6+.2*noise(n), 300, 2600)*np.hanning(n)*slow(n, .05, .3, 1)
n = sec(.75); save("door_open", creak(n, 70, 118)*.8+.5*knock(n, 300)*.5, .4); n = sec(.8); save("door_close", creak(n, 112, 80)*.45+np.roll(thud_like(n, 2)*1.3+knock(n, 190)*.8, sec(.38)), .55)
n = sec(.6); save("chest_open", creak(n, 95, 150)*.6+.6*knock(n, 240)*.6, .45)
for i in range(4):
    n = sec(.3); save(f"step_wood_{i+1}", band(noise(n), 90, 420)*env(n, .003, .05)*1.2+tone(128+i*11, n, .05)*.8+.35*band(noise(n), 900, 3200)*env(n, .002, .018), .5)
# ---- added in version 0.5: animals, hunting and fishing
def voice(curve, seconds, forms, rough=0., breath=.1, shape=None):
    """A throat: a buzzing tone that follows `curve` (Hz), shaped by resonances (Hz, width, strength)."""
    n = sec(seconds); t = np.linspace(0, 1, n); f = np.interp(t, *zip(*curve)); f = f*(1+rough*slow(n, .012, -1, 1)); p = np.cumsum(f)/SR
    buzz = 2*(p % 1)-1+breath*noise(n); out_ = sum(band(buzz, c-w, c+w)*g for c, w, g in forms)
    return out_*(np.interp(t, [0, .08, .75, 1], [0, 1, .8, 0]) if shape is None else np.interp(t, *zip(*shape)))
def after(*parts):
    """Sounds one after the other, each with its pause before it."""
    total = sum(sec(p)+len(x) for p, x in parts); y = np.zeros(total+1); at = 0
    for p, x in parts: at += sec(p); y[at:at+len(x)] += x; at += len(x)
    return y
def room(x, seconds=1.6, amount=.35):
    """The answer of a valley."""
    tail = sec(seconds); hall = noise(tail)*np.exp(-np.arange(tail)/SR*4.5/seconds); size = len(x)+tail; wet = np.fft.irfft(np.fft.rfft(x, size)*np.fft.rfft(band(hall, 200, 2400), size), size)
    y = np.concatenate([x, np.zeros(tail)]); return y/np.abs(y).max()+wet/np.abs(wet).max()*amount
for i in range(2):
    bark = voice([(0, 380+i*40), (.25, 520+i*30), (1, 260)], .24, [(620, 260, 1.), (1500, 420, .6), (2600, 500, .25)], .10, .5); save(f"deer_alarm_{i+1}", room(bark, .9, .25), .7)
    save(f"boar_grunt_{i+1}", after((0, voice([(0, 62), (.4, 78+i*8), (1, 50)], .26, [(260, 150, 1.), (620, 220, .7), (1300, 300, .25)], .25, .6)), (.09, voice([(0, 70), (1, 48)], .34, [(240, 140, 1.), (560, 200, .7), (1200, 300, .2)], .25, .6))), .65)
    save(f"fox_bark_{i+1}", room(after(*[(.16*(k > 0), voice([(0, 640), (.3, 900+i*60), (1, 480)], .15, [(1000, 350, 1.), (2300, 600, .6)], .2, .7)*(1-.15*k)) for k in range(3)]), .9, .25), .6)
    save(f"duck_quack_{i+1}", after(*[(.07*(k > 0), voice([(0, 175+i*12), (.3, 215+i*10), (1, 165)], .15+.02*k, [(1150, 260, 1.), (2150, 380, .8), (3300, 500, .25)], .05, .25)*(1-.16*k)) for k in range(3+i)]), .55)
    n = sec(4.6); t = np.linspace(0, 1, n); f = np.interp(t, [0, .10, .30, .62, .85, 1], [290, 420+i*50, 560+i*40, 540+i*30, 430, 330])*(1+.012*np.sin(2*np.pi*5.2*t*4.6)*np.interp(t, [0, .3, 1], [0, 1, 1])); p = 2*np.pi*np.cumsum(f)/SR
    save(f"wolf_howl_{i+1}", room((np.sin(p)+.42*np.sin(2*p)+.20*np.sin(3*p)+.07*np.sin(4*p)+.05*band(noise(n), 400, 1600))*np.interp(t, [0, .08, .3, .8, 1], [0, .7, 1, .75, 0]), 2.6, .55), .8)
save("wolf_growl", voice([(0, 58), (.5, 74), (1, 60)], 1.5, [(210, 130, 1.), (520, 200, .8), (1400, 420, .35)], .30, .5, [(0, 0), (.15, .8), (.6, 1), (1, 0)]), .7)
save("wolf_yelp", after((0, voice([(0, 700), (.35, 1500), (1, 820)], .2, [(1200, 500, 1.), (2600, 700, .4)], .04, .15)), (.08, voice([(0, 900), (.3, 1250), (1, 640)], .24, [(1100, 500, 1.), (2400, 700, .35)], .04, .15))), .65)
save("hare_squeal", voice([(0, 1700), (.2, 2500), (.5, 2150), (.7, 2450), (1, 1600)], .55, [(2300, 700, 1.), (4600, 900, .3)], .05, .2), .5)
save("boar_squeal", voice([(0, 620), (.2, 1350), (.6, 1150), (1, 560)], .8, [(1250, 450, 1.), (2700, 800, .6), (4200, 900, .25)], .16, .6), .75)
n = sec(.75); save("bow_draw", creak(n, 60, 130)*.7+.25*band(noise(n), 500, 2600)*np.hanning(n), .3)
n = sec(.5); save("bow_shot", tone(118, n, .075)*1.2+tone(236, n, .04)*.6+band(noise(n), 700, 3800)*env(n, .002, .05)+.5*band(noise(n), 1500, 6000)*env(n, .05, .10), .65)
for i in range(2):
    n = sec(.4); save(f"arrow_hit_{i+1}", thud_like(n, i)*1.5+band(noise(n), 300, 1500)*env(n, .002, .03)+.25*grains(n, 20, 600, 2600, .012, .02, .3), .7)
    n = sec(.35); save(f"arrow_stick_{i+1}", knock(n, 320+i*45)*.8+tone(88, n, .06)*.6, .55)
    n = sec(.8); save(f"butcher_{i+1}", band(noise(n), 700, 4200)*np.hanning(n)*slow(n, .025, 0, 1)*.8+.7*grains(n, 50, 250, 1500, .02, .1, .7, 1.2)+.3*thud_like(n, i), .5)
n = sec(.55); save("cast", band(noise(n), 900, 5200)*np.interp(np.arange(n)/SR, [0, .22, .34, .55], [0, .35, 1, 0])**1.5, .35)
def drops(n, count, lo, hi, till): return sum(np.roll(tone(rng.uniform(lo, hi), n, .018), sec(rng.uniform(.0, till))) for _ in range(count))
n = sec(.5); save("float_splash", band(noise(n), 700, 4200)*env(n, .004, .06)+drops(n, 5, 600, 1500, .2)*.35, .4)
n = sec(.8); save("fish_bite", band(noise(n), 250, 2600)*env(n, .008, .16)+drops(n, 9, 380, 1100, .45)*.45, .7)
n = sec(.7); save("trap_snap", knock(n, 260)*1.1+.6*band(noise(n), 1200, 5200)*env(n, .002, .05)+.4*grains(n, 40, 900, 4600, .012, .08, .7, 1.3), .7)
print(len(os.listdir(OUT)), "sounds,", sum(os.path.getsize(f"{OUT}/{f}") for f in os.listdir(OUT))//1024, "KB")
# Weather. Rain is thousands of small drops, never a tone.
n = sec(13); save("rain_loop", band(noise(n), 900, 7000)*slow(n, .8, .75, 1)+.5*band(noise(n), 250, 1200)*slow(n, 1.3, .6, 1)+.9*grains(n, 900, 1500, 7500, .004, .0, 1., 1.), .5)
n = sec(11); save("rain_roof_loop", band(noise(n), 140, 700)*slow(n, .6, .7, 1)*1.1+1.3*grains(n, 700, 220, 1500, .009, .0, 1., 1.), .5)
n = sec(15); save("storm_loop", band(noise(n), 60, 300)*slow(n, 1.6, .3, 1)**1.5*1.3+.8*band(noise(n), 350, 900)*slow(n, 1.1, 0, 1)**2.5+.3*band(noise(n), 1200, 3600)*slow(n, .8, 0, 1)**3, .65)
for i in range(3):
    n = sec(6.5); t = np.arange(n)/SR; roll = sum(np.exp(-((t-rng.uniform(.1, 3.6))/rng.uniform(.12, .5))**2)*rng.uniform(.3, 1) for _ in range(11)); near = [1., .5, .12][i]
    save(["thunder_near", "thunder_far_1", "thunder_far_2"][i], band(noise(n), 24, 130)*roll*np.exp(-t/2.3)*3+band(noise(n), 110, 420)*roll*np.exp(-t/1.2)*near+near*1.6*band(noise(n), 400, 5000)*env(n, .004, .16), .95)
# Places: water that falls in the dark, paper, drawers and lids, clay, and the moment something is found.
for i in range(3):
    n = sec(1.5); f = [980, 1240, 760][i]; t = np.arange(n)/SR; plink = np.sin(2*np.pi*(f*t+f*.9*(1-np.exp(-t*26))/26))*np.exp(-t/.05)*np.minimum(t/.002, 1); save(f"drip_{i+1}", room(plink+.12*band(noise(n), 1500, 6000)*env(n, .001, .012), 2.2, .7), .5)
for i in range(2):
    n = sec(.6); save(f"paper_{i+1}", band(noise(n), 1800, 9000)*slow(n, .035, 0, 1)**2*np.hanning(n)+.5*grains(n, 34, 2500, 9000, .004, .05, .8, 1.), .4)
    n = sec(.6); save(f"clay_{i+1}", .9*thud_like(n, i)+.9*band(noise(n), 140, 800)*env(n, .04, .11)+sum(np.roll(tone(rng.uniform(180, 420), n, .03), sec(rng.uniform(.06, .24))) for _ in range(5))*.25, .55)
n = sec(1.3); save("search", .5*creak(n, 90, 130)*np.interp(np.arange(n)/SR, [0, .5, .6, 1.3], [1, 1, 0, 0])+grains(n, 70, 400, 3600, .02, .25, .65, 1.)*.9+.4*np.roll(knock(n, 210), sec(.55))+.3*np.roll(knock(n, 330), sec(.85)), .5)
n = sec(3.2); t = np.arange(n)/SR; pluck = lambda f, at: np.roll(sum(np.sin(2*np.pi*f*k*t)*np.exp(-t*(1.6+k*1.1))/k**1.4 for k in (1, 2, 3, 4))*np.minimum(t/.004, 1), sec(at))*(np.arange(n) >= sec(at)); save("discovery", room(pluck(146.8, 0)+.8*pluck(220, .16)+.75*pluck(293.7, .34)+.5*pluck(329.6, .60), 2.4, .45), .5)
n = sec(2.0); t = np.arange(n)/SR; save("learned", room(.8*pluck(196, 0)+.8*pluck(293.7, .12), 1.8, .4), .42)
# ---- added in version 0.9: the inside of a house
n = sec(14); save("room_loop", band(noise(n), 55, 190)*slow(n, 3.1, .45, 1)+.10*band(noise(n), 250, 700)*slow(n, 1.9, 0, 1)**2, .4)
for i in range(4): n = sec(1.1+.25*i); save(f"creak_{i+1}", creak(n, 58+i*9, 84-i*6)*.8+.35*np.roll(knock(n, 170+i*24)*.4, sec(.3+.1*i)), .4)
# ---- added in version 0.10: claws on a door, the bar behind it, shutters, and a new binding for a tool
n = sec(1.1); save("door_scratch", sum(np.roll(band(noise(n), 700, 4200)*slow(n, .012, .1, 1)**2*env(n, .03, .10), sec(at))*g for at, g in ((.0, 1.), (.24, .8), (.44, 1.1)))+np.roll(thud_like(n, 1)*2.2+knock(n, 130)*.8, sec(.70)), .7)
n = sec(.55); save("door_bar", band(noise(n), 260, 1500)*slow(n, .02, .3, 1)*env(n, .05, .12)*.7+np.roll(knock(n, 165)*1.2+thud_like(n, 0)*.9, sec(.17)), .55)
n = sec(.8); save("shutter", creak(n, 130, 185)*.5+np.roll(knock(n, 270)*.7+.5*knock(n, 330, .07), sec(.42)), .42)
n = sec(1.0); save("mend", sum(np.roll(band(noise(n), 900, 5200)*np.hanning(n)**30, sec(at))*.8 for at in (-.38, -.16))+np.roll(knock(n, 420)*.8, sec(.52))+np.roll(knock(n, 390), sec(.74)), .45)
# On the water: the blade goes in and pulls, logs meet a bank, somebody climbs out dripping.
for i in range(3):
    n = sec(1.1); t = np.arange(n)/SR; dip = band(noise(n), 350, 2600)*env(n, .012, .07); pull = band(noise(n), 160, 900)*np.exp(-((t-.34-.03*i)/.16)**2)*slow(n, .03, .5, 1); save(f"paddle_{i+1}", dip*.9+pull*1.1+np.roll(drops(n, 7, 520, 1700, .3), sec(.62))*.16, .5)
n = sec(.9); save("raft_bump", knock(n, 128)*1.2+tone(61, n, .11)*.8+np.roll(knock(n, 176)*.45, sec(.07))+.25*creak(n, 70, 120)*np.hanning(n)+.2*band(noise(n), 300, 1600)*env(n, .02, .16), .7)
n = sec(1.3); t = np.arange(n)/SR; save("climb_out", band(noise(n), 300, 3200)*np.exp(-((t-.16)/.13)**2)+np.roll(drops(n, 22, 500, 2100, .5), sec(.28))*.30+np.roll(knock(n, 150)*.5, sec(.62)), .55)
# ---- added in version 1.2: a spade goes into the ground, and the soil comes off it
for i in range(3):
    n = sec(1.05); cut = band(noise(n), 260, 2300)*np.exp(-((np.arange(n)/SR-.07-.01*i)/.045)**2)*1.1+grains(n, 26, 900, 4200, .006, .02, .16, 1.)*.7; drop = np.roll(thud_like(n, i)*1.3+.8*grains(n, 60, 500, 3600, .010, .0, .30, 1.6), sec(.44+.03*i))
    save(f"dig_{i+1}", cut+thud_like(n, i)*.6+drop, .55)
# ---- added in version 1.3: fighting. Hooves and a snort, a snarl, blows on wood and hide, and a quick step
n = sec(1.0); t = np.arange(n)/SR; hooves = sum(np.roll(thud_like(n, k % 3)*(.55+.1*k), sec(.16+.115*k)) for k in range(6)); snort = band(noise(n), 260, 1900)*np.exp(-((t-.07)/.05)**2)*1.5+.6*voice([(0, 74), (1, 46)], n/SR, [(240, 140, 1.), (620, 220, .7)], .3, .5)[:n]*np.exp(-t/.16); save("boar_charge", snort+hooves*1.1, .75)
save("wolf_snarl", voice([(0, 92), (.25, 150), (.6, 118), (1, 80)], .62, [(330, 150, 1.), (820, 260, .9), (2100, 600, .45)], .34, .7, [(0, 0), (.08, 1), (.5, .9), (1, 0)]), .72)
for i in range(3): n = sec(.55); save(f"guard_hit_{i+1}", knock(n, 150+i*28)*1.1+thud_like(n, i)*1.0+.35*band(noise(n), 500, 2600)*env(n, .002, .05)+np.roll(.3*creak(n, 90, 140)*np.hanning(n), sec(.08)), .72)
n = sec(.7); save("guard_turn", knock(n, 410)*1.2+.6*knock(n, 655, .05)+thud_like(n, 1)*.5+np.roll(band(noise(n), 900, 5200)*np.hanning(n)**4*.4, -sec(.12)), .66)
n = sec(.45); t = np.arange(n)/SR; save("dodge", band(noise(n), 500, 3800)*np.exp(-((t-.09)/.06)**2)*.8+np.roll(thud_like(n, 2)*.7+.4*grains(n, 24, 500, 3000, .010, .0, .2, 1.4), sec(.24)), .42)
# ---- added in version 1.5: goats, hens, a cock at dawn, horses, and what is done with them
def bleat(f, seconds, i): n = sec(seconds); t = np.arange(n)/SR; x = voice([(0, f*.92), (.18, f*1.06), (.7, f), (1, f*.8)], seconds, [(720, 220, 1.), (1500, 330, .75), (2700, 480, .35)], .05, .22); m = min(n, len(x)); return x[:m]*(1-.62*(.5+.5*np.sin(2*np.pi*(8.6+i*.7)*t[:m]))*np.clip(t[:m]/.12, 0, 1))
for i in range(3): save(f"goat_bleat_{i+1}", room(bleat([330, 292, 372][i], [.85, 1.1, .62][i], i), .7, .14), .6)
save("kid_bleat", room(bleat(610, .48, 1), .6, .12), .45)
def cluck(f, d=.085): return voice([(0, f*.8), (.35, f*1.25), (1, f*.7)], d, [(900, 300, 1.), (1900, 420, .7), (3100, 600, .25)], .04, .3, [(0, 0), (.12, 1), (.5, .5), (1, 0)])
for i in range(3): save(f"hen_cluck_{i+1}", after(*[(rng.uniform(.10, .30)*(k > 0), cluck(330+i*35+rng.uniform(-30, 40))*rng.uniform(.55, 1)) for k in range(4+i)], (.12, voice([(0, 380), (.3, 520+i*30), (1, 430)], .30, [(950, 300, 1.), (2000, 450, .6)], .04, .25)*.8)), .42)
save("hen_alarm", after(*[(.05*(k > 0), voice([(0, 520), (.25, 900+20*k), (1, 610)], .13+.01*k, [(1250, 420, 1.), (2500, 600, .7), (3900, 700, .3)], .06, .3)) for k in range(7)]), .6)
save("chick_peep", after(*[(.09*(k > 0), bird([(4300+90*k, 3500, .075, .0)])[:sec(.08)]) for k in range(5)]), .28)
save("cock_crow", room(after((0, voice([(0, 430), (1, 560)], .17, [(1000, 330, 1.), (2200, 520, .7)], .04, .2)), (.05, voice([(0, 620), (1, 700)], .16, [(1150, 360, 1.), (2400, 560, .7)], .04, .2)), (.05, voice([(0, 640), (.12, 860), (.5, 830), (1, 470)], 1.15, [(1250, 420, 1.), (2550, 620, .7), (3900, 700, .25)], .05, .22, [(0, 0), (.05, 1), (.7, .85), (1, 0)]))), 1.8, .35), .62)
for i in range(2):
    n = sec(1.75+.2*i); t = np.linspace(0, 1, n); f = np.interp(t, [0, .10, .35, .75, 1], [620, 980+i*90, 860, 560, 300])*(1+.10*np.sin(2*np.pi*np.cumsum(np.interp(t, [0, 1], [11.5, 7.]))/SR)); p = np.cumsum(f)/SR; buzz = 2*(p % 1)-1+.30*noise(n)
    save(f"horse_neigh_{i+1}", room(sum(band(buzz, c-w, c+w)*g for c, w, g in [(980, 380, 1.), (1900, 520, .8), (3200, 700, .35)])*np.interp(t, [0, .06, .55, 1], [0, 1, .75, 0])*(1-.35*(.5+.5*np.sin(2*np.pi*19*t))), 1.6, .3), .68)
    n = sec(.85); t = np.arange(n)/SR; save(f"horse_snort_{i+1}", band(noise(n), 180, 2100)*np.exp(-((t-.20)/.13)**2)*(.35+.65*np.clip(np.sin(2*np.pi*(27+4*i)*t), 0, 1))*1.4+.25*band(noise(n), 1800, 5200)*np.exp(-((t-.14)/.08)**2), .5)
for i in range(4): n = sec(.34); save(f"hoof_{i+1}", thud_like(n, i)*1.25+tone(112+i*13, n, .035)*.6+.5*grains(n, 22, 400, 3000, .010, .02, .4, 1.5)+.35*band(noise(n), 300, 1400)*env(n, .002, .03), .6)
for i in range(2):
    n = sec(1.5); t = np.arange(n)/SR; jet = lambda at, f: band(noise(n), f, f*3.4)*np.where((t > at) & (t < at+.30), np.sin(np.pi*np.clip((t-at)/.30, 0, 1))**.6, 0)*slow(n, .01, .5, 1); save(f"milking_{i+1}", jet(.05, 900+i*80)+.9*jet(.72, 760+i*70)+.12*drops(n, 12, 500, 1300, 1.2), .4)
    n = sec(1.2); t = np.arange(n)/SR; save(f"shears_{i+1}", sum(band(noise(n), 1700, 7200)*np.exp(-((t-at)/.055)**2) for at in (.14, .42+.03*i, .72, .98))*slow(n, .012, .4, 1), .34)
    n = sec(.9); save(f"munch_{i+1}", sum(np.roll(grains(n, 26, 600, 4200, .009, .0, .13, 1.2)+.4*band(noise(n), 200, 900)*env(n, .02, .05), sec(at)) for at in (.02, .30, .57+.03*i)), .4)
# ---- added in version 1.6: under water, and ice
def bubbles(n, count, till, lo=260, hi=900):
    x = np.zeros(n)
    for _ in range(count):
        m = sec(rng.uniform(.035, .10)); t = np.arange(m)/SR; f = rng.uniform(lo, hi); at = int(rng.random()*till*SR)
        if at+m < n: x[at:at+m] += np.sin(2*np.pi*(f*t+f*3.2*t*t))*np.hanning(m)*rng.uniform(.2, 1)
    return x
n = sec(13); save("underwater_loop", band(noise(n), 38, 170)*slow(n, 2.7, .45, 1)*1.2+.16*band(noise(n), 240, 620)*slow(n, 1.3, 0, 1)**2+.05*bubbles(n, 26, 12.6, 200, 520), .5)
n = sec(1.3); t = np.arange(n)/SR; save("dive", band(noise(n), 260, 2600)*np.exp(-((t-.10)/.07)**2)+band(noise(n), 60, 420)*np.exp(-((t-.30)/.16)**2)*1.3+np.roll(bubbles(n, 34, .7)*.55, sec(.24)), .62)
n = sec(1.1); t = np.arange(n)/SR; save("surface", band(noise(n), 420, 4200)*np.exp(-((t-.08)/.06)**2)+np.roll(drops(n, 26, 600, 2300, .5), sec(.12))*.3, .5)
n = sec(1.7); t = np.arange(n)/SR; breath = lambda at, w, lo, hi: band(noise(n), lo, hi)*np.exp(-((t-at)/w)**2); save("gasp", breath(.24, .13, 700, 3600)*1.2+.5*breath(.62, .13, 380, 2100)+.75*breath(1.0, .12, 640, 3300)+.35*breath(1.36, .13, 360, 1900)+.35*band(noise(n), 420, 4200)*np.exp(-((t-.05)/.04)**2), .5)
for i in range(3): n = sec(.95); save(f"bubbles_{i+1}", bubbles(n, 11+4*i, .6, 230, 760), .36)
for i in range(3):   # a crack runs away through the sheet: high tones arrive before the low ones
    n = sec(1.25); t = np.arange(n)/SR; f = 210+2500*np.exp(-t/(.035+.012*i)); run = np.sin(2*np.pi*np.cumsum(f)/SR)*np.exp(-t/.17); save(f"ice_crack_{i+1}", room(run*.8+band(noise(n), 900, 6200)*env(n, .001, .03)*.9+.35*grains(n, 20, 1400, 7000, .005, .01, .45, 1.8), .9, .22), .62)
n = sec(1.9); t = np.arange(n)/SR; save("ice_break", band(noise(n), 700, 6500)*env(n, .001, .06)*1.4+grains(n, 110, 900, 6800, .009, .0, .42, 1.7)+np.roll(band(noise(n), 180, 2400)*np.exp(-((t-.12)/.11)**2)*1.5, sec(.16))+.6*thud_like(n, 1)+np.roll(drops(n, 30, 500, 2100, .7), sec(.55))*.25, .8)
for i in range(3): n = sec(.6); save(f"ice_hit_{i+1}", tone(1180+150*i, n, .035)*.8+tone(2870+230*i, n, .018)*.5+band(noise(n), 1500, 7500)*env(n, .001, .022)*1.3+thud_like(n, i)*.55+.6*grains(n, 34, 1800, 8200, .005, .03, .5, 1.5), .62)
n = sec(1.6); t = np.arange(n)/SR; save("net_haul", band(noise(n), 300, 2600)*np.exp(-((t-.34)/.20)**2)*.9+np.roll(drops(n, 46, 480, 2100, .9), sec(.35))*.42+.4*creak(n, 90, 130)*np.hanning(n)+.45*band(noise(n), 120, 700)*np.exp(-((t-.9)/.2)**2), .55)
