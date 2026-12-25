"""Run the real Godot scenes in isolated processes. No production debug switches."""
import argparse
from contextlib import contextmanager
import os
from pathlib import Path
import socket
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parents[1]


@contextmanager
def rendezvous(args, work):
    """Use the standalone beacon, isolated on loopback, for a short-code run."""
    if not getattr(args, "short_code", False):
        yield None
        return
    with socket.socket() as probe:
        probe.bind(("127.0.0.1", 0))
        port = probe.getsockname()[1]
    user = work / "signal"
    user.mkdir()
    env = dict(os.environ, APPDATA=str(user), XDG_DATA_HOME=str(user), XDG_CONFIG_HOME=str(user))
    if getattr(args, "signal_bin", None):
        command = [str(args.signal_bin.resolve()), "--headless", "--", str(port)]
    else:
        command = [args.godot, "--headless", "--path", str(ROOT), "--script", "res://tools/SignalServer.gd", "--", str(port)]
    if getattr(args, "autopilot", False):
        command.append("--autopilot")
    with (user / "signal.log").open("wb") as output:
        server = subprocess.Popen(command, env=env, stdout=output, stderr=subprocess.STDOUT,
                                  creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
        try:
            for _ in range(200):
                if server.poll() is not None:
                    break
                if "signaling ready" in (user / "signal.log").read_text("utf-8", errors="replace"):
                    yield f"ws://127.0.0.1:{port}"
                    return
                time.sleep(0.1)
            raise SystemExit("Local signaling failed to start")
        finally:
            if server.poll() is None:
                server.terminate()
            server.wait(timeout=10)


def run(args, work, launcher=None):
    with rendezvous(args, work) as signal:
        run_crew(args, work, launcher, signal)


def run_crew(args, work, launcher, signal):
    children = []
    logs = []
    try:
        for i in range(1, args.players + 1):
            user = work / f"profile-{i}"
            user.mkdir()
            env = dict(os.environ, APPDATA=str(user), XDG_DATA_HOME=str(user), XDG_CONFIG_HOME=str(user))
            cmd, location = ([args.godot, "--path", str(ROOT)], str(work)) if launcher is None else launcher(i, user)
            cmd += ["--audio-driver", "Dummy", "--max-fps", "90"]
            if args.verbose:
                cmd += ["--verbose"]
            if args.visual:
                cmd += ["--resolution", "1440x810", "--position", "-3600,-1800", "--disable-vsync"]
            else:
                cmd += ["--headless"]
            if launcher is None:
                cmd += ["--script", "res://tests/coop/RunPilot.gd"]
            cmd += ["--", location, str(i), str(args.players)]
            if signal:
                cmd.append("online")
                env["AEGIS_SIGNAL_URL"] = signal
            if args.visual:
                cmd.append("visual")
            if getattr(args, "attrition", False):
                cmd.append("attrition")
            if getattr(args, "autopilot", False):
                cmd.append("autopilot")
            if getattr(args, "final_loss", False):
                cmd.append("final-loss")
            log = (work / f"pilot-{i}.log").open("wb")
            logs.append(log)
            children.append(subprocess.Popen(cmd, stdout=log, stderr=subprocess.STDOUT, env=env,
                                             creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0)))
        start = time.monotonic()
        success = False
        while time.monotonic() - start < 315:
            results = [p.poll() for p in children]
            files = [Path(log.name).read_text(encoding="utf-8", errors="replace") for log in logs]
            if any("SCRIPT ERROR" in file or "ERROR:" in file for file in files):
                break
            if any(code not in (None, 0) for code in results):
                break
            if all(code == 0 for code in results):
                success = all(" PASS " in file for file in files)
                break
            time.sleep(0.25)
        for log in logs:
            rows = Path(log.name).read_text(encoding="utf-8", errors="replace").splitlines()
            if success:
                print(next(line for line in rows if line.startswith("RESULT")))
            else:
                cursor = next((i for i, line in enumerate(rows) if "ERROR" in line or " FAIL " in line), len(rows))
                print(*rows[max(0, cursor-9):cursor+12], sep="\n")
        if not success:
            raise SystemExit("Co-op voyage failed")
    finally:
        for child in children:
            if child.poll() is None:
                child.terminate()
            child.wait(timeout=10)
        for log in logs:
            log.close()
        (work / "room").unlink(missing_ok=True)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--godot", default="Godot_v4.8-stable_win64_console.exe" if os.name == "nt" else "godot")
    parser.add_argument("--players", type=int, choices=[2, 3, 4], default=2)
    parser.add_argument("--out", type=Path)
    parser.add_argument("--visual", action="store_true")
    parser.add_argument("--short-code", action="store_true", help="Start the local signaling service and use a short invite")
    parser.add_argument("--signal-bin", type=Path, help="Use an exported service instead of the Godot editor")
    parser.add_argument("--attrition", action="store_true",
                        help="Eliminate the captain, spectate, transfer and finish with fewer pilots")
    parser.add_argument("--autopilot", action="store_true", help="Enter co-op through the Autopilot route")
    parser.add_argument("--final-loss", action="store_true", help="Lose all ships before overtime and check terminal standings")
    parser.add_argument("--verbose", action="store_true")
    args = parser.parse_args()
    if args.signal_bin:
        args.short_code = True
    if args.out:
        args.out.mkdir(parents=True, exist_ok=False)
        run(args, args.out.resolve())
    else:
        with tempfile.TemporaryDirectory(prefix="ag-coop-") as tmp:
            run(args, Path(tmp))


if __name__ == "__main__":
    main()
