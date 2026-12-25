"""Copies the named pictures, and what a failed test left, out of an export of
a test result: python3 tool/ios/pictures.py <export> <to>"""

import json
import pathlib
import shutil
import sys

source, to = map(pathlib.Path, sys.argv[1:])
to.mkdir(exist_ok=True)
for test in json.loads((source / "manifest.json").read_text()):
    files = [(a["exportedFileName"], a["suggestedHumanReadableName"]) for a in test["attachments"]]
    failed = any(name.startswith("Complete Issue") for _, name in files)
    for file, name in files:
        if name.endswith(".png"):
            shutil.copy(source / file, to / (name.split("_")[0] + ".png"))
        elif failed and name.startswith(("Complete Issue", "Screen Recording")):
            shutil.copy(source / file, to / name)
