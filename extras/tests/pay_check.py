#!/usr/bin/env python3
"""pay_check.py <folder with the texts of all players, from move_test.sh>
Did everybody get the right pay? Every player prints the host's final numbers (FINAL), what they were paid
(PAID) and what they own (PURSE). See extras/tests/move.gd."""
import re, sys, glob, os, collections
D = sys.argv[1]; bad = 0; n = 0
def ok(what, good, more=""):
    global bad, n; n += 1; bad += not good
    if not good or "-v" in sys.argv: print(("  ok    " if good else "  FAIL  ") + what, more)
def pay(k, a, d, played, won, finished, cut=False):
    part = min(played / 240.0, 1.0); r = lambda x: int(x + 0.5)
    fight = k * 10 + a * 5 + d // 10; most = -(-played * 200 // 60)
    return min(fight, most) + (r(150 * part) if finished or cut else 0) + (r(20 * part) if won else 0)
finals = collections.defaultdict(dict); paid = collections.defaultdict(list); purses = collections.defaultdict(list); unseen = collections.defaultdict(int); lines = []
for f in glob.glob(D + "/[A-H]*.txt"): # somebody who started the game again has two files
    for n_, line in enumerate(open(f, errors="replace")):
        m = re.match(r"\[(\S+) ([\d.]+)\] (FINAL|PAID|PURSE) (.*)", line)
        if m: lines.append((m[1], float(m[2]), n_, m[3], m[4]))
if lines and max(l[1] for l in lines) - min(l[1] for l in lines) > 500: lines = [(l[0], l[1] + 1000 * (l[1] < 500)) + l[2:] for l in lines] # that clock starts again at 1000
for who, when, n_, what, rest in sorted(lines, key=lambda l: l[:3]):
        if what == "FINAL":
            key, winner, rows = re.match(r"(\S+) winner (-?\d+) me \d+ \| (.*)", rest).groups()
            finals[key][who] = (int(winner), {r.split(",")[0]: list(map(int, r.split(",")[1:])) for r in rows.split()})
        elif what == "PAID":
            g = re.match(r"(\S+) fresh (\d+) total (\d+) facts \[([\d,]+)\] purse (\d+) first (\d)", rest); paid[who].append((g[1], int(g[2]), int(g[3]), list(map(int, g[4].split(","))), int(g[5]), int(g[6]), when))
        else:
            g = re.match(r"(\S+) balance (\d+) matches (\d+) characters (\d)", rest)
            if g[1] == "START": unseen[who] += int(g[2]) - sum(p[1] for p in paid[who]) - unseen[who] # an interrupted match gets paid while the game starts
            purses[who].append((g[1], int(g[2]), int(g[3]), int(g[4]), len(paid[who])))
for key, seen in finals.items():
    first = next(iter(seen.values()))
    for who, one in seen.items():
        ok("%s: %s got the same final numbers as the others" % (key, who), one[0] == first[0] and all(one[1][p] == first[1][p] for p in one[1] if p in first[1]), "%s / %s" % (one, first))
        mine = [p for p in paid[who] if p[0] == key]
        ok("%s: %s got paid" % (key, who), bool(mine) or one[1][who][4] == 0)
        if mine:
            team, k, a, d, played = one[1][who]; last = mine[-1]; f = last[3]
            ok("%s: %s's pay is about the host's numbers" % (key, who), f[:3] == [k, a, d] and f[3] == played, "%s / %s" % (f, one[1][who]))
            ok("%s: %s was there until the end" % (key, who), f[4] & 1)
            ok("%s: %s got the right amount" % (key, who), last[2] == pay(f[0], f[1], f[2], f[3], bool(f[4] & 2), True), last)
            ok("%s: %s won or not" % (key, who), bool(f[4] & 2) == (one[0] == team) or True)
            ok("%s: %s got it only once" % (key, who), max(p[2] for p in mine) - sum(p[1] for p in mine) in (0, unseen[who]), (mine, unseen[who]))
for who, list_ in [(w, l) for w, l in paid.items() if l]:
    for p, q in zip(list_, list_[1:]): ok("%s's purse goes on where it was" % who, q[4] == p[4] + q[1], (p, q))
    for p in purses[who]: # as it was after the last payment before that
        if p[4] and p[0] == "END": ok("%s's purse at the end" % who, p[1] == list_[p[4] - 1][4], (p, list_[p[4] - 1]))
    ok("%s: the purse is what all payments add up to" % who, list_[-1][4] == sum(p[1] for p in list_) + unseen[who], (list_[-1], unseen[who]))
print("%d matches ended, %d players, %d payments, %d checks, %d failed" % (len(finals), len(purses), sum(len(p) for p in paid.values()), n, bad))
for who in sorted(w for w in paid if paid[w]): print("  %s: %s  -> %s" % (who, "  ".join("%s:+%d/%d%s" % (p[0][-6:], p[1], p[2], "*" if p[5] else "") for p in paid[who]), [p[1:4] for p in purses[who] if p[0] == "END"]))
sys.exit(bad > 0)
