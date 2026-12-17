#!/usr/bin/env python3
"""Cut, grade, title and score the Vigil of Ash trailer from the in-engine captures.

    python3 tools/trailer_edit.py [all | scenes=name,name,...]

"all" (default) renders every scene; "scenes=" re-renders only the named scenes (others are reused
when their files exist; "scenes=none" just re-assembles, re-scores and re-masters).
Inputs: Movie Maker captures from tools/trailer_capture.gd in /tmp/trailer/<batch>/ (PNG frames,
f.wav, shots.json); batches are read in name order, so a later batch's take of a shot replaces an
earlier one. Output: /tmp/trailer/edit/vigil_of_ash_trailer.mp4 (1280x720, 30 fps, H.264, AAC,
-14 LUFS integrated). Every scene is its own encoded file with identical settings; transitions live inside scene
files; scenes are joined with the concat demuxer and the mixed score is muxed with -c:v copy.
"""
import glob
import json
import os
import re
import subprocess
import sys

import cv2
import numpy as np
import scipy.io.wavfile as wavfile
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from scipy import signal

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import trailer_score as score  # noqa: E402

ROOT = "/tmp/trailer"
OUT = os.path.join(ROOT, "edit")
PROJECT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
W, H, FPS = 1280, 720, 30
BAR = 88                                     # 2.35:1 letterbox
CINZEL = os.path.join(PROJECT, "assets/fonts/Cinzel.ttf")
GARAMOND = os.path.join(PROJECT, "assets/fonts/EBGaramond.ttf")
ENC = ["-c:v", "libx264", "-crf", "18", "-preset", "veryfast", "-pix_fmt", "yuv420p", "-r", str(FPS),
       "-video_track_timescale", "15360"]
def grade(gamma=1.07, contrast=1.07):
    """Teal shadows, warm highlights, gentle gamma lift (the footage is dark), vignette."""
    return (f"eq=contrast={contrast}:saturation=0.9:gamma={gamma},"
            "colorbalance=rs=-0.03:bs=0.05:rm=0.02:bm=-0.01:rh=0.06:gh=0.02:bh=-0.05,"
            "vignette=angle=0.55")

