"""The delivered presentation is a frozen release artifact."""
from pathlib import Path
import hashlib
import re
import subprocess
import zipfile

root=Path(__file__).resolve().parents[2]
path="slides/STAT6106_Presentation.pptx"
original=subprocess.check_output(["git","-C",str(root),"rev-parse","9a182fe:"+path],text=True).strip()
current=subprocess.check_output(["git","-C",str(root),"hash-object",path],text=True).strip()
assert current==original
with zipfile.ZipFile(root/path) as deck:
    assert len([n for n in deck.namelist() if re.fullmatch(r"ppt/slides/slide[0-9]+[.]xml",n)])==21
print("PASS: the 21-slide pre-correction presentation matches the release blob")
