"""Cross-platform headless test entry for Aegis Grid.

Mirrors the suite groups of tools/Test-FlightLab.ps1 without requiring PowerShell 7.
Session (two processes), Peers (multi-process LAN/WebRTC) and BossTrace (trace
validation) still need the PowerShell runner or a dedicated follow-up task.

Usage:
    python tools/test.py --list
    python tools/test.py --group AI
    python tools/test.py --group Core --suite Power,Value
    python tools/test.py --group Balance --runs 60 --seed 20261222 --report report.json
"""
import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_GODOT = "Godot_v4.8-stable_win64_console.exe"

# Same ownership as tools/Test-FlightLab.ps1: each suite belongs to one group.
GROUPS = {
    "Core": [
        "CombatOrders", "Pact", "PortRules", "RuleSource", "TextConsistency", "SchemaCoverage", "Power", "LivePower", "Relay", "Review", "Trigger", "Value",
        "Archive", "Dock", "Market", "ModeFlow", "Modes", "Session", "StrategyRecords",
        "Voyage", "Boss", "Duel", "Endurance", "Fleet", "NewFleet", "Passage", "Sector",
        "BossTrace", "Control", "Flight", "PilotInput", "Rebound", "Style", "Pilot", "Visual", "Signal",
        "Music", "Interface", "Render", "Shutdown",
    ],
    "Coop": ["Feed", "StrategyDraft", "Room", "Peers"],
    "AI": ["Autopilot"],
    "Balance": ["Output", "Curve"],
}
GPU_ONLY = {"Render", "Interface", "Shutdown"}
VIDEO_FLAGS = [
    "--audio-driver", "Dummy", "--rendering-method", "gl_compatibility",
    "--resolution", "1920x1080", "--position", "-3200,-1800", "--disable-vsync",
]
SCRIPT_SUITES = {
    "Room": ("res://tests/coop/RoomCheck.gd", r"^Room checks: ([1-9][0-9]*) failures: 0$"),
}
UNSUPPORTED = {
    "Session": "two-process save/load check; run tools/Test-FlightLab.ps1 -Suite Session",
    "Peers": "multi-process LAN/WebRTC checks; run tools/Test-FlightLab.ps1 -Group Coop",
    "BossTrace": "trace validation; run tools/Test-FlightLab.ps1 -Suite BossTrace",
}
PROBLEM = re.compile(r"ERROR:|WARNING:|SCRIPT ERROR|^Fail:")
CURVE_ROW_COUNT = 15


def scene_suites() -> dict:
    found = {}
    for scene in sorted((ROOT / "tests").rglob("*Checks.tscn")):
        name = scene.stem[: -len("Checks")]
        found[name] = scene.relative_to(ROOT).as_posix()
    return found


def available_suites() -> dict:
    suites = scene_suites()
    trace = ROOT / "tests" / "combat" / "BossTrace.tscn"
    if trace.exists():
        suites["BossTrace"] = trace.relative_to(ROOT).as_posix()
    for name in SCRIPT_SUITES:
        suites[name] = None
    suites["Peers"] = None
    suites["Curve"] = None
    return suites


def check_groups() -> None:
    available = set(available_suites())
    declared = [name for members in GROUPS.values() for name in members]
    duplicates = sorted({name for name in declared if declared.count(name) > 1})
    missing = sorted(set(declared) - available)
    unowned = sorted(available - set(declared))
    if duplicates or missing or unowned:
        raise SystemExit(
            "Test groups must match the available suites exactly once. "
            f"duplicates={duplicates} missing={missing} unowned={unowned}"
        )


def select(args) -> tuple:
    if args.suite:
        selected = sorted({part.strip() for part in args.suite.split(",") if part.strip()})
    else:
        if args.group:
            requested = [part.strip() for part in args.group.split(",") if part.strip()]
        elif args.runs is not None or args.seed is not None:
            requested = ["Balance"]
        else:
            requested = ["Core", "Coop", "AI"]
        for key in requested:
            if key not in GROUPS:
                raise SystemExit(f"Unknown group '{key}'. Choose Core, Coop, AI or Balance.")
        selected = sorted({name for key in requested for name in GROUPS[key]})
    if not selected:
        raise SystemExit("No suites selected. Use --list to see the groups.")
    available = available_suites()
    unknown = [name for name in selected if name not in available]
    if unknown:
        raise SystemExit(f"Unknown suite '{unknown[0]}'. Use --list to see the groups.")
    if not args.graphics and not args.list:
        blocked = [name for name in selected if name in GPU_ONLY]
        if blocked:
            raise SystemExit(f"Suite '{blocked[0]}' needs --graphics (or use --list).")
    if args.damage_log and "Output" not in selected:
        raise SystemExit("--damage-log requires Output in the selection.")
    if (args.runs is not None or args.seed is not None) and "Curve" not in selected:
        raise SystemExit("--runs/--seed require Curve in the selection (use --group Balance).")
    return selected, bool(args.suite)


