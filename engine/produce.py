import base64
import html
import json
import os
import subprocess
import tempfile
import wave
import zipfile
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(os.environ["VERSEDECK_RUNTIME"])
SR = 44100



def ff(*args, data=None):
    return subprocess.run(
        ["ffmpeg", "-v", "error", "-y", *args], input=data, stdout=subprocess.PIPE, check=True
    ).stdout


def read(path):
    return np.frombuffer(ff("-i", path, "-ar", str(SR), "-ac", "1", "-f", "f32le", "-"), "<f4")


def save(path, x):
    with wave.open(str(path), "wb") as w:
        w.setparams((1, 2, SR, 0, "NONE", "NONE"))
        w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())


def label(draw, x, y, text, sz, color, width=640):
    path = "/System/Library/Fonts/STHeiti Medium.ttc"
    font = ImageFont.truetype(path, sz)
    while sz > 10 and draw.textlength(text, font=font) > width:
        sz -= 1
        font = ImageFont.truetype(path, sz)
    draw.text((x, y), text, font=font, fill=color, anchor="lm", stroke_width=int(sz >= 50))


def artwork(plan):
    color = {"lime": "#bafa33", "blue": "#72c6fc"}.get(plan.get("palette"), "#f35732")
    art = Image.new("RGB", (720, 720), color)
    d = ImageDraw.Draw(art)
    black = "#15151c"
    cream = "#fff0c7"
    brand = "VERSEDECK" if "palette" in plan else "OPENRAP"
    label(d, 36, 48, brand + "     /     " + plan["artist"], 23, black, 440)
    label(d, 554, 48, "SIDE   A", 23, black, 130)
    d.line((36, 80, 684, 80), black, 3)
    label(d, 32, 151, plan["album"], 100, black, 650)
    d.ellipse((70, 239, 800, 969), black)
    for radius in range(155, 355, 7):
        d.ellipse((435 - radius, 604 - radius, 435 + radius, 604 + radius), "#212129", outline="#3c3838")
    d.ellipse((300, 469, 570, 739), cream)
    d.ellipse((414, 583, 456, 625), black)
    d.rounded_rectangle((34, 307, 318, 385), 12, cream)
    d.polygon([(65, 380), (66, 409), (99, 380)], cream)
    label(d, 52, 347, plan["tracks"][0]["style"] if "palette" in plan else plan["tracks"][0]["title"], 32, black, 250)
    d.rounded_rectangle((394, 398, 683, 470), 12, "#c8f177")
    d.polygon([(643, 458), (643, 492), (606, 458)], "#c8f177")
    label(d, 412, 434, str(plan["tracks"][0]["bpm"]) + " BPM" if "palette" in plan else plan["tracks"][-1]["title"], 32, black, 250)
    label(d, 38, 675, "ALBUM" if "palette" in plan else "%02d   TRACKS" % len(plan["tracks"]), 22, cream, 208)
    return art


def export(plan, out, ref):
    esc = html.escape

    def uri(f):
        return base64.b64encode((out / f).read_bytes()).decode()

    css = """body{max-width:680px;margin:6vh auto;padding:20px;background:#101113;color:#eee;font:16px system-ui}
    article{background:#1c1d21;border-radius:18px;margin:20px 0;padding:22px}b,summary{color:#c3ff39}
    pre{white-space:pre-wrap;line-height:1.8}audio{width:100%;margin:12px 0}summary{cursor:pointer}"""
    title = esc(plan["album"])
    note = "AI 辅助创作 · " + ("原唱混音" if plan.get("original") else "转换人声" if ref else "合成声节奏样带")
    if len(plan["tracks"]) > 1 and "palette" in plan:
        note = "AI 辅助创作 · 专辑"
    cover = f'<img style="width:100%;max-width:420px;border-radius:15px" src="data:image/png;base64,{uri("cover.png")}">' if (out / "cover.png").is_file() else ""
    page = f'<!doctype html><html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>{title}</title><style>{css}</style>{cover}<h1>{title}</h1><p>{esc(plan["artist"])} · {note}</p>'
    for i, t in enumerate(plan["tracks"], 1):
        key = f"{i:02}"
        words = esc("\n".join(t["lyrics"]))
        artist = esc(t.get("artist", plan["artist"]))
        page += f'<article><b>{key}　{artist}　{esc(t["style"])} / {t["bpm"]} BPM</b><h3>{esc(t["title"])}</h3><audio controls preload="none" src="data:audio/mpeg;base64,{uri(key + ".mp3")}"></audio><details><summary>歌词</summary><pre>{words}</pre></details></article>'
    page += '<script>const list=[...document.querySelectorAll("audio")];list.forEach((a,i)=>{a.onplay=()=>list.forEach(b=>{if(a!==b)b.pause()});a.onended=()=>{if(list[i+1]?.closest("article")?.querySelector("details"))list[i+1].play()}})</script></html>'
    (out / "index.html").write_text(page)
    (out / "分享文案.txt").write_text(
        f"《{plan['album']}》 / {plan['artist']}\n"
        + note
        + "\n"
        + "\n".join(
            f"{i:02} 《{t['title']}》 · {t['style']} · {t['lyrics'][0]}"
            for i, t in enumerate(plan["tracks"], 1)
        )
    )
    with zipfile.ZipFile(out.parent / "VerseDeck.zip", "w", zipfile.ZIP_DEFLATED, compresslevel=1) as zipout:
        for f in sorted(out.iterdir()):
            if f.suffix in (".lrc", ".mp3", ".png", ".wav", ".html", ".txt"):
                zipout.write(f, f.name)


def convert(folder, key, ref, n, detailed=False):
    engine = ROOT / ".seed-vc"
    with tempfile.TemporaryDirectory() as temp:
        output = Path(temp)
        subprocess.run(
            [
                ROOT / ".voice/bin/python",
                "openrap_metal.py",
                "--diffusion-steps",
                "24" if detailed else "12",
                "--source",
                folder / (key + "-guide.wav"),
                "--target",
                ref,
                "--output",
                output,
                "--f0-condition",
                "True",
                "--fp16",
                "False",
            ],
            cwd=engine,
            env={**os.environ, "PYTORCH_ENABLE_MPS_FALLBACK": "1"},
            check=True,
        )
        x = read(next(output.glob("vc_*.wav")))
        if abs(len(x) - n) > SR // 2 or np.max(abs(x)) < 0.002:
            raise ValueError("换声时长或音量异常")
        return np.pad(x[:n], (0, max(n - len(x), 0))) * (0.48 / np.max(abs(x)))


def local_writer():
    from huggingface_hub import hf_hub_download
    from mlx_lm import load

    path = Path(
        hf_hub_download("mlx-community/Qwen3-1.7B-4bit", "model.safetensors", local_files_only=True)
    ).parent
    if not (Path(path) / "model.safetensors").exists():
        raise ValueError("本地写词模型尚未下载完成，可编辑示例歌词进行制作。")
    return load(path)
