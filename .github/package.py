"""Build a tagged Godot release in an isolated project using official templates."""

import hashlib
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]
VERSION = "4.4.1-stable"
BASE = f"https://github.com/godotengine/godot-builds/releases/download/{VERSION}"
SHA512 = {
    "export_templates.tpz": "8f461c7d6e91a0fbabfc95b1e4ca70ff1732c6f2920956a16b086ec2a85b5f7e238baf4dbce60dcc5630fae3bcb9a1fa2ae2027b92cb495c02d082705715e441",
    "macos.universal.zip": "e72933ed15db495a29c918b27adc83596b6a4dc59ec72c927e1591333df14f0eb57c515a94f9f5a0ed8a13053d55f6aedf56f2a2d828add2ef3f79c698db714b",
    "win64.exe.zip": "266978b803f7532edc69bdd5d8c4fdced0ea97aef1224a8879616398a2559e135520e186add06b532aa92bdfeecf6ac024634024de4b3abd69f6c34e6d6d0563",
}


def download(work, suffix):
    filename = f"Godot_v{VERSION}_{suffix}"
    path = work / filename
    subprocess.run(["curl", "-fsSL", "--retry", "3", "-o", path, f"{BASE}/{filename}"], check=True)
    digest = hashlib.sha512()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    if digest.hexdigest() != SHA512[suffix]:
        raise ValueError(f"Checksum mismatch for {filename}")
    return path


def package(work, tag):
    mac = sys.platform == "darwin"
    preset = "Mac" if mac else "Windows"
    platform = "macOS-universal" if mac else "Windows11-x64"
    template = "macos.zip" if mac else "windows_release_x86_64.exe"
    if mac:
        subprocess.run(["ditto", "-x", "-k", download(work, "macos.universal.zip"), work], check=True)
        editor = work / "Godot.app/Contents/MacOS/Godot"
    else:
        with zipfile.ZipFile(download(work, "win64.exe.zip")) as archive:
            archive.extractall(work)
        editor = work / f"Godot_v{VERSION}_win64.exe"

    with zipfile.ZipFile(download(work, "export_templates.tpz")) as archive:
        archive.extract(f"templates/{template}", work)

    project = work / "project"
    project.mkdir()
    for pattern in ("*.gd", "*.gd.uid", "*.tscn", "*.mp3", "*.mp3.import", "tables.json", "project.godot"):
        for source in ROOT.glob(pattern):
            shutil.copy2(source, project)
    config = project / "project.godot"
    config.write_text(config.read_text().replace("[application]", f'[application]\nconfig/version="{tag[1:]}"'))
    presets = (ROOT / "export_presets.cfg").read_text()
    section = "[preset.0.options]" if mac else "[preset.1.options]"
    release = (work / "templates" / template).as_posix()
    if mac:
        # Universal export requires ASTC and the Mac template contains both builds.
        config.write_text(config.read_text().replace(
            "[rendering]", "[rendering]\ntextures/vram_compression/import_etc2_astc=true"
        ))
        presets = presets.replace("res://.build/templates/macos.zip", release)
        # Apple bundle versions are numeric. Keep the full prerelease in config/version.
        numeric = tag[1:].split("-", 1)[0]
        presets = presets.replace(
            section, f'{section}\napplication/short_version="{numeric}"\napplication/version="{numeric}"'
        )
    (project / "export_presets.cfg").write_text(
        presets.replace(section, f'{section}\ncustom_template/release="{release}"')
    )

    game = work / ("Heavy Ordnance.app" if mac else "Heavy Ordnance.exe")
    command = [editor, "--headless", "--path", project]
    subprocess.run(command + ["--import"], check=True, timeout=180)
    subprocess.run(command + ["--export-release", preset, game], check=True, timeout=300)
    output = work / f"HeavyOrdnance-{tag}-{platform}.zip"
    unpacked = work / "unpacked"
    if mac:
        subprocess.run(["ditto", "-c", "-k", "--keepParent", game, output], check=True)
        subprocess.run(["ditto", "-x", "-k", output, unpacked], check=True)
        app = unpacked / game.name
        subprocess.run(["codesign", "--verify", "--deep", "--strict", app], check=True)
        executable, = (app / "Contents/MacOS").iterdir()
        architectures = subprocess.check_output(["lipo", "-archs", executable], text=True).split()
        if not {"arm64", "x86_64"}.issubset(architectures):
            raise ValueError(f"Expected a universal app, found {architectures}")
    else:
        with zipfile.ZipFile(output, "w", zipfile.ZIP_DEFLATED) as archive:
            for file in (game, game.with_suffix(".pck")):
                archive.write(file, file.name)
        with zipfile.ZipFile(output) as archive:
            archive.extractall(unpacked)
        executable = unpacked / game.name

    subprocess.run([executable, "--headless", "--", "--suite"], cwd=unpacked, check=True, timeout=180)
    destination = ROOT / "dist"
    destination.mkdir(exist_ok=True)
    shutil.copyfile(output, destination / output.name)


if __name__ == "__main__":
    ref = os.environ["GITHUB_REF_NAME"]
    if not re.fullmatch(r"v[0-9]+\.[0-9]+\.[0-9]+(?:-[A-Za-z0-9]+(?:[.-][A-Za-z0-9]+)*)?", ref):
        sys.exit("Expected a version tag like v0.1.0-beta.1")
    if sys.platform not in ("darwin", "win32"):
        sys.exit("Run on macOS or Windows")
    with tempfile.TemporaryDirectory() as directory:
        package(Path(directory), ref)
