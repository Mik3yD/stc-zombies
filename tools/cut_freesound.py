"""Cuts the game's sounds out of the Freesound downloads (all CC0; see CREDITS.md).

Sources:  assets/audio/freesound/  (the files as downloaded, names start with the Freesound id;
          ignored by Godot (.gdignore) and by git: download them again from the links in CREDITS.md)
Output:   assets/audio/*.wav, 16-bit mono, peak-normalised to -1 dBFS. Loudness in the game is set in
          data/audio.json, not here.
Run from the repo root:  python tools/cut_freesound.py      (needs ffmpeg on the PATH)

Each cut: source id, start and end seconds, fade in/out seconds, sample rate, and "loop" (seconds of
crossfade from the end into the start, so the clip repeats without a click or a jump).
"""
import array
import glob
import os
import subprocess
import sys
import wave

SRC = "assets/audio/freesound"
OUT = "assets/audio"

CUTS = {
    # Replacements for the generated placeholders.
    "purchase":        dict(src="209578", start=0.03, end=1.55, fade_out=0.20),
    "powerup_pickup":  dict(src="220173", start=0.0, end=0.75, fade_out=0.15),
    "zombie_death":    dict(src="555412", start=0.0, end=0.66, fade_out=0.06),
    "round_start":     dict(src="73678", start=0.0, end=6.0, fade_out=1.5),
    "game_over":       dict(src="218495", start=1.70, end=9.09, fade_in=0.05, fade_out=0.4),
    # New: a zombie lunging at a player (each zombie uses these in its own voice pitch).
    "zombie_attack_1": dict(src="213509", start=0.55, end=2.05, fade_in=0.03, fade_out=0.15),
    "zombie_attack_2": dict(src="213509", start=2.30, end=2.78, fade_in=0.02, fade_out=0.08),
    "zombie_attack_3": dict(src="213509", start=3.25, end=4.75, fade_in=0.03, fade_out=0.20),
    "zombie_attack_4": dict(src="213509", start=6.85, end=7.72, fade_in=0.03, fade_out=0.12),
    # New: a headshot kill, being hit, a board nailed back over a window.
    "headshot":        dict(src="511194", start=0.03, end=0.75, fade_out=0.10),
    "player_hurt":     dict(src="547209", start=0.0, end=0.32, fade_out=0.05),
    "board_hammer_1":  dict(src="394891", start=0.74, end=0.99, fade_out=0.08),
    "board_hammer_2":  dict(src="394891", start=1.54, end=1.79, fade_out=0.08),
    "board_hammer_3":  dict(src="394891", start=2.64, end=2.89, fade_out=0.08),
    "board_hammer_4":  dict(src="394891", start=3.69, end=3.94, fade_out=0.08),
    # New loops: zombies feeding by a downed player, and the creepy bed under the music.
    "zombies_eating":  dict(src="448089", start=0.0, end=5.79, loop=0.4),
    "ambience_loop":   dict(src="329866", start=1.8, end=70.0, loop=2.0, rate=22050),
}


def decode(path: str, rate: int) -> array.array:
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", "1", "-ar", str(rate),
                          "-f", "f32le", "-"], capture_output=True, check=True).stdout
    x = array.array("f")
    x.frombytes(raw)
    return x


def cut(name: str, c: dict) -> None:
    files = glob.glob(os.path.join(SRC, c["src"] + "__*"))
    if not files:
        sys.exit("missing source %s for %s (download it into %s)" % (c["src"], name, SRC))
    rate = c.get("rate", 44100)
    x = decode(files[0], rate)
    a, b = int(c["start"] * rate), min(int(c["end"] * rate), len(x))
    y = array.array("f", x[a:b])
    n = len(y)
    fi = int(c.get("fade_in", 0.005) * rate)
    for i in range(min(fi, n)):
        y[i] *= i / fi
    fo = int(c.get("fade_out", 0.0) * rate)
    for i in range(min(fo, n)):
        y[n - 1 - i] *= i / fo
    if c.get("loop"):
        # The last `loop` seconds fade out over the first ones fading in; the clip then ends where
        # that crossfade began, so its end runs straight on into its (blended) start.
        f = int(c["loop"] * rate)
        head = array.array("f", y[:f])
        tail = y[n - f:]
        y = y[:n - f]
        for i in range(f):
            t = i / f
            y[i] = head[i] * t + tail[i] * (1.0 - t)
    peak = max(abs(v) for v in y) or 1.0
    g = 0.891 / peak  # -1 dBFS
    pcm = array.array("h", (max(-32767, min(32767, int(v * g * 32767))) for v in y))
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(pcm.tobytes())
    print("%-16s %5.2f s  %d Hz%s" % (name, len(y) / rate, rate, "  loop" if c.get("loop") else ""))


if __name__ == "__main__":
    for k, v in CUTS.items():
        if len(sys.argv) < 2 or k in sys.argv[1:]:
            cut(k, v)
