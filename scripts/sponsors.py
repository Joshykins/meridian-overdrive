#!/usr/bin/env python3
"""Check displayed unlock paths against the simulation and render a reference."""
from itertools import combinations, product
import json
from pathlib import Path
import re
import sys

root = Path(__file__).resolve().parents[1]
source = (root / "bundles/overdrive/scripts/catalog.mc").read_text()
sponsors = json.loads(re.search(r"const SPONSORS: .*? = (.*);", source)[1])
cards = [
    tuple(map(json.loads, values))
    for values in re.findall(
        r"Card \{ name: (.*?), text: (.*?), gate: (.*?), owners: (.*?), groups: (.*) \},",
        source,
    )
]
names = [card[0] for card in cards]
assert len(cards) == len(set(names)) == 171
assert len(set(sponsors)) == 9
assert sorted(tuple(card[3]) for card in cards[135:]) == list(combinations(range(9), 2))


def expand(group):
    """Interpret the words a pilot sees without using the stored numeric IDs."""
    for name in re.split(r", | or ", group.strip("()").removeprefix("any ")):
        if name.endswith(" core"):
            start = sponsors.index(name[:-5]) * 15
            yield from range(start, start + 4)
        else:
            yield names.index(name)


def kind(index):
    if index >= 135:
        return "Duo"
    return (["Attack", "Special", "Dash", "Drone"] + ["Passive"] * 4
            + ["Support"] * 6 + ["Legendary"])[index % 15]


lines = [
    "# Overdrive 2.0 sponsor guide",
    "",
    "All values start at Common, level 1. Meet each condition separated by **+**.",
    "An eligible card can appear in a later offer. Each Duo belongs to both sponsors.",
    "Each core fills its slot for the run. Later offers skip filled slots. Other cards stack independently.",
    "",
    "Generated from the [playable catalog](../bundles/overdrive/scripts/catalog.mc) with "
    "`python3 scripts/sponsors.py --write`.",
    "",
    "## Combat rules",
    "",
    "- **Direct hits** come from Attack, Special, a damaging Dash or a Drone weapon. "
    "A piercing shot counts once per target. Reflections, Fuse blasts, Shard bites and damage over time "
    "do not count toward direct hits.",
    "- **Movement bonuses** work during normal flight and dashes. Overtake, Slipstream, Bank Turn "
    "and Scavenger Run can keep them active after you stop.",
    "- **Close Pass** triggers on every third direct hit, even against a single foe. "
    "Thread the Needle also triggers it on each reflection without changing the hit count.",
    "- **Ground Rod** builds a charge every 0.6s, even while flying. You can store one charge, "
    "or two with Capacitor. A charge automatically boosts your next direct hit.",
    "- **Burn** stacks deal damage together for 3s. Each new stack refreshes the duration. "
    "A foe can carry up to 25 stacks per pilot.",
    "- **Fuses** burst around their target after 1s. Each pilot can have one active Fuse per foe.",
    "- **Shards** hunt and bite foes. You can have six at once before upgrading Full Nest.",
]
paths = 0
for i, (name, text, gate, owners, raw) in enumerate(cards):
    if i < 135:
        assert owners == [i // 15] * 2
    expected = [set(expand(group)) for group in gate.split(" + ")] if gate else []
    groups = [set(values) - {255} for values in raw if values[0] != 255]
    assert groups == expected, name
    assert bool(groups) == (i >= 135 or i % 15 >= 8), name
    # Every combination with distinct core slots should open the offer.
    possible = 0
    for picks in product(*groups):
        assert all(v < i for v in picks), name
        slots = [v % 15 for v in picks if v % 15 < 4]
        if len(slots) == len(set(slots)):
            possible += 1
    assert possible, name
    paths += possible
    if i % 15 == 0 and i <= 135:
        header = sponsors[i // 15] if i < 135 else "Duos"
        lines.extend(["", f"## {header}", "", "| Card | Track | Effect | Requires |", "|---|---|---|---|"])
    track = kind(i) if i < 135 else " + ".join(sponsors[n] for n in owners)
    lines.append(f"| **{name}** | {track} | {text} | {gate or 'Open'} |")

output = root / "docs/SPONSORS.md"
document = "\n".join(lines) + "\n"
if "--write" in sys.argv:
    output.write_text(document)
elif output.read_text() != document:
    sys.exit("Update docs/SPONSORS.md with python3 scripts/sponsors.py --write")
print(f"{len(cards)} cards, 36 unique pairs, {paths} compatible immediate prerequisite combinations")