# ------------------------------------------------------------------ edit decision list
# kind: shot (from a capture), card (text on an ember field), title, black.
# fin/fout: (colour, seconds). text: (words, t0, t1, size, y in 0..1, font). punch: impact times.
EDL = [
    dict(name="card_open", kind="card", dur=3.2, embers=0.35,
         text=[("OREMUND WAS BUILT", 0.5, 2.8, 32, 0.46, "c"), ("AROUND A SINGLE BELL", 0.8, 2.8, 32, 0.54, "c")]),
    dict(name="lantern", kind="shot", shot="lantern", src_in=0.1, dur=4.0, fin=("black", 0.9), fout=("black", 0.35)),
    dict(name="towers", kind="shot", shot="towers", src_in=0.1, dur=4.5, fin=("black", 0.35), fout=("black", 0.35),
         text=[("AT EVERY DUSK IT TOLLED", 0.35, 2.2, 30, 0.72, "c"), ("AND THE DEAD LAY DOWN", 2.35, 4.3, 30, 0.72, "c")]),
    dict(name="nave", kind="shot", shot="nave", src_in=0.1, dur=3.5, fin=("black", 0.35), fout=("black", 0.3), gamma=1.45, contrast=1.12),
    dict(name="bell", kind="shot", shot="bell", src_in=0.05, dur=2.5, fin=("black", 0.3), fout=("black", 0.5),
         text=[("UNTIL ITS LAST WARDEN SILENCED IT", 0.2, 2.3, 30, 0.72, "c")]),
    dict(name="card_dead", kind="card", dur=1.7, embers=0.25,
         text=[("THE DEAD DID NOT STAY DOWN", 0.2, 1.55, 34, 0.5, "c")]),
    dict(name="hound_wake", kind="shot", shot="hound_wake", src_in=0.1, dur=5.0, fin=("white", 0.14), punch=[2.0]),
    dict(name="thrall_reveal", kind="shot", shot="thrall_reveal", src_in=0.1, dur=3.0, fin=("white", 0.1), punch=[2.35]),
    dict(name="keeper", kind="shot", shot="keeper", src_in=0.05, dur=4.4, fin=("black", 0.3), fout=("black", 0.35),
         text=[("ONE KEEPER STILL CARRIES THE FLAME", 0.8, 4.1, 30, 0.72, "c")]),
    dict(name="card_flame", kind="card", dur=1.6, embers=0.9,
         text=[("KEEP THE FLAME", 0.12, 1.45, 46, 0.5, "c")]),
    dict(name="slash", kind="shot", shot="slash", src_in=0.0, dur=2.35, fin=("white", 0.12), punch=[0.62, 1.4], ca=[0.62, 1.4]),
    dict(name="parry", kind="shot", shot="parry", src_in=0.0, dur=2.85, fin=("white", 0.1), punch=[0.45, 1.65], ca=[0.45, 1.65]),
    dict(name="dodge", kind="shot", shot="dodge", src_in=0.0, dur=2.1, fin=("white", 0.1), punch=[0.5]),
    dict(name="storm", kind="shot", shot="storm", src_in=0.0, dur=2.9, fin=("white", 0.1), punch=[1.0], ca=[1.0]),
    dict(name="slowmo", kind="shot", shot="slowmo", src_in=0.0, dur=3.5, fin=("white", 0.1), fout=("black", 0.3),
         punch=[2.25], ca=[2.25], flash=[2.25]),
    dict(name="card_warden", kind="card", dur=1.7, embers=0.3,
         text=[("SHE GUARDS THE SILENCE", 0.2, 1.55, 34, 0.5, "c")]),
    dict(name="veil", kind="shot", shot="veil", src_in=0.05, dur=2.7, fin=("black", 0.4), fout=("black", 0.25)),
    dict(name="calvaine", kind="shot", shot="calvaine", src_in=0.0, dur=4.5, fin=("black", 0.25), punch=[2.2]),
    dict(name="phase2", kind="shot", shot="phase2", src_in=0.0, dur=3.0, fin=("white", 0.12), punch=[0.45], ca=[0.45]),
    dict(name="boss_attack", kind="shot", shot="boss_attack", src_in=0.0, dur=0.7, fin=("white", 0.08), punch=[0.45], ca=[0.45]),
    dict(name="black", kind="black", dur=1.1),
    dict(name="title", kind="title", dur=7.8, embers=1.0),
]


def run(cmd, **kw):
    r = subprocess.run(cmd, **kw)
    if r.returncode != 0:
        raise SystemExit(f"command failed ({r.returncode}): {' '.join(map(str, cmd))[:300]}")
    return r


def load_shots():
    shots = {}
    for path in sorted(glob.glob(os.path.join(ROOT, "*", "shots.json"))):
        batch = os.path.dirname(path)
        if os.path.basename(batch) in ("raw", "edit"):
            continue
        for name, (a, b) in json.load(open(path)).items():
            if name != "sync":
                shots[name] = (batch, int(a), int(b))
    return shots


# ------------------------------------------------------------------ text
def text_layer(lines, scale=1.0):
    """RGBA (H, W, 4) uint8: tracked Cinzel lines with a warm glow. lines: (words, size, y, font)."""
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    for words, size, y, font in lines:
        f = ImageFont.truetype(CINZEL if font == "c" else GARAMOND, int(size * scale))
        track = size * scale * 0.16
        widths = [f.getlength(ch) for ch in words]
        total = sum(widths) + track * (len(words) - 1)
        x = (W - total) / 2
        yy = int(H * y - size * scale * 0.62)
        d, g = ImageDraw.Draw(layer), ImageDraw.Draw(glow)
        for ch, wch in zip(words, widths):
            d.text((x, yy), ch, font=f, fill=(238, 228, 210, 255))
            g.text((x, yy), ch, font=f, fill=(255, 150, 60, 255))
            x += wch + track
    glow = glow.filter(ImageFilter.GaussianBlur(9 * scale))
    out = Image.alpha_composite(Image.new("RGBA", (W, H), (0, 0, 0, 0)), glow)
    a = np.asarray(out).astype(np.float32)
    a[..., 3] *= 0.55
    out = Image.alpha_composite(Image.fromarray(a.astype(np.uint8)), layer)
    return np.asarray(out)


