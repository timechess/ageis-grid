"""Collect or compare pilot fixtures. Run this same tool from the referee checkout."""
import argparse
import collections
import json
import os
from pathlib import Path
import subprocess
import shutil
import sys
import tempfile

REFEREE = Path(__file__).resolve().parents[1]
GRADES = ("ROOKIE", "REGULAR", "ACE", "MIXED")
TITLES = ("新手", "普通", "王牌", "混合")
SEED = 20261223


def collect(project, folder, engine):
    """Never open the live game or import resources in a competitor's checkout."""
    project = project.resolve()
    if not (project / "project.godot").is_file():
        raise ValueError(f"Expected a Godot project at {project}")
    folder = folder.resolve()
    folder.mkdir(parents=True, exist_ok=False)
    profile = folder / "profile"
    profile.mkdir()
    env = dict(os.environ, APPDATA=str(profile), XDG_DATA_HOME=str(profile))
    bench = "res://tests/flight/AutopilotChecks.tscn"
    trials = "res://tests/flight/PilotTrials.gd"
    commands = {
        "import": ["--import"],
        "range": [bench, "--", f"range-output={folder / 'range.jsonl'}",
                  f"range-seed={SEED}", "range-runs=6"],
        "holdout": [bench, "--", f"range-output={folder / 'holdout.jsonl'}",
                    "range-seed=43170", "range-runs=2"],
        "trials": ["--script", trials, "--", f"out={folder / 'trials.jsonl'}",
                   "seed=31001", "runs=2"],
        "voyages": ["--script", trials, "--", f"out={folder / 'voyages.jsonl'}",
                    "voyages", "seed=51000", "runs=6"],
    }
    with tempfile.TemporaryDirectory(prefix="pilot-") as tmp:
        root = Path(tmp)
        for name in ("assets", "addons", "tests"):
            shutil.copytree(REFEREE / name, root / name)
        for name in ("project.godot", "default_bus_layout.tres", "ship_icon.png", "ship_icon.png.import"):
            shutil.copy2(REFEREE / name, root / name)
        shutil.copytree(project / "src", root / "src")
        # Flag changes outside the pilot so a revised weapon, wave or boss
        # cannot silently enter a comparison as a driving improvement.
        changed = source_diff(REFEREE, root)
        (folder / "source-diff.txt").write_text("\n".join(changed), encoding="utf-8")
        if changed:
            print("Review candidate source differences in", folder / "source-diff.txt", flush=True)
        for name, args in commands.items():
            log = folder / (name + ".log")
            command = [engine, "--headless", "--path", str(root), "--log-file", str(log)]
            if name != "import":
                command.extend(["--quit-after", "2500"])
            subprocess.run([*command, *args], check=True, env=env)
            if "SCRIPT ERROR:" in log.read_text(encoding="utf-8"):
                raise ValueError(f"Godot script error in {log}")


def source_diff(a, b):
    def sources(project):
        return {f.relative_to(project).as_posix(): f.read_bytes().replace(b"\r\n", b"\n")
                for f in (project / "src").rglob("*") if f.is_file() and f.suffix != ".uid"}
    left, right = sources(a), sources(b)
    return sorted(p for p in left.keys() | right.keys() if left.get(p) != right.get(p))


def read(folder, kind):
    result = {}
    field = "build" if kind != "trials" else "case"
    source = folder / (kind + ".jsonl")
    for line in source.read_text(encoding="utf-8-sig").splitlines():
        r = json.loads(line)
        key = (r["seed"], r[field], r["grade"])
        if key in result:
            raise ValueError(f"Duplicate {key} in {source}")
        if kind != "trials":
            if (r["control"] or r["ticks"] != 2400 or sum(r["sources"]) != r["damage"]
                    or not 0 < r["hits"] <= r["shots"] or not r["bullets"] or not r["skills"]):
                raise ValueError(f"Invalid range run {key} in {source}")
        elif (not 0 < r["ticks"] <= 3600 or (not r["finished"] and r["ticks"] != 3600)
              or (r["grade"] != "MIXED" and r["changes"] != 0)
              or r["won"] != (r["finished"] and r["armor"] > 0)):
            raise ValueError(f"Invalid combat run {key} in {source}")
        result[key] = r
    seeds, grades, count = {
        "range": (range(SEED, SEED + 6), GRADES[:3], 19),
        "holdout": (range(43170, 43172), GRADES[:3], 19),
        "trials": (range(31001, 31003), GRADES, 10),
    }[kind]
    cases = {k[1] for k in result}
    if len(cases) != count or result.keys() != {(s, c, g) for s in seeds for c in cases for g in grades}:
        raise ValueError(f"Incomplete {kind} matrix in {source}")
    if kind == "trials" and not any(r["changes"] for r in result.values()):
        raise ValueError(f"No mixed-mode changes in {source}")
    return result


