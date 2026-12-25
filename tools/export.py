"""Export the same clean Godot project to Windows x64, Linux x64 and Web."""
import argparse
import configparser
import hashlib
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

ROOT = Path(__file__).resolve().parents[1]
RTC = ROOT / "addons/webrtc_native"
ROOM_LIBRARY = {
    "windows": "libwebrtc_native.windows.template_release.x86_64.dll",
    "linux": "libwebrtc_native.linux.template_release.x86_64.so",
}
# Preset name, executable (or web entry point), archive suffix.
TARGETS = {
    "windows": ("Windows Desktop", "Aegis Grid.exe", "Windows-x86_64"),
    "linux": ("Linux", "AegisGrid.x86_64", "Linux-x86_64"),
    "web": ("Web", "index.html", "Web"),
}


def sha256(stream):
    digest = hashlib.sha256()
    for chunk in iter(lambda: stream.read(1024 * 1024), b""):
        digest.update(chunk)
    return digest.hexdigest()


def run(label, *args, env=None, timeout=300):
    result = subprocess.run(args, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                            encoding="utf-8", errors="replace", timeout=timeout)
    if result.returncode or "ERROR:" in result.stdout or "SCRIPT ERROR" in result.stdout:
        print(result.stdout, file=sys.stderr)
        raise SystemExit(f"{label} failed (exit {result.returncode})")
    for line in result.stdout.splitlines():
        if "WARNING:" in line:
            print(line)
    print(f"{label} OK", flush=True)
    return result.stdout


def check_presets(stage, targets, version):
    cfg = configparser.ConfigParser(interpolation=None)
    cfg.read(stage / "export_presets.cfg", encoding="utf-8")
    for target in targets:
        name = TARGETS[target][0]
        sections = [s for s in cfg if cfg[s].get("name") == f'"{name}"']
        if len(sections) != 1 or cfg[sections[0]]["platform"] != f'"{name}"':
            raise SystemExit(f"Expected one {name} preset")
        options = cfg[sections[0] + ".options"]
        if target == "web":
            if options.get("variant/thread_support") != "false":
                raise SystemExit("The embedded Web build needs the single-threaded template")
            continue
        if (options.get("gdnc/compile_scripts") != "true" or
                options.get("binary_format/embed_pck") != "false" or
                options.get("binary_format/architecture") != '"x86_64"'):
            raise SystemExit(f"Expected native x86_64 resources for {name}")
        if target == "windows":
            for field in ("file_version", "product_version"):
                if options.get("application/" + field) != f'"{version}.0"':
                    raise SystemExit(f"Update the Windows {field} to {version}.0")


def add_documents(folder, version, args):
    for src, name in [("Play.md", "Readme.txt"), ("试玩说明.md", "Readme-zh-CN.txt")]:
        guide = (ROOT / "docs" / src).read_text("utf-8")
        if not guide.splitlines()[0].endswith(" " + version):
            raise SystemExit(f"Update {src} to {version} before packaging")
        if args.itch:
            guide += f"\nAegis-Grid-{version}-Source.zip\n"
        if args.source_url:
            guide += "\n" + args.source_url + "\n"
        guide = re.sub(r"^#+ ", "", guide, flags=re.M).replace("**", "").replace("`", "")
        (folder / name).write_text(guide, encoding="utf-8-sig")
    shutil.copyfile(ROOT / "LICENSE", folder / "LICENSE.txt")
    if folder.name in ROOM_LIBRARY:
        shutil.copyfile(ROOT / "tools/squad.cfg.example", folder / "squad.cfg.example")
        for license_file in RTC.glob("LICENSE.*"):
            shutil.copyfile(license_file, folder / (license_file.name + ".txt"))
        shutil.copyfile(RTC / "NOTICE.md", folder / "WebRTC.txt")
    for name in ("GODOT_LICENSE.txt", "GODOT_COPYRIGHT.txt"):
        shutil.copyfile(ROOT / "docs/licenses" / name, folder / name)
    ofl = (ROOT / "assets/fonts/OFL.txt").read_text("utf-8-sig")
    (folder / "OFL.txt").write_text(
        "Flight Lab CN is a renamed subset of Source Han Sans CN Medium 2.005.\n" + ofl,
        encoding="utf-8")


def package(folder, path, binary):
    # Windows ZIP writers normally discard POSIX permissions. Set the host
    # and mode explicitly so 'unzip' on Linux yields a launchable game.
    files = sorted(folder.iterdir())
    with ZipFile(path, "w") as archive:
        for file in files:
            entry = ZipInfo.from_file(file, file.name)
            entry.create_system = 3
            entry.external_attr = (0o100755 if file == binary else 0o100644) << 16
            entry.compress_type = ZIP_DEFLATED
            with file.open("rb") as src, archive.open(entry, "w") as out:
                shutil.copyfileobj(src, out, 1024 * 1024)
    with ZipFile(path) as archive:
        for file in files:
            with archive.open(file.name) as copy, file.open("rb") as original:
                if sha256(copy) != sha256(original):
                    raise SystemExit(f"Corrupt ZIP entry {file.name}")
        if binary and archive.getinfo(binary.name).external_attr >> 16 != 0o100755:
            raise SystemExit(f"Missing executable bit on {binary.name}")
    print(f"{path.name} verified", flush=True)


def check_native(target, entry):
    library = entry.with_suffix(".dll") if target == "windows" else Path(str(entry) + ".so")
    for required in (library, entry.with_suffix(".pck")):
        if not required.is_file() or not required.stat().st_size:
            raise SystemExit(f"Missing native game component {required.name}")


