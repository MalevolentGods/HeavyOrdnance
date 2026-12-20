# Repository Guidelines

Keep this project private. As explained in `README.md`, the repository contains original game files for the owner's personal use. Do not publish or distribute the source, assets, or builds.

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

The repository has no commit history yet. Use short imperative subjects such as `Fix dealer ammo totals`. In private reviews, describe the behavior change, link relevant issues, list checks run, and include screenshots for visible changes.
