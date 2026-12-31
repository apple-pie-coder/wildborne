#!/usr/bin/env python3
"""Cuts the voices of the survivors out of the recordings that fetch_voice.py brought and
decode_voice.py made readable: assets/audio/voice/<body>_<what>_<n>.wav.

Every cut is trimmed, freed of rumble and hiss, and brought to one loudness, so that nobody
suddenly shouts. How loud something is in the game is decided there.
"""
import glob, os, wave
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); IN = HERE+"/../../.cache/voices/wav/"; OUT = HERE+"/../../assets/audio/voice/"; RATE = 44100
S = "slightscream-%02d"
# name of the recording, from and to in seconds (None: all of it), pitch
CUTS = {
 "man": {
  "effort": [(S % 1, None), (S % 3, None), (S % 8, None), (S % 11, None), (S % 14, None)],
  "jump": [(S % 2, None), (S % 12, None), (S % 6, None)],
  "hurt": [(S % 4, None), (S % 7, None), (S % 9, None), (S % 10, None), (S % 13, None)],
  "die": [("345450", None), (S % 5, None, .84)],
  "gasp": [("401333", None), ("401333", None, .93)],
  "pant": [("317477", (.70, 2.24)), ("317478", (.94, 3.22)), ("317477", (2.34, 3.50))],
  "cough": [("399624", (1.0, 2.22)), ("399627", (.92, 2.06)), ("401334", (.28, 1.22)), ("169726", None)],
  "sneeze": [("369297", (.47, .95)), ("369297", (5.66, 6.30))],
  "yawn": [("399634", (.30, 2.80)), ("369298", (14.28, 16.10))],
  "sigh": [("399621", (.94, 2.14)), ("399642", (1.38, 2.22)), ("399622", (1.32, 2.05))]},
 "woman": {
  "effort": [("Type3_attack1", None), ("Type3_attack2", None), ("Type3_attack3", None), ("Type3_jump3", None), ("252231", None)],
  "jump": [("Type3_jump1", None), ("Type3_jump2", None), ("Type3_jump3", None, 1.04)],
  "hurt": [("Type3_damaged1", None), ("Type3_damaged2", None), ("Type3_damaged3", None), ("242623", None)],
  "die": [("242690", None, .90), ("Type2_healed3", None, .86)],
  "gasp": [("343878", None), ("252236", None), ("252225", (0., .92))],
  "pant": [("343920", None), ("252221", None), ("343920", None, .95)],
  "cough": [("343986", None), ("343880", None), ("252240", None)],
  "sneeze": [("220026", None), ("220027", None)],
  "yawn": [("252226", None), ("252239", None)],
  "sigh": [("242907", (.05, 1.30)), ("242909", None), ("252222", None)],
  "enjoy": [("242697", None), ("Type3_healed3", None)]}}
LOUD = {"effort": -17, "jump": -18, "hurt": -13, "die": -13, "gasp": -16, "pant": -21, "cough": -14, "sneeze": -14, "yawn": -18, "sigh": -21, "enjoy": -17}

def read(name):
    w = wave.open(IN+name+".wav"); return np.frombuffer(w.readframes(w.getnframes()), "<i2")/32768.
def level(x, step=441): n = len(x)//step; return np.sqrt((x[:n*step].reshape(n, step)**2).mean(1))+1e-7

def clean(x):
    """Without what lies below any voice, and without the hiss between its parts."""
    f = np.fft.rfft(x); hz = np.fft.rfftfreq(len(x), 1/RATE); f *= 1/(1+(75/np.maximum(hz, 1))**6); x = np.fft.irfft(f, len(x)); size, hop = 1024, 256
    window = np.hanning(size); pad = np.pad(x, size); starts = range(0, len(pad)-size, hop); spec = np.array([np.fft.rfft(pad[i:i+size]*window) for i in starts]); power = np.abs(spec)
    quiet = np.argsort(power.sum(1)+(power.sum(1) < 1e-4)*1e9)[:max(4, len(power)//10)]; floor = power[quiet].mean(0)*1.6; gain = np.clip((power-floor)/(power+1e-9), .06, 1); gain = (gain+np.roll(gain, 1, 0)+np.roll(gain, -1, 0))/3
    out = np.zeros(len(pad)); weight = np.zeros(len(pad))
    for k, i in enumerate(starts): out[i:i+size] += np.fft.irfft(spec[k]*gain[k], size)*window; weight[i:i+size] += window**2
    return (out/np.maximum(weight, 1e-3))[size:size+len(x)]

def cut(name, span, pitch=1.):
    x = read(name); x = x if span is None else x[int(span[0]*RATE):int(span[1]*RATE)]; x = clean(x); e = 20*np.log10(level(x)); on = np.flatnonzero(e > e.max()-34); x = x[max(on[0]-2, 0)*441:(on[-1]+5)*441]
    if pitch != 1.: x = np.interp(np.arange(0, len(x)-1, pitch), np.arange(len(x)), x)
    fade = int(.012*RATE); x[:fade//3] *= np.linspace(0, 1, fade//3); tail = min(int(.06*RATE), len(x)//4); x[-tail:] *= np.linspace(1, 0, tail)**1.5; return x

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True); [os.remove(p) for p in glob.glob(OUT+"*.wav")]
    for body, table in CUTS.items():
        for what, cuts in table.items():
            for i, (name, span, *pitch) in enumerate(cuts):
                x = cut(name, span, *pitch); loud = np.sort(level(x, 2205))[-3:].mean() if len(x) > 8820 else level(x, 2205).max(); x = x*10**(LOUD[what]/20)/loud; peak = np.abs(x).max(); x = np.tanh(x*1.0)*1. if peak > .9 else x; x = x*min(1, .92/np.abs(x).max())
                w = wave.open(f"{OUT}{body}_{what}_{i+1}.wav", "wb"); w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE); w.writeframes((x*32767).astype("<i2").tobytes()); w.close()
        print(body, {k: len(v) for k, v in table.items()})