def write_png(arr, path):
    Image.fromarray(arr).save(path)


# ------------------------------------------------------------------ ember field (cards and title)
class Embers:
    def __init__(self, density, seed):
        self.r = np.random.default_rng(seed)
        n = int(220 * density) + 8
        self.x = self.r.uniform(0, W, n)
        self.y = self.r.uniform(0, H, n)
        self.vy = -self.r.uniform(18, 70, n)
        self.sway = self.r.uniform(6, 22, n)
        self.ph = self.r.uniform(0, 6.28, n)
        self.size = self.r.uniform(0.8, 2.6, n)
        self.heat = self.r.uniform(0.45, 1.0, n)

    def draw(self, t):
        """Anti-aliased drawing only works on 8-bit images: draw uint8, combine as float."""
        sharp = np.zeros((H, W, 3), np.uint8)
        small = np.zeros((H // 4, W // 4, 3), np.uint8)
        y = (self.y + self.vy * t) % (H + 40) - 20
        x = self.x + np.sin(self.ph + t * 1.3) * self.sway
        flick = 0.6 + 0.4 * np.sin(self.ph * 3 + t * 9.0)
        for i in range(len(x)):
            b = self.heat[i] * flick[i] * (0.35 + 0.65 * np.clip(y[i] / H, 0, 1)) * 255
            c = (int(0.25 * b), int(0.55 * b), int(b))                # BGR: orange
            cv2.circle(sharp, (int(x[i] * 4), int(y[i] * 4)), int(self.size[i] * 4), c, -1, cv2.LINE_AA, 2)
            cv2.circle(small, (int(x[i] / 4), int(y[i] / 4)), 2, (c[0] // 2, c[1] // 2, c[2] // 2), -1, cv2.LINE_AA)
        small = cv2.GaussianBlur(small, (0, 0), 2.2)
        glow = cv2.resize(small, (W, H), interpolation=cv2.INTER_LINEAR).astype(np.float32) / 255.0
        return sharp.astype(np.float32) / 255.0 + glow * 1.6


def fade_alpha(t, t0, t1, rise=0.45, fall=0.4):
    if t < t0 or t > t1:
        return 0.0
    return min(1.0, (t - t0) / rise, (t1 - t) / fall)


def render_card(scene, path):
    """Ember field + text, generated per frame and piped straight into the encoder."""
    n = int(round(scene["dur"] * FPS))
    em = Embers(scene.get("embers", 0.4), hash(scene["name"]) % 1000)
    layers = []
    for (words, t0, t1, size, y, font) in scene.get("text", []):
        layers.append((text_layer([(words, size, y, font)]).astype(np.float32) / 255.0, t0, t1))
    title = scene["kind"] == "title"
    if title:
        big = text_layer([("VIGIL OF ASH", 92, 0.47, "c")]).astype(np.float32) / 255.0
        tag = text_layer([("SOME SILENCES ARE MERCY", 26, 0.665, "c")]).astype(np.float32) / 255.0
        foot = text_layer([("A VERTICAL SLICE  ·  BUILT IN GODOT 4", 15, 0.9, "c")]).astype(np.float32) / 255.0
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    haze = np.exp(-((yy - H * 1.05) / (H * 0.55)) ** 2) * 0.10
    haze = np.dstack([haze * 0.25, haze * 0.45, haze * 1.0])
    proc = subprocess.Popen(["ffmpeg", "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "bgr24", "-s", f"{W}x{H}",
                             "-r", str(FPS), "-i", "-", "-vf", "noise=alls=5:allf=t", *ENC, path], stdin=subprocess.PIPE)
    for k in range(n):
        t = k / FPS
        img = em.draw(t) * (0.55 if not title else 0.9) + haze * (1.0 if title else 0.5)
        comps = list(layers)
        if title:
            a = fade_alpha(t, 0.3, scene["dur"] - 0.05, rise=1.3, fall=0.9)
            s = 1.0 + 0.05 * (1 - min(1.0, (t - 0.3) / 2.5)) if t > 0.3 else 1.05
            M = cv2.getRotationMatrix2D((W / 2, H * 0.47), 0, s)
            bigw = cv2.warpAffine(big, M, (W, H))
            comps += [(bigw, 0.3, scene["dur"])]
            comps += [(tag, 2.5, scene["dur"]), (foot, 4.0, scene["dur"])]
            # ornamental rule growing out of the centre under the title
            g = min(1.0, max(0.0, (t - 1.1) / 1.2))
            if g > 0:
                half = int(170 * g)
                rule = np.zeros((H, W, 3), np.uint8)
                cv2.line(rule, (W // 2 - half, int(H * 0.59)), (W // 2 + half, int(H * 0.59)), (90, 140, 205), 1, cv2.LINE_AA)
                img = img + rule.astype(np.float32) / 255.0
        for lay, t0, t1 in comps:
            a = fade_alpha(t, t0, t1, rise=1.3 if title else 0.45, fall=0.9 if title else 0.4)
            if a <= 0:
                continue
            rgb = lay[..., [2, 1, 0]]
            al = lay[..., 3:4] * a
            img = img * (1 - al) + rgb * al
        if title:
            img *= min(1.0, (scene["dur"] - t) / 1.0) if t > scene["dur"] - 1.0 else 1.0
        proc.stdin.write((np.clip(img, 0, 1) * 255).astype(np.uint8).tobytes())
    proc.stdin.close()
    if proc.wait() != 0:
        raise SystemExit("card encode failed")


# ------------------------------------------------------------------ gameplay scenes
def scene_frames(scene, shots):
    """Frame count of a scene (shots are clamped to the frames actually captured)."""
    n = int(round(scene["dur"] * FPS))
    if scene["kind"] == "shot":
        batch, a, b = shots[scene["shot"]]
        n = min(n, b - (a + int(round(scene["src_in"] * FPS))))
    return n


def render_shot(scene, shots, path, first_frame):
    batch, a, b = shots[scene["shot"]]
    start = a + int(round(scene["src_in"] * FPS))
    n = scene_frames(scene, shots)
    scene["frames"] = n
    dur = n / FPS
    inputs = ["-framerate", str(FPS), "-start_number", str(start), "-i", os.path.join(batch, "f%08d.png")]
    chain = [f"[0:v]setpts=PTS-STARTPTS,{grade(scene.get('gamma', 1.07), scene.get('contrast', 1.07))}"]
    punch = scene.get("punch", [])
    if punch:
        z = "+".join(f"0.045*exp(-(t-{p:.3f})/0.12)*gte(t,{p:.3f})" for p in punch)
        chain.append(f"scale=w='trunc(1280*(1+{z})/2)*2':h='trunc(720*(1+{z})/2)*2':eval=frame,crop=1280:720")
    for c in scene.get("ca", []):
        chain.append(f"rgbashift=rh=-7:bh=7:rv=2:bv=-2:enable='between(t,{c:.3f},{c + 0.12:.3f})'")
    for f in scene.get("flash", []):
        chain.append(f"eq=brightness=0.32:contrast=0.75:enable='between(t,{f:.3f},{f + 0.07:.3f})'")
    graph = [",".join(chain) + "[g0]"]
    last = "g0"
    for i, (words, t0, t1, size, y, font) in enumerate(scene.get("text", [])):
        png = os.path.join(OUT, f"{scene['name']}_text{i}.png")
        write_png(text_layer([(words, size, y, font)]), png)
        inputs += ["-i", png]
        k = i + 1
        graph.append(f"[{k}:v]format=rgba,loop=-1:1,setpts=N/{FPS}/TB,trim=duration={dur:.3f},"
                     f"fade=t=in:st={t0}:d=0.45:alpha=1,fade=t=out:st={t1 - 0.4:.3f}:d=0.4:alpha=1[t{k}]")
        graph.append(f"[{last}][t{k}]overlay=0:0:format=auto[g{k}]")
        last = f"g{k}"
    post = [f"drawbox=x=0:y=0:w=iw:h={BAR}:color=black:t=fill", f"drawbox=x=0:y=ih-{BAR}:w=iw:h={BAR}:color=black:t=fill",
            "noise=alls=6:allf=t"]
    if "fin" in scene:
        col, d = scene["fin"]
        post.append(f"fade=t=in:st=0:d={d}:color={col}")
    if "fout" in scene:
        col, d = scene["fout"]
        post.append(f"fade=t=out:st={dur - d:.3f}:d={d}:color={col}")
    graph.append(f"[{last}]" + ",".join(post) + ",format=yuv420p[out]")
    run(["ffmpeg", "-y", "-loglevel", "error", *inputs, "-filter_complex", ";".join(graph), "-map", "[out]",
         "-frames:v", str(n), *ENC, path])


def render_black(scene, path):
    run(["ffmpeg", "-y", "-loglevel", "error", "-f", "lavfi", "-i", f"color=c=black:s={W}x{H}:r={FPS}",
         "-frames:v", str(int(round(scene["dur"] * FPS))), *ENC, path])


# ------------------------------------------------------------------ sound
def load_wav(path):
    sr, raw = wavfile.read(path)
    scale = {np.dtype(np.int16): 32768.0, np.dtype(np.int32): 2.0 ** 31, np.dtype(np.uint8): 128.0}.get(raw.dtype, 1.0)
    a = raw.astype(np.float32) / scale
    if raw.dtype == np.uint8:
        a -= 1.0
    if a.ndim == 1:
        a = np.stack([a, a], 1)
    if sr != score.SR:
        a = signal.resample_poly(a, score.SR, sr, axis=0).astype(np.float32)
    return a


def build_audio(edl, shots, cut, total, path):
    bell = load_wav(os.path.join(PROJECT, "assets/audio/sfx/bell_toll.wav"))
    bell = signal.resample_poly(bell, 5, 4, axis=0).astype(np.float32)          # a major third lower, heavier
    music = score.compose(cut, total, bell_sample=bell)
    dieg = np.zeros_like(music)
    wavs = {}
    for sc in edl:
        if sc["kind"] != "shot":
            continue
        batch, a, b = shots[sc["shot"]]
        if batch not in wavs:
            raw = wavfile.read(os.path.join(batch, "f.wav"))[1].astype(np.float32) / 2 ** 31
            wavs[batch] = raw
        raw = wavs[batch]
        s0 = int((a + round(sc["src_in"] * FPS)) / FPS * score.SR)
        n = int(sc["frames"] / FPS * score.SR)
        seg = raw[s0:s0 + n].copy()
        if len(seg) == 0:
            continue
        ramp = min(len(seg), int(0.02 * score.SR))
        seg[:ramp] *= np.linspace(0, 1, ramp)[:, None]
        seg[-ramp:] *= np.linspace(1, 0, ramp)[:, None]
        i = int(cut[sc["name"]] * score.SR)
        m = min(len(seg), len(dieg) - i)
        gain = 1.15 if sc["name"] in ("calvaine", "hound_wake", "storm") else 0.9
        if sc["name"] in ("lantern", "towers", "nave", "bell"):
            gain = 0.5                                       # act 1: quiet city, matches the score
        dieg[i:i + m] += seg[:m] * gain
    mix = music * 0.8 + dieg
    mix = np.tanh(mix * 0.9) / 0.9
    wavfile.write(path, score.SR, mix.astype(np.float32))


# ------------------------------------------------------------------ main
TARGET_LUFS = -14.0


def integrated_lufs(path):
    """EBU R128 integrated loudness of a file, measured by ffmpeg's ebur128 filter."""
    out = subprocess.run(["ffmpeg", "-nostats", "-i", path, "-af", "ebur128", "-f", "null", "-"],
                         capture_output=True, text=True).stderr
    summary = out[out.rindex("Summary:"):]
    return float(re.search(r"I:\s*(-?[\d.]+) LUFS", summary).group(1))


def main():
    """python3 trailer_edit.py [all | scenes=a,b,...] -- renders the named scenes (default all) and,
    when every scene file exists, assembles, scores and muxes the trailer."""
    os.makedirs(OUT, exist_ok=True)
    shots = load_shots()
    arg = sys.argv[1] if len(sys.argv) > 1 else "all"
    want = None if arg == "all" else set(arg.split("=", 1)[1].split(","))
    cut, t, files, ready = {}, 0.0, [], True
    for i, sc in enumerate(EDL):
        path = os.path.join(OUT, f"{i:02d}_{sc['name']}.mp4")
        cut[sc["name"]] = t
        if sc["kind"] == "shot" and sc["shot"] not in shots:
            print("not captured yet:", sc["name"])
            sc["frames"] = int(round(sc["dur"] * FPS))
            t += sc["frames"] / FPS
            ready = False
            continue
        sc["frames"] = scene_frames(sc, shots)
        if want is None or sc["name"] in want or not os.path.exists(path):
            tmp = path[:-4] + ".part.mp4"
            if sc["kind"] == "shot":
                render_shot(sc, shots, tmp, 0)
            elif sc["kind"] in ("card", "title"):
                render_card(sc, tmp)
            else:
                render_black(sc, tmp)
            os.replace(tmp, path)
            print(f"scene {i:02d} {sc['name']:14s} {sc['frames'] / FPS:5.2f}s  at {cut[sc['name']]:6.2f}s")
        files.append(path)
        t += sc["frames"] / FPS
    total = t
    if not ready:
        print("partial render done; capture the missing shots, then run again")
        return
    lst = os.path.join(OUT, "scenes.txt")
    with open(lst, "w") as f:
        for p in files:
            f.write(f"file '{p}'\n")
    video = os.path.join(OUT, "video.mp4")
    run(["ffmpeg", "-y", "-loglevel", "error", "-f", "concat", "-safe", "0", "-i", lst, "-c", "copy", video])
    wav = os.path.join(OUT, "mix.wav")
    build_audio(EDL, shots, cut, total, wav)
    final = os.path.join(OUT, "vigil_of_ash_trailer.mp4")
    # Master: one static gain to -14 LUFS integrated, then a lookahead peak limiter (delay-compensated so
    # sound stays on picture). Single-pass loudnorm rides the gain and flattened the quiet-to-loud arc.
    gain = TARGET_LUFS - integrated_lufs(wav)
    chain = f"volume={gain:.2f}dB,alimiter=limit={10 ** (-2.5 / 20):.4f}:attack=3:release=60:level=false:latency=true"
    print(f"master: {gain:+.2f} dB static gain, limiter ceiling -2.5 dBFS (AAC overshoot lands it near -1.8 dBTP)")
    run(["ffmpeg", "-y", "-loglevel", "error", "-i", video, "-i", wav, "-map", "0:v", "-map", "1:a", "-c:v", "copy",
         "-af", chain, "-ar", "48000", "-c:a", "aac", "-b:a", "192k", "-shortest",
         "-movflags", "+faststart", final + ".part.mp4"])
    os.replace(final + ".part.mp4", final)
    print("TRAILER", final, f"{total:.2f}s")


if __name__ == "__main__":
    main()
