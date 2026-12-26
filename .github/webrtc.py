"""Fetch the official Godot WebRTC desktop extension and its license notices."""
import hashlib
from pathlib import Path
import subprocess
import tempfile
import zipfile

URL = "https://github.com/godotengine/webrtc-native/releases/download/1.2.2-stable/godot-extension-webrtc_native.zip"
DIGEST = "98e9446921740d995bd9ca1be48798dc3c2ceed51e044a25ce18b3cff11f56e5"


def install(project, cache):
    path = cache / "webrtc.zip"
    cache.mkdir(parents=True, exist_ok=True)
    if not path.exists() or hashlib.sha256(path.read_bytes()).hexdigest() != DIGEST:
        with tempfile.TemporaryDirectory(dir=cache) as tmp:
            download = Path(tmp) / path.name
            subprocess.run(["curl", "-fsSL", "--retry", "3", "-o", download, URL], check=True)
            if hashlib.sha256(download.read_bytes()).hexdigest() != DIGEST:
                raise ValueError("Unexpected WebRTC extension digest")
            download.replace(path)
    notices = []
    with zipfile.ZipFile(path) as archive:
        for name in archive.namelist():
            if "/LICENSE." in name:
                notices.append(Path(name).name + "\n" + archive.read(name).decode())
            elif name.endswith(".gdextension") or ".macos." in name or (
                ".windows." in name and name.endswith(".x86_64.dll")
            ):
                dest = Path(archive.extract(name, project))
                if dest.suffix == ".dylib":
                    dest.chmod(0o755)
    (project / "addons/webrtc_native/NOTICES.txt").write_text("\n\n".join(notices), encoding="utf-8")


if __name__ == "__main__":
    root = Path(__file__).resolve().parents[1]
    install(root, root / ".build")
