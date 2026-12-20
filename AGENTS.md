# Repository Guidelines

## Project Structure

Open `project.godot` in Godot 4.4.1. The entry scene, `main.tscn`, uses `main.gd` for input, frame updates, and development checks. Follow the GDScript inheritance chain when deciding where to make a change.

- `menus.gd` builds menus, setup screens, and dealer controls.
- `display.gd` draws the battlefield, effects, and HUD.
- `campaign.gd` manages players, bot decisions, and networking.
- `world.gd` handles terrain and projectiles and loads equipment data from `tables.json`.

Consult `MECHANICS.md` and `mechanics.json` for reference. Packaged builds live in `Builds/`.

## Development and Builds

Run commands from the repository root. Use a Godot 4.4.1 executable on your PATH for `godot` commands. Override the Makefile's local engine path with `make check GODOT=/path/to/Godot` if needed.

- `godot --path .` launches the game locally.
- `mkdir -p .build && make check` imports resources, checks startup, runs the suite, and writes `.build/self-test.json` and `.build/title.png`. The final checks need a graphical session.
- `make mac` runs checks and exports the debug app using `.build/templates/macos.zip`. This targets the existing app in `Builds/`.
- `make windows` copies project files to the configured Zeus workspace over SSH, exports there, and tests the Windows executable.

## Coding Style

Use tabs for GDScript indentation and `snake_case` for files, functions, and variables. Match nearby type annotations and keep Godot callbacks such as `_physics_process` in the existing lifecycle. No formatter or linter is configured.

## Testing

Extend `verify_all()` in `main.gd` for mechanics regressions and `test_run()` for movement, firing, or HUD checks. Run `godot --headless --path . --suite` for focused checks or use `--stress` for bot matches. The online snapshot is synthetic. Verify live timing separately with two clients. No coverage threshold is configured.

## Commits and Pull Requests

Use short imperative subjects such as `Fix dealer ammo totals`. In reviews, describe the behavior change, link relevant issues, list checks run, and include screenshots for visible changes.

## Release builds

Push a new version tag on the commit containing the workflow to run `.github/workflows/beta.yml`. Use `vMAJOR.MINOR.PATCH` for stable releases. A hyphenated suffix creates a GitHub prerelease. Bare version numbers will not trigger the workflow.

```sh
git tag -a v0.1.0-beta.2 -m "Heavy Ordnance beta 2"
git push origin v0.1.0-beta.2
```

Check **Actions → Package and release**. The macOS and Windows jobs run `.github/package.py` with read-only repository access. The script checks SHA-512 hashes for the Godot 4.4.1 editor and templates, exports an isolated project, extracts each ZIP and runs the packaged game with `--suite`. Update the script's copy patterns when adding asset types or source directories.

To reproduce a package locally, run `GITHUB_REF_NAME=v0.1.0-beta.2 python3 .github/package.py` on macOS. In Windows PowerShell, set `$env:GITHUB_REF_NAME = 'v0.1.0-beta.2'` and run `python .github/package.py`. Find the ZIP in `dist/`.

- macOS packaging verifies the ad hoc signature and both arm64 and x86_64 slices. It does not sign with Developer ID or notarize the app.
- Windows packaging uses Windows Server 2025. Keep the unsigned EXE and PCK together. Check interactive play separately on Windows 11.

Only the release job gets `contents: write`. It runs after both builds pass, checks the two ZIPs and publishes them to the tag's GitHub Release. Check both downloads under **Releases → Assets**. Actions retains its own copies for 14 days. If publication fails, inspect the tag and any draft release before retrying. The workflow does not overwrite existing releases.

## Additional validation

Use `--self-test` and `--screenshot` with output filenames for interactive checks. Review the generated JSON and title image after `make check`. For online changes, use two clients against a compatible WebSocket server and check room creation, joining, chat, voting, equipment, battle timing and standings.
