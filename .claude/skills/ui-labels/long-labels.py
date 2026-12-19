#!/usr/bin/env python3
"""Lists on-screen strings in App/ longer than N words (default 4), for a wording review.

Looks at string literals passed to the SwiftUI calls that put text on screen: Text, Label,
Button, Toggle, Picker, NavigationLink, Section, navigationTitle, Stepper. Lessons
(App/Lessons/) are prose and skipped. Usage: long-labels.py [max_words] [path]
"""
import pathlib
import re
import sys

limit = int(sys.argv[1]) if len(sys.argv) > 1 else 4
root = pathlib.Path(sys.argv[2] if len(sys.argv) > 2 else "App")
call = re.compile(r'\b(Text|Label|Button|Toggle|Picker|NavigationLink|Section|navigationTitle|Stepper)\(\s*"((?:[^"\\]|\\.)*)"')

for path in sorted(root.rglob("*.swift")):
    if "Lessons" in path.parts:
        continue
    for n, line in enumerate(path.read_text().splitlines(), 1):
        if line.lstrip().startswith("//"):
            continue
        for kind, text in call.findall(line):
            words = len(re.sub(r"\\\(.*?\)", "X", text).split())
            if words > limit:
                print(f"{path}:{n}: {words:>2}  {kind}: {text}")
