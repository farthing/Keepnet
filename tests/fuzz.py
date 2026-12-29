"""Random use of Keepnet outside the game, looking for what the written tests don't think of.

    .venv\\Scripts\\python tests\\fuzz.py [runs] [steps] [first seed]

Each run is a fresh Lua with the stand-in game (wowstub.lua) and a seed of its own: the same seed does the
same again. fuzz.lua has the steps and the rules. Prints each broken rule once, with how many runs broke it
and the first seed that did.
"""
import collections
import multiprocessing
import sys
import time

import run_tests as T


def one(job):
    seed, steps = job
    lua, load = T.new_lua()
    load(T.TESTS / "wowstub.lua")
    stub = lua.globals().Stub
    fuzz = load(T.TESTS / "fuzz.lua")
    before = T.global_names(lua)

    def load_addon():
        ns = lua.table()
        for name in T.toc_files():
            load(T.ADDON / name, "Keepnet", ns)
        return ns

    stub.loadAddon = load_addon
    try:
        text = fuzz.run(load_addon, seed, steps)
    except Exception as error:  # the fuzzer itself, or something no rule foresaw
        text = "stopped: " + str(error)
    if isinstance(text, bytes):
        text = text.decode("latin-1")
    found = [part for part in text.split("\1") if part]
    allowed = before | T.ALLOWED_GLOBALS | T.TEST_GLOBALS | set(fuzz.globals.values())
    for name in sorted(T.global_names(lua) - allowed):
        if not name.startswith("KeepnetScanTooltip"):
            found.append("accidental global variable: " + name)
    return seed, found, int(fuzz.steps or 0), dict(fuzz.done.items())


def main():
    runs, steps, first = (int(v) for v in (sys.argv[1:] + ["600", "120", "1"][len(sys.argv) - 1:]))
    began, seen, taken, done = time.time(), collections.OrderedDict(), 0, collections.Counter()
    with multiprocessing.Pool(max(1, min(5, multiprocessing.cpu_count() // 2))) as pool:
        for seed, found, count, did in pool.imap(one, ((s, steps) for s in range(first, first + runs)), 4):
            taken += count
            done.update({str(name): int(times) for name, times in did.items()})
            for line in found:
                rule = line.split("  [", 1)[0]
                times, example = seen.get(rule, (0, (seed, line)))
                seen[rule] = (times + 1, example)
    print(f"{runs} runs, {taken} steps in {time.time() - began:.0f} s")
    print("  did:", ", ".join(f"{name} {times}" for name, times in sorted(done.items())))
    for rule, (count, (seed, line)) in sorted(seen.items(), key=lambda item: -item[1][0]):
        print(f"  {count:5} runs, first seed {seed}: {line[:420]!r}")
    print("RESULT:", "nothing found" if not seen else f"{len(seen)} rules broken")
    return 1 if seen else 0


if __name__ == "__main__":
    sys.exit(main())