def resolve_godot(value: str) -> str:
    candidate = value or os.environ.get("GODOT") or DEFAULT_GODOT
    found = shutil.which(candidate)
    if found:
        return found
    path = Path(candidate)
    if path.is_file():
        return str(path)
    raise SystemExit(f"Godot executable not found: '{candidate}'. Pass --godot or set GODOT.")


def run_engine(godot: str, label: str, flags: list, work: Path, timeout: float) -> tuple:
    log = work / f"{label}.log"
    stdout = work / f"{label}.stdout"
    command = [godot, "--path", str(ROOT), "--log-file", str(log), *flags]
    started = time.monotonic()
    with stdout.open("wb") as out:
        try:
            code = subprocess.run(command, stdout=out, stderr=subprocess.STDOUT, timeout=timeout).returncode
        except subprocess.TimeoutExpired:
            code = -1
    elapsed = time.monotonic() - started
    lines = []
    for source in (log, stdout):
        if source.exists():
            lines += source.read_text("utf-8", errors="replace").splitlines()
    return code, elapsed, lines


def prepare_extension_list() -> None:
    extensions = ROOT / ".godot" / "extension_list.cfg"
    if not extensions.exists():
        extensions.parent.mkdir(parents=True, exist_ok=True)
        extensions.write_text("res://addons/webrtc_native/webrtc_native.gdextension\n", "utf-8")


def scene_flags(name: str, scene: str, graphics: bool) -> list:
    if graphics and name in {"Render", "Signal", "Interface", "Shutdown", "Feed"}:
        flags = list(VIDEO_FLAGS)
        if name == "Signal":
            flags += ["--max-fps", "120"]
    else:
        flags = ["--headless"]
    limit = 9000 if name == "Render" else 3000
    return flags + ["--quit-after", str(limit), f"res://{scene}"]


def curve_run(godot: str, args, work: Path) -> dict:
    csv = work / "curve.csv"
    flags = [
        "--headless", "--script", "res://tests/balance/CurveStudy.gd", "--",
        f"runs={args.runs}", f"seed={args.seed}", f"out={csv.as_posix()}",
    ]
    code, elapsed, lines = run_engine(godot, "Curve", flags, work, args.timeout)
    summary = next((line for line in reversed(lines) if line.startswith("CURVE complete ")), "")
    problems = [line for line in lines if PROBLEM.search(line)]
    rows = sum(1 for _ in csv.open("r", encoding="utf-8", errors="replace")) if csv.exists() else 0
    expected = 1 + CURVE_ROW_COUNT * args.runs
    ok = code == 0 and bool(summary) and not problems and rows == expected
    return {
        "name": "Curve", "status": "pass" if ok else "fail", "seconds": round(elapsed, 1),
        "checks": None, "message": summary or (problems[:1] or [f"rows {rows}/{expected}"])[0],
        "rows": rows,
    }


def run_suite(godot: str, name: str, args, work: Path, suites: dict) -> dict:
    if name == "Curve":
        return curve_run(godot, args, work)
    pattern = None
    if name in SCRIPT_SUITES:
        script, pattern = SCRIPT_SUITES[name]
        flags = ["--headless", "--script", script]
    else:
        flags = scene_flags(name, suites[name], args.graphics)
    code, elapsed, lines = run_engine(godot, name, flags, work, args.timeout)
    problems = [line for line in lines if PROBLEM.search(line)]
    match = None
    if pattern is None:
        pattern = rf"^{re.escape(name)} checks:? ([1-9][0-9]*) failures:? 0$"
        pattern = re.compile(pattern)
    else:
        pattern = re.compile(pattern)
    for line in lines:
        found = pattern.match(line.strip())
        if found:
            match = found
    ok = code == 0 and match is not None and not problems
    checks = int(match.group(1)) if match else None
    message = match.group(0) if match else ""
    if name == "Autopilot" and ok:
        metrics = [line for line in lines if line.startswith(("Pilot range:", "Range "))]
        message = "\n".join([*metrics, message])
    if not ok:
        message = (problems[:1] or [line for line in lines if line.strip()][-1:] or ["no output"])[0]
    return {
        "name": name, "status": "pass" if ok else "fail", "seconds": round(elapsed, 1),
        "checks": checks, "message": message.strip(),
        "tail": [] if ok else [line for line in lines if line.strip()][-8:],
        "problems": problems[:8],
    }


