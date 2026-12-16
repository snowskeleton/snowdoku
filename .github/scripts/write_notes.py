"""write_notes.py <previous build tag> <new build number>: write the What to Test
notes for a nightly TestFlight build, with Claude, and print them.

Reads what changed since the previous build (`git log <tag>..HEAD`), plus the
last few builds' notes as examples of the style, and asks Claude for the two
lists CLAUDE.md describes (Releasing, step 2): "New:" and "Please test:". The
result becomes the build-<N> tag's message, which compose_notes.py turns into
TestFlight's What to Test.

Exits non-zero, printing nothing, when the notes can't be written (no API key,
an API error, a refusal, or text without both headers): tags can't be moved,
so a night without a build beats a build with bad notes.

Needs ANTHROPIC_API_KEY and the `anthropic` package.
"""
import re
import subprocess
import sys

import anthropic

MODEL = "claude-opus-5-5"

SYSTEM = """You write the "What to Test" notes for a TestFlight build of Snowdoku, a sudoku app for iPhone, iPad and Mac that teaches solving techniques. Testers are players, not developers.

Write exactly two lists, in this format and nothing else (no preamble, no closing line, no Markdown other than the dashes):

New:
- ...

Please test:
- ...

Rules:
- "New:" lists what was added or changed since the previous build, in player terms. One short line per change. Merge commits that are parts of one change.
- "Please test:" lists concrete things to try, each one a short instruction with what should happen.
- Leave out engine, tooling, CI, test, data and documentation work that players can't see. If nothing in the log is visible to players, write a single line under "New:" saying this build has no visible changes (for example "- Behind-the-scenes fixes; nothing new to see.") and one general line under "Please test:" (for example "- Play a few puzzles and report anything odd.").
- Describe only this build's changes.
- Plain, short sentences. Name things the way the app does (Settings, Free Play, Campaign, the hint, the pad).
- Write like a person: no em or en dashes (use a period, comma or colon), no "not X but Y" contrasts, no hype words (seamless, enhanced, robust, powerful, delightful, streamlined), no bold or title case, no triads for rhythm, no exclamation marks.
- Match the style of the example notes from earlier builds."""


def git(*args):
    return subprocess.run(["git", *args], check=True, capture_output=True, text=True).stdout


def build_number(tag):
    return int(tag.removeprefix("build-"))


def main():
    previous, number = sys.argv[1], sys.argv[2]
    log = git("log", f"{previous}..HEAD", "--no-merges", "--format=commit %h%n%B").strip()
    if not log:
        sys.exit("no commits since " + previous)

    tags = [t for t in git("tag", "-l", "build-*").split() if re.fullmatch(r"build-\d+", t)]
    recent = sorted(tags, key=build_number)[-3:]
    examples = "\n\n".join(
        f"Build {build_number(t)}:\n" + git("tag", "-l", "--format=%(contents:body)", t).strip() for t in recent
    )

    prompt = (
        f"Example notes from earlier builds:\n\n<examples>\n{examples}\n</examples>\n\n"
        f"Commits since build {build_number(previous)}, for build {number}:\n\n<log>\n{log}\n</log>\n\n"
        "Write the notes for this build."
    )

    client = anthropic.Anthropic()
    try:
        response = client.beta.messages.create(
            model=MODEL,
            max_tokens=16000,
            output_config={"effort": "medium"},
            betas=["server-side-fallback-2026-07-01"],
            fallbacks="default",
            system=SYSTEM,
            messages=[{"role": "user", "content": prompt}],
        )
    except anthropic.APIConnectionError as e:
        sys.exit(f"couldn't reach the Claude API: {e}")
    except anthropic.APIStatusError as e:
        sys.exit(f"Claude API error {e.status_code}: {e.message}")

    if response.stop_reason != "end_turn":
        sys.exit(f"Claude stopped with {response.stop_reason}")
    text = "".join(b.text for b in response.content if b.type == "text").strip()
    text = text.replace("—", ",").replace("–", "-")
    if not text.startswith("New:") or "\nPlease test:" not in text:
        sys.exit("notes are missing the New: or Please test: header:\n" + text)
    print(text)


if __name__ == "__main__":
    main()