def verify(reference, other, kind):
    fields = (("pattern", "bullets", "skills", "tags") if kind != "trials"
              else ("build", "groups", "hull"))
    if reference.keys() != other.keys():
        raise ValueError(f"Different {kind} cases")
    for key, a in reference.items():
        b = other[key]
        if (any(a[f] != b[f] for f in fields) or
                (kind != "trials" and a["effects"].keys() != b["effects"].keys())):
            raise ValueError(f"Unmatched fixtures for {key}")


def voyages(folder):
    index = {}
    for line in (folder / "voyages.jsonl").read_text(encoding="utf-8-sig").splitlines():
        run = json.loads(line)
        seed = run["seed"]
        waves = run["waves"]
        if (seed in index or not waves or sum(w["ticks"] for w in waves) != run["ticks"]
                or [w["wave"] for w in waves] != [min(n + 1, 15) for n in range(len(waves))]
                or run["defense"] != waves[-1]["defense"]
                or run["won"] != (waves[-1]["wave"] == 15 and waves[-1]["won"])
                or (not run["won"] and run["defense"] != 0)):
            raise ValueError(f"Invalid voyage {seed} in {folder}")
        index[seed] = run
    if set(index) != set(range(51000, 51006)) or len({v["route"] for v in index.values()}) != 6:
        raise ValueError(f"Incomplete voyages in {folder}")
    return index


def compare_voyages(folders):
    samples = [(f.name, voyages(f)) for f in folders]
    print("完整自律航程 · 六大阵营各一局 · 普通难度 · 精锐骨干")
    print()
    print("|路线|版本|结局|最后一波|防线|受击|超时|战斗秒数|")
    print("|---|---|---|---|---|---|---|---|")
    for seed, control in sorted(samples[0][1].items()):
        for title, runs in samples:
            r = runs[seed]
            waves = r["waves"]
            if (any(r[k] != control[k] for k in ("bans", "route"))
                    or waves[0]["gear"] != control["waves"][0]["gear"]):
                raise ValueError(f"Different voyage opening for seed {seed}")
            print("|{}|{}|{}|{}|{}|{}|{}|{:.1f}|".format(
                r["route"], title, "通关" if r["won"] else "失守", waves[-1]["wave"], r["defense"],
                sum(w["hits"] for w in waves), sum(w["timeout"] for w in waves), r["ticks"] / 60))


def summarize(folders):
    for kind in ("range", "holdout", "trials"):
        sets = [(f.name, read(f, kind)) for f in folders]
        for _, data in sets[1:]:
            verify(sets[0][1], data, kind)
        if kind != "trials":
            print("40 秒靶场 · 每档 114 场" if kind == "range" else "额外种子复核 · 每档 38 场")
            print()
            print("|档位|版本|实伤|开火|命中|命中率|普通弹受击|技能受击|战斗叠层计次|损毁|")
        else:
            print("实战 · 每档 20 场 · 每场最多 60 秒")
            print()
            print("|档位|版本|胜场|超时|损毁|受击总数|场均叠层|逆拨 / 技能窗口|")
        print("|" + "---|" * (10 if kind != "trials" else 8))
        for grade, title in zip(GRADES, TITLES):
            if kind != "trials" and grade == "MIXED":
                continue
            for name, data in sets:
                runs = [r for r in data.values() if r["grade"] == grade]
                sums = collections.Counter()
                for r in runs:
                    sums.update({k: v for k, v in r.items() if isinstance(v, (float, int))})
                if kind != "trials":
                    cells = [f"{sums[k]/len(runs):.1f}" for k in ("damage", "shots", "hits")]
                    for k, n in (("hits", "shots"), ("bullet_hits", "bullets"), ("skill_hits", "skills")):
                        cells.append(f"{sums[k]/sums[n]:.2%}")
                    cells += [sum(v["uses"] for r in runs for v in r["effects"].values()), sums["defeats"]]
                else:
                    cells = [sums["won"], len(runs) - sums["finished"], sums["finished"] - sums["won"],
                             sums["taken"], f"{sums['gains']/len(runs):.1f}", f"{sums['returns']} / {sums['casts']}"]
                print("|" + "|".join(map(str, (title, name, *cells))) + "|")
        print()
    compare_voyages(folders)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--collect", type=Path, metavar="GODOT_PROJECT")
    parser.add_argument("--engine", default="Godot_v4.7.1-stable_win64_console.exe")
    parser.add_argument("folders", nargs="+", type=Path)
    args = parser.parse_args()
    if args.collect:
        if len(args.folders) != 1:
            parser.error("--collect needs one new output directory")
        collect(args.collect, args.folders[0], args.engine)
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    summarize(args.folders)
