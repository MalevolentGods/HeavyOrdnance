This build contains the original game's own files, for the private use of the person who owns the game, on their own computer. It must not be shared or published.

# Heavy Ordnance

Start Local Battle to play. Set Starting cash under Game Settings for a first-round shopping trip. Save between rounds at the dealer. The online client connects to your existing game server at its WebSocket address.

## Development builds

The Builds folder contains the locally packaged Mac application and the Windows archive from Zeus. Keep both extracted Windows files together. The project uses Godot 4.4.1. The Mac development package uses the official universal debug template with the project files packed locally by .work/package_mac.py and an ad hoc signature. The editor project passed Craft Anything's Mac checks. Launch of that standalone package is unverified.

Use make mac for a local editor export and make windows for the configured Zeus workspace. The Windows target uses the matching Godot editor and debug template already staged on Zeus. The Windows archive here was collected separately after testing.

## Private beta packaging

Only use hosted builds if you have permission to upload these files to GitHub and its runners. The workflow skips public repositories. Anyone with repository read access can download the artifacts. Keep access owner-only under the current usage restrictions.

Once the workflow and source are committed and pushed to a private remote, tag the commit to build.

```sh
git tag -a v0.1.0-beta.1 -m "Heavy Ordnance beta 1"
git push origin v0.1.0-beta.1
```

Use tags like `v0.1.0-beta.2` or `v1.0.0`. Open **Actions → Package beta → run summary** and confirm both jobs passed. Each job verifies the Godot 4.4.1 editor and templates, exports a release build, extracts its ZIP and runs `--suite`. Successful jobs upload individual ZIPs for 14 days. No GitHub Release is published.

- **Windows 11 x64** — Extract the unsigned EXE and PCK together. CI uses Windows Server 2025. Check interactive play on Windows 11 before release.
- **macOS universal** — The workflow verifies the ad hoc signature and checks for Intel and Apple Silicon slices. The app lacks Developer ID signing and notarization, so Gatekeeper may block launch.

To reproduce locally, run `GITHUB_REF_NAME=v0.1.0-beta.1 python3 .github/package.py` on macOS. On Windows PowerShell, set `$env:GITHUB_REF_NAME = 'v0.1.0-beta.1'` first, then run `python .github/package.py`. Outputs go to `dist/`. Update the file patterns in the script when adding new asset types or source directories.

## Playing

Aim with left and right. Adjust power with up and down. Hold Shift for precision or drag on the landscape. Press Space or Return to shoot, Q and E to switch weapons, F to drive with the arrow keys, R to repair and Escape to pause. Simultaneous players can assign their own controls in setup. The dealer offers one saved campaign at a time.

Online play requires the existing server. Enter its ws:// or wss:// address including /ws. No public server is configured. Room creation, joining, chat, voting, equipment and battle updates use the original message format. A synthetic match update was tested. Two connected clients and live server timing have not been checked. Online standings are fetched on connection.

## Checks

The development switches --self-test and --screenshot each take an output filename. The --suite switch exercises equipment purchases, weapon resolution and a synthetic online snapshot. The --stress switch plays bot matches through the firing formats. The checks do not establish exact parity. The game uses Godot randomness, a simplified trajectory search, immediate network updates, synthesized sound and side projections of the supplied meshes.
