"""Build notes from the note files in Notes/, written with each change.

    build_notes.py <previous build tag>   print the notes of a new build: every
                                          note file added since that tag, merged
    build_notes.py --check <file>...      check note files; exit 1 on a bad one

A note file (Notes/<date>-<slug>.md) holds one change's notes, written in the
same branch or PR as the change. Each section is optional, but a file needs at
least one line:

    New:
    - What changed, in player terms. Goes to testers (What to Test).

    Please test:
    - What to try. Goes to testers.

    Internal:
    - Engine, tooling or data work players can't see. Kept in the build tag
      and in the repo only; testers never see it.

A build's notes are the files added since the previous build, oldest first,
merged section by section. compose_notes.py drops "Internal:" before the notes
go to TestFlight.
"""
import re
import subprocess
import sys

NOTES_DIR = "Notes"
SECTIONS = ["New", "Please test", "Internal"]
NOTHING_NEW = "- Behind-the-scenes work only; nothing new to see."


def git(*args):
    return subprocess.run(["git", *args], check=True, capture_output=True, text=True).stdout


def parse(text, name):
    """A note file's sections as {header: [lines]}, or raise ValueError."""
    sections, current = {s: [] for s in SECTIONS}, None
    for n, line in enumerate(text.splitlines(), 1):
        if not line.strip():
            continue
        header = re.fullmatch(r"\s*([A-Za-z ]+):\s*", line)
        if header and header.group(1).strip().lower() in (s.lower() for s in SECTIONS):
            current = next(s for s in SECTIONS if s.lower() == header.group(1).strip().lower())
        elif current is None:
            raise ValueError(f"{name}:{n}: text before a section header ({', '.join(s + ':' for s in SECTIONS)})")
        elif line.startswith("- "):
            sections[current].append(line.rstrip())
        elif line.startswith("  ") and sections[current]:
            sections[current][-1] += " " + line.strip()  # a wrapped line
        else:
            raise ValueError(f"{name}:{n}: lines start with \"- \" (or two spaces, to continue one)")
    if not any(sections.values()):
        raise ValueError(f"{name}: no notes")
    for lines in sections.values():
        for line in lines:
            if re.search("[–—]", line):
                raise ValueError(f"{name}: no en or em dashes: {line}")
    return sections


def check(paths):
    ok = True
    for path in paths:
        try:
            parse(open(path, encoding="utf-8").read(), path)
        except (ValueError, OSError) as e:
            print(f"::error file={path}::{e}")
            ok = False
    return ok


def added_since(tag):
    """Note files added between the tag and HEAD, oldest first."""
    log = git("log", "--reverse", "--diff-filter=A", "--name-only", "--format=", f"{tag}..HEAD", "--", f"{NOTES_DIR}/*.md")
    seen, files = set(), []
    for path in log.split():
        if path not in seen and not path.endswith("/README.md"):
            seen.add(path)
            files.append(path)
    return files


def merged(files):
    out = {s: [] for s in SECTIONS}
    for path in files:
        try:
            text = git("show", f"HEAD:{path}")
        except subprocess.CalledProcessError:
            continue  # added, then deleted again
        for s, lines in parse(text, path).items():
            out[s] += lines
    if not out["New"]:
        out["New"] = [NOTHING_NEW]
    return "\n\n".join(f"{s}:\n" + "\n".join(lines) for s, lines in out.items() if lines)


def main():
    if len(sys.argv) > 1 and sys.argv[1] == "--check":
        sys.exit(0 if check(sys.argv[2:]) else 1)
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    print(merged(added_since(sys.argv[1])))


main()
