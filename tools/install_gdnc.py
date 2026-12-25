"""Install the pinned Windows build host and both x64 desktop runtimes."""
import hashlib
from pathlib import Path
import shutil
import subprocess
from tempfile import TemporaryDirectory
from zipfile import ZipFile

BASE = Path(__file__).resolve().parents[1] / ".local/gdnc"
URL = "https://github.com/anomaleigh/gdnc/releases/download/godot-4.8.stable/"
ASSETS = {
    "gdnc-addon-4.8.stable": (".", "d12430b7d3817657de1851bc5c7d1c95895a836aa95480b32a0fdbe945c7db13"),
    "gdnc-host-4.8.stable-windows-x86_64": ("host", "e8ce4a35ad2cded42a65586f12711a56826a8dc80429fe4fea60ec36c647a347"),
    "gdnc-runtime-4.8.stable-windows-x86_64": ("host/runtime/windows-x86_64", "785435f6c845d43bb9de49af3b177af041302cb326b23d8ec956a8fff11e6663"),
    "gdnc-runtime-4.8.stable-linux-x86_64": ("host/runtime/linux-x86_64", "3fe6963bc57013bf568ef5b7dece22ecb8f2ce62cf90b4fa0a80d4595f79bad0"),
}


def install():
    BASE.parent.mkdir(exist_ok=True)
    (BASE.parent / ".gdignore").touch()
    with TemporaryDirectory(dir=BASE.parent) as tmp:
        stage = Path(tmp) / "gdnc"
        for name, (target, digest) in ASSETS.items():
            archive = Path(tmp) / (name + ".zip")
            subprocess.run(["curl.exe", "-fsSL", "--retry", "3", "-o", str(archive),
                            URL + archive.name], check=True)
            with archive.open("rb") as stream:
                h = hashlib.sha256()
                for block in iter(lambda: stream.read(1024 * 1024), b""):
                    h.update(block)
            if h.hexdigest() != digest:
                raise SystemExit("SHA256 mismatch for " + name)
            with ZipFile(archive) as z:
                z.extractall(stage / target)
        shutil.copytree(stage, BASE, dirs_exist_ok=True)
    print("GDNC installed in", BASE)


if __name__ == "__main__":
    install()
