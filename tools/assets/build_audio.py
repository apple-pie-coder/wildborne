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
print(len(os.listdir(OUT)), "sounds,", sum(os.path.getsize(f"{OUT}/{f}") for f in os.listdir(OUT))//1024, "KB")
