"""Offline smoke test. Uses synthetic signals only."""
import json
import os
from pathlib import Path
import sys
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
        assert archive.namelist() == sorted(["01.mp3", "01.wav", "01-before.wav", "01-backing.wav",
                                              "01.lrc", "01-lyrics.txt", "index.html", "分享文案.txt"])
        assert b"[00:08.00]" in archive.read("01.lrc")
        assert tmp.encode() not in archive.read("index.html")
    print("PASS: privacy fixtures, mix, LRC and offline ZIP")
