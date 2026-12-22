"""Offline smoke test. Uses synthetic signals only."""
import json
import os
from pathlib import Path
import sys
import subprocess
from tempfile import TemporaryDirectory
import zipfile

root = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(root / "engine"), str(root / "scripts")]
from privacy import check

for bad in [b"sk-" + b"x"*30, b"/Users" + b"/sample/recording", b"test" + b"@example.org"]:
    try:
        check("fixture", bad)
    except ValueError:
        continue
    raise AssertionError("Privacy gate accepted a negative fixture")

with TemporaryDirectory() as tmp:
    work = Path(tmp)
    os.environ["VERSEDECK_RUNTIME"] = tmp
    from deck import render
    from produce import SR, save, read
    import numpy as np
    q = dict(title="Sunflowers", artist="Demo", style="Trap", bpm=94, gain=0, original=True,
             seconds=15, takes=[""]*8, lyrics="[Verse]\n花儿向阳\n鼓声响", polish=True)
    stems = work / "3"
    stems.mkdir()
    q["takes"][3] = str(stems)
    t = np.arange(15*SR) / SR
    for tag, freq in [("guide", 320), ("backing", 120), ("before", 450)]:
        save(stems / f"01-{tag}.wav", 0.14 * np.sin(2*np.pi*freq*t))
    (stems / "01-guide.match.json").write_text(json.dumps(dict(times=[1, 8])))
    for stage in (4, 5, 6):
        dest = work / str(stage)
        dest.mkdir()
        q["stage"] = stage
        render(q, dest)
        q["takes"][stage] = str(dest)
    assert len(read(dest / "专辑/01.mp3")) == SR*15
    with zipfile.ZipFile(dest / "VerseDeck.zip") as archive:
        assert archive.testzip() is None
        stem = "01 Demo - Sunflowers"
        assert set(archive.namelist()) == {stem + ext for ext in [".mp3", ".wav", ".flac", ".lrc"]} | {
            "01-before.wav", "01-backing.wav", "01-lyrics.txt", "index.html", "分享文案.txt"}
        assert b"[00:08.00]" in archive.read(stem + ".lrc")
        assert tmp.encode() not in archive.read("index.html")
    def check_tags(folder, key, title, artist, album, cover):
        for ext in ["wav", "flac", "mp3"]:
            path = folder / "专辑" / f"{key}.{ext}"
            meta = json.loads(subprocess.check_output([
                "ffprobe", "-v", "error", "-show_format", "-show_streams", "-of", "json", path]))
            tags = meta["format"]["tags"]
            assert (tags["title"], tags["artist"], tags["album"], int(tags["track"])) == (
                title, artist, album, int(key)), tags
            lyrics = {k.lower(): v for k, v in tags.items() if "lyric" in k.lower()}
            if ext == "flac":
                assert lyrics["lyrics"] == (folder / "专辑" / f"{key}.lrc").read_text().strip()
                assert lyrics["unsyncedlyrics"].splitlines() == ["花儿向阳", "鼓声响"]
            else:
                assert any(value.splitlines() == ["花儿向阳", "鼓声响"] for value in lyrics.values())
                assert b"SYLT" in path.read_bytes()
            assert any(st["disposition"]["attached_pic"] for st in meta["streams"]) == cover
    check_tags(dest, "01", "Sunflowers", "Demo", "Sunflowers", False)
    assert np.array_equal(read(work / "5/专辑/01.wav"), read(dest / "专辑/01.flac"))
    for enabled in [True, False]:
        other = work / str(enabled)
        other.mkdir()
        render(dict(q, takes=q["takes"][:6] + ["", ""], title="歌名", artist="艺人", albumTitle="专辑名", coverPath=str(root / "docs/studio.png") if enabled else None,
                    albumTracks=[dict(title="Sunflowers", folder=str(dest))]), other)
        check_tags(other, "01", "歌名", "艺人", "专辑名", enabled)
        check_tags(other, "02", "Sunflowers", "Demo", "专辑名", enabled)
    previous = work / "True"
    for label, image in [("replace", root / "docs/studio.zh-CN.png"), ("remove", None)]:
        updated = work / label
        updated.mkdir()
        render(dict(q, title="歌名", artist="艺人", albumTitle="专辑名", replaceCover=True,
                    takes=[""]*6 + [str(previous), ""], coverPath=str(image) if image else None), updated)
        for key, title, artist in [("01", "歌名", "艺人"), ("02", "Sunflowers", "Demo")]:
            check_tags(updated, key, title, artist, "专辑名", image is not None)
            for ext in ["wav", "flac", "mp3"]:
                name = f"{key}.{ext}"
                assert np.array_equal(read(previous / "专辑" / name), read(updated / "专辑" / name))
        with zipfile.ZipFile(updated / "VerseDeck.zip") as archive:
            assert ("cover.png" in archive.namelist()) == bool(image)
            assert (b"data:image/png" in archive.read("index.html")) == bool(image)
            if image:
                assert archive.read("cover.png") == image.read_bytes()
        assert (previous / "专辑/cover.png").is_file()
        previous = updated
    print("PASS: replace/remove artwork on existing album with original audio preserved")
    print("PASS: single, album, artwork on/off, lossless FLAC, WAV and MP3 tags")
    print("PASS: privacy fixtures, mix, LRC and offline ZIP")

from align import pitch_review
from unittest.mock import patch

original = np.full(400, 220.)
shifted = original.copy()
shifted[120:160] = 261.6
assert pitch_review(original, original) == []
assert len(pitch_review(original, shifted)) == 1
assert pitch_review(original, original * 0) is None
with TemporaryDirectory() as tmp:
    q.update(stage=2, caption="", language="Mandarin Chinese", style="pop ballad")
    with patch("deck.synth") as synth:
        render(dict(q, isPop=True), Path(tmp))
        caption = synth.call_args.args[1]
        assert "sung pop melody" in caption and "rap" not in caption and "emcee" not in caption
        render(dict(q, style="Trap"), Path(tmp))
        assert "rap, solo emcee" in synth.call_args.args[1]
        render(dict(q, style="Trap 75% + Drill 25%", vocalPrompt="female lead vocal; chorus first"), Path(tmp))
        caption = synth.call_args.args[1]
        assert "Trap 75% + Drill 25%" in caption and "female lead vocal; chorus first" in caption
        assert "solo male" not in caption
    print("PASS: pop and legacy rap prompts, pitch comparison")

from ace import align_dynamics
# A 60 ms delayed take should recover the original attack without wrapping tails.
pulse = np.zeros(SR * 3)
pulse[SR:SR + 4410] = .4
for offset in (-2646, 0, 2646):
    assert np.allclose(align_dynamics(pulse, np.roll(pulse, offset)), pulse)
assert np.array_equal(align_dynamics(pulse * 0, pulse), pulse)
print("PASS: vocal onset correction and silent reference")