def check_export(target, entry, work):
    if target == "web":
        if list(entry.parent.glob("libwebrtc_native*")):
            raise SystemExit("Unexpected desktop library in Web package")
        for ext in (".html", ".js", ".wasm", ".pck", ".audio.worklet.js"):
            if not entry.with_suffix(ext).stat().st_size:
                raise SystemExit(f"Missing Web runtime file {ext}")
        return
    check_native(target, entry)
    library = ROOM_LIBRARY[target]
    companion = entry.parent / library
    if not companion.is_file() or (RTC / "lib" / library).read_bytes() != companion.read_bytes():
        raise SystemExit(f"Missing or changed WebRTC runtime for {target}")
    with entry.open("rb") as stream:
        expected = b"MZ" if target == "windows" else b"\x7fELF\x02"
        if stream.read(len(expected)) != expected:
            raise SystemExit(f"Unexpected executable format for {target}")
    if target == "linux":
        entry.chmod(0o755)
    if not sys.platform.startswith({"windows": "win32", "linux": "linux"}[target]):
        return
    profile = work / "test-profile"
    profile.mkdir(exist_ok=True)
    env = dict(os.environ, APPDATA=str(profile), XDG_DATA_HOME=str(profile))
    output = run(target + " startup", str(entry), "--headless", "--quit-after", "15",
                 "--log-file", str(work / "startup.log"), env=env, timeout=60)
    if "Godot Engine" not in output or "WARNING:" in output:
        raise SystemExit(output)


def stage_game(args, stage, desktop):
    stage.mkdir()
    version_line = subprocess.check_output([args.godot, "--version"], text=True).strip()
    if not version_line.startswith("4.8.stable."):
        raise SystemExit(f"Expected Godot 4.8 stable, got {version_line.strip()}")
    for name in ("src", "assets"):
        shutil.copytree(ROOT / name, stage / name)
    for name in ("project.godot", "default_bus_layout.tres", "export_presets.cfg",
                 "ship_icon.png", "ship_icon.png.import"):
        shutil.copyfile(ROOT / name, stage / name)
    version = re.search(r'^config/version="(\d+\.\d+\.\d+)"$',
                        (stage / "project.godot").read_text("utf-8"), re.M)[1]
    if desktop:
        addon = Path(os.environ.get("GDNC_ADDON", ROOT / ".local/gdnc/addons/gdnc"))
        if not (addon / "gdnc.gdextension").is_file():
            raise SystemExit("Install GDNC with tools/install_gdnc.py first")
        os.environ.setdefault("GDNC_TOOLCHAIN", str(ROOT / ".local/gdnc/host"))
        shutil.copytree(addon, stage / "addons/gdnc")
        shutil.copytree(RTC, stage / "addons/webrtc_native")
        (stage / ".godot").mkdir()
        (stage / ".godot/extension_list.cfg").write_text(
            "res://addons/gdnc/gdnc.gdextension\nres://addons/webrtc_native/webrtc_native.gdextension\n", encoding="utf-8")
    check_presets(stage, args.platforms, version)
    engine = [args.godot, "--headless", "--path", str(stage)]
    run("Godot import", *engine, "--import")
    return engine, version


def build(args, work):
    targets = list(dict.fromkeys(args.platforms))
    # Web never scans or embeds a desktop GDExtension descriptor.
    stages = {}
    sums = []
    for target in targets:
        desktop = target in ROOM_LIBRARY
        if desktop not in stages:
            stages[desktop] = stage_game(args, work / ("desktop_src" if desktop else "web_src"), desktop)
        engine, version = stages[desktop]
        prefix = f"Aegis-Grid-{version}" if args.itch else "Aegis-Grid"
        preset, filename, suffix = TARGETS[target]
        folder = work / target
        folder.mkdir()
        entry = folder / filename
        run(preset, *engine, "--export-release", preset, str(entry), timeout=1200)
        if desktop:
            for notice in ("LICENSE", "THIRD_PARTY_NOTICES.md"):
                shutil.copyfile(Path(engine[3]) / "addons/gdnc" / notice, folder / ("GDNC-" + notice))
        check_export(target, entry, work)
        if args.itch and target != "web":
            (folder / ".itch.toml").write_text(
                f'[[actions]]\nname = "play"\npath = "{filename}"\n', encoding="utf-8")
        add_documents(folder, version, args)
        archive = work / f"{prefix}-{suffix}.zip"
        package(folder, archive, entry if target != "web" else None)
        with archive.open("rb") as stream:
            sums.append((sha256(stream), archive))
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    if out == ROOT / "build" or ROOT / "build" in out.parents:
        (ROOT / "build/.gdignore").touch()
    for expected, archive in sums:
        copy = shutil.copyfile(archive, out / archive.name)
        with copy.open("rb") as stream:
            if sha256(stream) != expected:
                raise SystemExit(f"Copy failed for {archive.name}")
    (out / "SHA256SUMS.txt").write_bytes(
        "".join(f"{digest}  {file.name}\n" for digest, file in sums).encode("ascii"))
    print(f"Packages in {out}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default="Godot_v4.8-stable_win64_console.exe" if os.name == "nt" else "godot")
    parser.add_argument("--platforms", nargs="+", choices=TARGETS, type=str.lower, default=list(TARGETS))
    parser.add_argument("--output", type=Path, default=ROOT / "build")
    parser.add_argument("--source-url")
    parser.add_argument("--itch", action="store_true", help="Add versioned names and itch app launchers")
    with TemporaryDirectory(prefix="AegisGrid-") as temp:
        build(parser.parse_args(), Path(temp))