def main() -> int:
    parser = argparse.ArgumentParser(description="Headless Aegis Grid test runner (no PowerShell required).")
    parser.add_argument("--godot", default="", help="Godot console executable (default: $GODOT or %s)" % DEFAULT_GODOT)
    parser.add_argument("--group", default="", help="Core, Coop, AI, Balance (comma separated)")
    parser.add_argument("--suite", default="", help="Comma separated suite names; overrides --group")
    parser.add_argument("--graphics", action="store_true", help="Include GPU/audio suites and video flags")
    parser.add_argument("--list", action="store_true", help="Print groups and exit")
    parser.add_argument("--skip-import", action="store_true", help="Skip the --headless --import warm-up")
    parser.add_argument("--runs", type=int, default=None, help="CurveStudy sample count (implies Balance)")
    parser.add_argument("--seed", type=int, default=None, help="CurveStudy seed (implies Balance)")
    parser.add_argument("--damage-log", default="", help="Copy Output suite log to this path")
    parser.add_argument("--report", default="", help="Write a JSON report to this path")
    parser.add_argument("--timeout", type=float, default=600.0, help="Seconds per suite (default 600)")
    args = parser.parse_args()
    if args.runs is not None and args.runs < 1:
        raise SystemExit("--runs must be positive.")

    check_groups()
    if args.list:
        for key, members in GROUPS.items():
            print(f"{key} ({len(members)})  {', '.join(members)}")
        print(f"Default: Core + Coop + AI. Requires --graphics: {', '.join(sorted(GPU_ONLY))}.")
        return 0

    selected, explicit = select(args)
    if args.runs is None and "Curve" in selected:
        args.runs = 60
    if args.seed is None and "Curve" in selected:
        args.seed = 20261222
    godot = resolve_godot(args.godot)
    for key, members in GROUPS.items():
        chosen = [name for name in members if name in selected]
        if chosen:
            print(f"{key} ({len(chosen)})  {', '.join(chosen)}")

    suites = available_suites()
    started = time.monotonic()
    report = {"godot": godot, "selected": selected, "suites": [], "skipped": [], "total_checks": 0}
    with tempfile.TemporaryDirectory(prefix="Ageis-Check-") as temp:
        work = Path(temp)
        if not args.skip_import:
            prepare_extension_list()
            code, elapsed, lines = run_engine(godot, "Import", ["--headless", "--import"], work, args.timeout)
            problems = [line for line in lines if PROBLEM.search(line)]
            if code != 0 or problems:
                print(f"Import failed (exit {code}).")
                for line in (problems[:8] or lines[-8:]):
                    print(line)
                return 1
            print(f"Import ok ({elapsed:.1f}s)")
        failed = 0
        for name in selected:
            if name in UNSUPPORTED:
                print(f"SKIP {name}: {UNSUPPORTED[name]}")
                report["skipped"].append({"name": name, "reason": UNSUPPORTED[name]})
                continue
            result = run_suite(godot, name, args, work, suites)
            report["suites"].append(result)
            if result["status"] == "pass":
                report["total_checks"] += result["checks"] or 0
                if result["checks"] is None:
                    print(f"{name} ok  {result['seconds']}s  {result['message']}")
                else:
                    print(f"{result['message']}  ({result['seconds']}s)")
            else:
                failed += 1
                print(f"FAIL {name} (exit problems, {result['seconds']}s)")
                for line in (result.get("problems") or []) + result.get("tail", [])[-4:]:
                    print("  " + line)
            if name == "Output" and args.damage_log:
                shutil.copyfile(work / "Output.log", args.damage_log)
    report["seconds"] = round(time.monotonic() - started, 1)
    report["failed"] = failed
    passed = sum(1 for item in report["suites"] if item["status"] == "pass")
    if report["skipped"]:
        print(f"{len(report['skipped'])} suite(s) skipped: {', '.join(item['name'] for item in report['skipped'])}")
    print(f"{report['total_checks']} checks passed in {passed} suites; {failed} failed; {report['seconds']}s total.")
    if args.report:
        Path(args.report).write_text(json.dumps(report, ensure_ascii=False, indent=2), "utf-8")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
