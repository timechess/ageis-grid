"""Windows / WSL cross-platform QA. Only disposable builds include the pilot."""
import argparse
from pathlib import Path
import shutil
import subprocess
from tempfile import TemporaryDirectory

import export
import test_coop


def wsl_path(path):
    return "/mnt/" + path.drive[0].lower() + path.as_posix()[2:]


def verify(args, tmp):
    stage = tmp / "qa"
    args.platforms = [mode for key, mode in [("W", "windows"), ("L", "linux")] if any(key in seats for seats in args.seats)]
    engine, _ = export.stage_game(args, stage, True)
    # A separate autoload operates the original game scene. The normal export
    # path copies neither tests nor this setting into a player package.
    shutil.copyfile(export.ROOT / "tests/coop/Pilot.gd", stage / "TestPilot.gd")
    with (stage / "project.godot").open("a", encoding="utf-8") as f:
        f.write('\n[autoload]\nTestPilot="*res://TestPilot.gd"\n')
    export.run("QA import", *engine, "--import")
    binaries = {}
    for mode in args.platforms:
        preset, name, _ = export.TARGETS[mode]
        (tmp / mode).mkdir()
        executable = tmp / mode / name
        export.run(preset, *engine, "--export-release", preset, str(executable), timeout=1200)
        export.check_native(mode, executable)
        if not (executable.parent / export.ROOM_LIBRARY[mode]).is_file():
            raise SystemExit("Desktop extension missing")
        binaries[mode] = executable

    for seats in args.seats:
        work = tmp / seats
        work.mkdir()
        args.players = len(seats)
        # WSL2 has its own loopback. Advertise the address on the shared
        # virtual LAN so guests enter the host IP they can actually reach.
        wsl = ["wsl.exe", "--distribution", args.wsl, "--exec"]
        if "L" not in seats:
            test_coop.run(args, work, lambda index, user: ([str(binaries["windows"])], str(work)))
            continue
        gateway = subprocess.check_output(wsl + ["ip", "-4", "route", "show", "default"], text=True).split()[2]
        guest = subprocess.check_output(wsl + ["hostname", "-I"], text=True).split()[0]
        for index, seat in enumerate(seats, 1):
            if seat != seats[0]:
                (work / f"route-{index}").write_text(gateway if seats[0] == "W" else guest, "ascii")

        def launcher(index, user):
            if seats[index-1] == "W":
                return [str(binaries["windows"])], str(work)
            home = wsl_path(user)
            prefix = ["wsl.exe", "--distribution", args.wsl, "--exec", "env",
                      "GODOT_SILENCE_ROOT_WARNING=1", "XDG_DATA_HOME=" + home,
                      "XDG_CONFIG_HOME=" + home, "XDG_CACHE_HOME=" + home]
            return prefix + [wsl_path(binaries["linux"])], wsl_path(work)

        print("Seat order", seats, flush=True)
        test_coop.run(args, work, launcher)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default="Godot_v4.8-stable_win64_console.exe")
    parser.add_argument("--wsl", default="Ubuntu")
    parser.add_argument("--seats", nargs="+", default=["WL", "LW", "WLLW"])
    parser.add_argument("--short-code", action="store_true")
    parser.add_argument("--autopilot", action="store_true")
    parser.add_argument("--signal-bin", type=Path)
    parser.add_argument("--attrition", action="store_true")
    parser.set_defaults(visual=False, verbose=False)
    config = parser.parse_args()
    if config.signal_bin:
        config.short_code = True
    if any(not 2 <= len(s) <= 4 or set(s) - set("WL") for s in config.seats):
        parser.error("Use two to four W or L seats per configuration.")
    with TemporaryDirectory(prefix="AG09-Desktop-") as folder:
        verify(config, Path(folder))
