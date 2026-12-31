"""Turns every raw voice recording into one kind of file, for build_voice.py. Runs inside
Blender, whose audio library reads FLAC and WAVs with any number format:
    blender -b --disable-autoexec --python tools/assets/decode_voice.py
"""
import glob, os, wave
import aud
import numpy as np
RAW = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".cache", "voices")
RATE = 44100
os.makedirs(RAW+"/wav", exist_ok=True)
for path in sorted(glob.glob(RAW+"/raw/**/*.*", recursive=True)):
    if not path.endswith((".wav", ".flac")): continue
    if path.endswith(".wav") and os.path.exists(path[:-4]+".flac"): continue
    sound = aud.Sound(path).rechannel(1).resample(RATE, aud.RESAMPLE_QUALITY_HIGH if hasattr(aud, "RESAMPLE_QUALITY_HIGH") else False); data = np.clip(sound.data().reshape(-1), -1, 1)
    target = RAW+"/wav/"+os.path.splitext(os.path.basename(path))[0]+".wav"; out = wave.open(target, "wb"); out.setnchannels(1); out.setsampwidth(2); out.setframerate(RATE); out.writeframes((data*32767).astype("<i2").tobytes()); out.close()
    print("decoded", os.path.basename(target), round(len(data)/RATE, 2))
