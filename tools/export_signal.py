"""Build small, standalone WebSocket rendezvous executables, without game data."""
import argparse
import os
from pathlib import Path
import shutil
from tempfile import TemporaryDirectory

from export import ROOT, TARGETS, package, run, sha256


def stage(directory):
    (directory / "src/coop").mkdir(parents=True)
    for source in ("src/coop/Beacon.gd", "tools/SignalNode.gd"):
        target = directory / ("SignalNode.gd" if source.startswith("tools/") else source)
        shutil.copyfile(ROOT / source, target)
    (directory / "project.godot").write_text(
        'config_version=5\n[application]\nconfig/name="Aegis Grid Signal"\n'
        'run/main_scene="res://Server.tscn"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n',
        encoding="utf-8")
    (directory / "Server.tscn").write_text(
        '[gd_scene format=3]\n[ext_resource type="Script" path="res://SignalNode.gd" id="1"]\n'
        '[node name="Signaling" type="Node"]\nscript = ExtResource("1")\n', encoding="utf-8")
    presets = []
    for index, target in enumerate(("windows", "linux")):
        name = TARGETS[target][0]
        presets.append(f'[preset.{index}]\nname="{name}"\nplatform="{name}"\nrunnable=true\n'
                       'export_filter="all_resources"\ninclude_filter=""\nexclude_filter=""\nexport_path=""\nscript_export_mode=2\n'
                       f'[preset.{index}.options]\nbinary_format/embed_pck=true\n'
                       'binary_format/architecture="x86_64"\napplication/modify_resources=false\n'
                       'debug/export_console_wrapper=0\n')
    (directory / "export_presets.cfg").write_text("\n".join(presets), encoding="utf-8")


def build(editor, output, work):
    directory = work / "source"
    stage(directory)
    engine = [editor, "--headless", "--path", str(directory)]
    run("Import beacon", *engine, "--import")
    output.mkdir(parents=True, exist_ok=True)
    if ROOT in output.parents:
        (output / ".gdignore").touch()
    sums = []
    for target, binary in (("windows", "AegisSignal.exe"), ("linux", "AegisSignal.x86_64")):
        folder = work / target
        folder.mkdir()
        entry = folder / binary
        preset, _, suffix = TARGETS[target]
        run(preset, *engine, "--export-release", preset, str(entry))
        if not entry.is_file() or not entry.stat().st_size:
            raise SystemExit(f"Missing service {binary}")
        for name in ("GODOT_LICENSE.txt", "GODOT_COPYRIGHT.txt"):
            shutil.copyfile(ROOT / "docs/licenses" / name, folder / name)
        shutil.copyfile(ROOT / "LICENSE", folder / "LICENSE.txt")
        (folder / "Readme.txt").write_text(
            "星轨协议 0.9.1  ·  私有信令工具  /  Private signaling\n\n"
            f"  ./{binary} --headless -- 9076\n\n"
            "只在服务机运行。局域网开房和普通玩家都不需要安装此工具。\n"
            "仅监听 127.0.0.1。跨网请将自己的 WSS 地址反向代理到此端口，支持 WebSocket 升级。\n"
            "把相同的信令地址填入各端的 squad.cfg。NAT 穿透与中继另配 STUN / TURN。\n"
            "只协助建立连接，不接收战斗或观战数据。按 Ctrl+C 停止。\n\n"
            "Run on the service host only. LAN games need no installation. Bind is loopback only.\n"
            "Proxy your WSS endpoint to 127.0.0.1 with WebSocket upgrades enabled. Set the same\n"
            "endpoint in squad.cfg on all clients. Configure STUN and TURN separately if needed.\n"
            "Carries signaling only. Stop with Ctrl+C.\n", encoding="utf-8-sig")
        archive = output / f"Aegis-Signal-{suffix}.zip"
        package(folder, archive, entry)
        with archive.open("rb") as stream:
            sums.append(f"{sha256(stream)}  {archive.name}\n")
    (output / "SHA256SUMS.txt").write_bytes("".join(sums).encode("ascii"))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default="Godot_v4.7.1-stable_win64_console.exe" if os.name == "nt" else "godot")
    parser.add_argument("--output", type=Path, default=ROOT / "build/signal")
    args = parser.parse_args()
    with TemporaryDirectory(prefix="aegis-signal-") as temp:
        build(args.godot, args.output.resolve(), Path(temp))
