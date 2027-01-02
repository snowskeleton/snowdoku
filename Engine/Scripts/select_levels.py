"""Pick new bank lines to bring every level up to a target count.

usage: select_levels.py BANK.tsv TARGET rated1.tsv [rated2.tsv ...]  > new-lines.tsv
Candidates are rated bank lines (`sudokugen bank` output). A line's level is its playing level
(`Rating.level`): its technique level (last field), or the next tier's first level when its total
score (third field) is over the tier's `Difficulty.maxScore`.
For each level below TARGET in BANK, takes candidates of that level in file order until the level
reaches TARGET, skipping exact duplicates and GridTransforms of any bank puzzle or earlier pick.
Impossible is left alone (see select_impossible.py).
"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from select_impossible import fingerprint, is_transform

TIERS = ["beginner", "easy", "medium", "hard", "expert", "master", "impossible"]
MAX_SCORE = {"beginner": 500, "easy": 650, "medium": 1100, "hard": 1625, "expert": 3225}  # Difficulty.maxScore
# The raw value of a tier's first level, where it isn't "<tier>1" (`Level`).
FIRST = {"easy": "easy2", "medium": "medium2", "hard": "hard2", "impossible": "impossible"}

def level_of(parts):
    level, total = parts[-1], int(parts[2])
    tier = level.rstrip("0123456789")
    if tier in MAX_SCORE and total > MAX_SCORE[tier]:
        up = TIERS[TIERS.index(tier) + 1]
        return FIRST.get(up, up + "1")
    return level

def main():
    bank_path, target, files = sys.argv[1], int(sys.argv[2]), sys.argv[3:]
    bank = [l.split('\t') for l in open(bank_path).read().split('\n') if l]
    have = {}
    for l in bank: have[level_of(l)] = have.get(level_of(l), 0) + 1
    seen, exact = {}, set()
    for l in bank:
        exact.add(l[0]); seen.setdefault(fingerprint(l[0]), []).append(l[0])
    picked, skipped = {}, 0
    for f in files:
        for line in open(f).read().split('\n'):
            if not line: continue
            parts = line.split('\t'); p, level = parts[0], level_of(parts)
            if level == 'impossible' or have.get(level, 0) + picked.get(level, 0) >= target: continue
            fp = fingerprint(p)
            if p in exact or any(is_transform(q, p) for q in seen.get(fp, [])):
                skipped += 1; continue
            exact.add(p); seen.setdefault(fp, []).append(p)
            picked[level] = picked.get(level, 0) + 1
            print(line)
    print(f"picked {sum(picked.values())}, skipped {skipped} duplicates or transforms", file=sys.stderr)
    for level in sorted(set(have) | set(picked)):
        if level == 'impossible': continue
        n = have.get(level, 0) + picked.get(level, 0)
        print(f"  {level}: {have.get(level, 0)} + {picked.get(level, 0)} = {n}{'  SHORT' if n < target else ''}", file=sys.stderr)

main()
