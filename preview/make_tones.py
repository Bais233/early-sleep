"""Generate the two original, offline Android alarm resources with Python + ffmpeg."""
import array
import math
from pathlib import Path
import subprocess
import sys

RATE = 32000
OUT = Path(__file__).resolve().parents[1] / "app/src/main/res/raw"
OUT.mkdir(parents=True, exist_ok=True)


def render(name, notes, partials, decay, duration):
    pcm = [0.] * round(RATE * duration)
    for beat, pitch, gain in notes:
        offset = round(beat * RATE)
        frequency = 440 * 2 ** ((pitch - 69) / 12)
        for i in range(min(round(RATE * 3.0), len(pcm) - offset)):
            t = i / RATE
            angle = math.tau * frequency * t
            envelope = min(1, t / .022) * math.exp(-decay * t)
            sample = sum(vol * math.sin(angle*ratio) * math.exp(-index*t)
                         for index, (ratio, vol) in enumerate(partials))
            pcm[offset+i] += gain * envelope * sample
    peak = max(map(abs, pcm))
    raw = array.array("h", (round(26300 * n / peak * min(1, (len(pcm)-i)/4000))
                            for i, n in enumerate(pcm)))
    if sys.byteorder != "little":
        raw.byteswap()
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "s16le", "-ar", str(RATE),
                    "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "5",
                    str(OUT / (name + ".ogg"))], input=raw.tobytes(), check=True)


render("starlight", [(0, 74, .85), (.36, 78, .8), (.72, 81, 1),
                     (1.45, 76, .9), (1.94, 74, .8), (2.1, 69, .38)],
       [(1, 1), (2, .26), (3.01, .1), (4.12, .035)], 1.9, 4.2)
render("woodland", [(0, 72, 1), (.24, 79, .86), (.53, 76, .95),
                     (1.2, 69, 1), (1.52, 76, .8), (1.95, 72, .95)],
       [(1, 1), (2.997, .17), (4.02, .21), (5.6, .05)], 4.2, 3.5)
