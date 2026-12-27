#!/usr/bin/env python3
"""economy.py <files from t_economy.gd...> [--kill=10 --assist=5 --damage=10 --finished=150 --win=20 --whole=240 --most=200 --weapon=1000 --sight=200]
What matches pay, and how long everything takes with that. MEASURED is what the bots of the game really did, paid by the game's own
rules. PROJECTED uses those matches to say how long a player needs who always plays like the weakest fifth of them, like the middle,
or like the best tenth. With options, the same matches get paid by other rules, or things cost something else: for trying out an
idea before changing catalog.gd."""
import json, sys, random
OPT = {"kill": 10, "assist": 5, "damage": 10, "finished": 150, "win": 20, "whole": 240, "most": 200, "weapon": 1000, "sight": 200}; asked = {a[2:].split("=")[0]: float(a.split("=")[1]) for a in sys.argv[1:] if a.startswith("--")}; OPT.update(asked)
def rules(kills, assists, damage, played, won):
    share = min(played / OPT["whole"], 1); p = {"from_kills": kills * OPT["kill"], "from_assists": assists * OPT["assist"], "from_damage": int(damage // OPT["damage"]), "finished": int(OPT["finished"] * share + .5), "win": int(OPT["win"] * share + .5) if won else 0}
    p["trimmed"] = max(p["from_kills"] + p["from_assists"] + p["from_damage"] - -(-played * OPT["most"] // 60), 0); p["pay"] = int(sum(p.values()) - 2 * p["trimmed"]); return p
R = [json.loads(l) for f in sys.argv[1:] if not f.startswith("--") for l in open(f)]; M = {}
wrong = [r for r in R if rules(r["kills"], r["assists"], r["damage"], r["played"], r["won"])["pay"] != r["pay"]] if not asked else []
if wrong: sys.exit("These rules aren't the game's any more: %s" % wrong[0])
if asked: print("**Not the game's rules, but with %s**\n" % asked); [r.update(rules(r["kills"], r["assists"], r["damage"], r["played"], r["won"])) for r in R]
W, S = OPT["weapon"], OPT["sight"]; SIGHTS = [S, S, S, S, S * 1.5, S * 2]; ALL = W * 9 + sum(SIGHTS)
for r in R: M.setdefault((r["skill"], r["size"], r.get("run", ""), r["match"], round(r["seconds"], 2)), []).append(r)
SK = ["Easy", "Normal", "Hard"]; mean = lambda v: sum(v) / max(len(v), 1); q = lambda v, p: sorted(v)[min(int(len(v) * p), len(v) - 1)]
def table(head, rows): print("| " + " | ".join(head) + " |"); print("|" + "---|" * len(head)); [print("| " + " | ".join(str(c) for c in r) + " |") for r in rows]; print()
def group(rs): t = mean([r["seconds"] for r in rs]); p = [r["pay"] for r in rs]; return t, p
print("## MEASURED: %d matches, %d results\n" % (len(M), len(R))); rows = []
for size in sorted({r["size"] for r in R}):
    for k in range(3):
        rs = [r for r in R if r["size"] == size and r["skill"] == k]; ms = [v for key, v in M.items() if key[0] == k and key[1] == size]
        if not rs: continue
        t = mean([v[0]["seconds"] for v in ms]); p = [r["pay"] for r in rs]; won = [r["pay"] for r in rs if r["won"]]; lost = [r["pay"] for r in rs if not r["won"] and not r["tie"]]
        rows.append(["%d against %d" % (size, size), SK[k], len(ms), "%d:%02d" % (t // 60, t % 60), "%.1f" % mean([r["kills"] for r in rs]), "%.1f" % mean([r["assists"] for r in rs]), "%d" % mean([r["damage"] for r in rs]), round(mean(p)), "%.0f" % (mean(p) / t * 60), round(mean(won)), round(mean(lost)), q(p, .1), q(p, .5), q(p, .9), max(p)])
table(["Match", "Bots", "Matches", "Length", "Kills", "Assists", "Damage", "TZ per match", "TZ per minute", "Won", "Lost", "Lowest tenth", "Middle", "Best tenth", "Most"], rows)
rows = []
for c in ("Jim", "Bob", "Tucker", "James", "Carl"):
    rs = [r for r in R if r["class"] == c and r["skill"] == 1]
    if rs: rows.append([c, len(rs), "%.1f" % mean([r["kills"] for r in rs]), "%.1f" % mean([r["assists"] for r in rs]), "%d" % mean([r["damage"] for r in rs]), round(mean([r["pay"] for r in rs])), "%.0f" % mean([r["pay"] / r["seconds"] * 60 for r in rs]), "%.0f %%" % (100 * mean([r["from_damage"] / max(r["from_damage"] + r["from_kills"] + r["from_assists"], 1) for r in rs]))])
print("By character, normal bots:\n"); table(["Character", "Results", "Kills", "Assists", "Damage", "TZ per match", "TZ per minute", "Of the combat pay, from damage"], rows)
print("Where it comes from, normal bots:\n"); rs = [r for r in R if r["skill"] == 1]; table(["Finished", "Damage", "Kills", "Assists", "Victory", "Taken off by the limit"], [["%.0f" % mean([r[k] for r in rs]) for k in ("finished", "from_damage", "from_kills", "from_assists", "win", "trimmed")]])
top = max(R, key=lambda r: (r["from_damage"] + r["from_kills"] + r["from_assists"]) / r["seconds"]); print("The most combat pay per minute that any of them got: %.0f (%s, %d kills in %d:%02d). Taken off by the limit: %d of %d results.\n" % ((top["from_damage"] + top["from_kills"] + top["from_assists"]) / top["seconds"] * 60, top["class"], top["kills"], top["seconds"] // 60, top["seconds"] % 60, sum(r["trimmed"] > 0 for r in R), len(R)))
print("## PROJECTED from those matches, 6 against 6 with normal bots\n"); base = sorted([r for r in R if r["skill"] == 1 and r["size"] == 6], key=lambda r: r["kills"] * 10 + r["assists"] * 5 + r["damage"] / 10); n = len(base)
WHO = [("Weak (the lowest fifth)", base[:n // 5]), ("Average (the middle fifth)", base[2 * n // 5:3 * n // 5]), ("Very good (the best tenth)", base[-(n // 10):])]
random.seed(1); BREAK = 14 # seconds between two matches
def buy(pool, goals):
    """plays random matches out of the pool until everything on the list is paid; gives matches and hours for each goal"""
    purse = 0; k = 0; t = 0; out = []
    for price in goals:
        while purse < price: r = random.choice(pool); purse += r["pay"]; k += 1; t += r["seconds"] + BREAK
        purse -= price; out.append((k, t / 3600))
    return out
rows = []
for name, pool in WHO:
    runs = [buy(pool, [W, S]) for _ in range(400)]; first = mean([r[0][0] for r in runs]); first_h = mean([r[0][1] for r in runs]); sight = mean([buy(pool, [S])[0][0] for _ in range(400)])
    guns = [buy(pool, [W] * 9)[-1] for _ in range(200)]; sights = [buy(pool, SIGHTS)[-1] for _ in range(200)]; allof = [buy(pool, [W] * 9 + SIGHTS)[-1] for _ in range(200)]
    rows.append([name, "%.1f / %.1f / %d" % (mean([r["kills"] for r in pool]), mean([r["assists"] for r in pool]), mean([r["damage"] for r in pool])), round(mean([r["pay"] for r in pool])), "%.1f" % sight, "%.1f (%d min)" % (first, first_h * 60), "%.1f (%.1f h)" % (mean([g[0] for g in sights]), mean([g[1] for g in sights])), "%.0f (%.1f h)" % (mean([g[0] for g in guns]), mean([g[1] for g in guns])), "%.0f (%.1f h)" % (mean([g[0] for g in allof]), mean([g[1] for g in allof]))])
table(["Plays like", "Kills / assists / damage", "TZ per match", "Matches for a %d TZ sight" % S, "Matches for the first weapon", "All 6 sights", "All 9 weapons", "Everything ({:,} TZ)".format(int(ALL))], rows)
print("## CONTROLLED EXAMPLES: made-up results of people, paid by the same rules\n")
pay = lambda k, a, d, minutes, won: rules(k, a, d, minutes * 60, won)["pay"]
rows = []
for name, k, a, d, m, won in [("First match ever, hardly hits anything", 1, 1, 250, 6, False), ("Beginner", 3, 2, 600, 6, False), ("Ordinary round, lost", 7, 3, 1200, 6, False), ("Ordinary round, won (the example from the plan)", 7, 3, 1200, 6, True), ("Good round, won", 14, 4, 2300, 6, True), ("Outstanding round, won", 25, 5, 4000, 7, True), ("Joined for the last 2 minutes, won", 2, 1, 350, 2, True), ("Standing around the whole match", 0, 0, 0, 0, False)]:
    p = pay(k, a, d, m, won); rows.append([name, k, a, d, m, p, "%.1f" % (W / p) if p else "never", "%.0f" % (ALL / p) if p else "never"])
table(["Match", "Kills", "Assists", "Damage", "Minutes taking part", "TZ", "Such matches for a weapon", "For everything"], rows)
