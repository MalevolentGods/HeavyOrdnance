# Heavy Ordnance

Heavy Ordnance is a tank artillery game for 2–10 combatants. Play against bots, share a keyboard with friends, or join an online room. Watch the wind, lob a shot over the terrain, and use your winnings to restock between rounds.

All game assets are original and were produced locally.

## Download and play

Open [Releases](https://github.com/MalevolentGods/HeavyOrdnance/releases) and expand **Assets** under the version you want. Choose the ZIP for your computer. The source code archives are for developers.

- **Windows 11 (x64)** — Extract the whole ZIP. Keep the `.exe` and `.pck` together and run **Heavy Ordnance.exe**. The executable is unsigned.
- **macOS (Apple Silicon or Intel)** — Extract the ZIP and open **Heavy Ordnance.app**. macOS may block the app because it lacks Developer ID signing and notarization.

To silence the title track, open **Game Settings** and set **Music** to **Off**. The game remembers your choice on this device. Battle sound effects have a separate control.

## Your first battle

1. Set one tank to **Human** and pick a bot opponent. Choose the terrain, number of rounds, and firing format under **Battle settings**.
2. To buy equipment before the first shot, open **Game Settings** and increase **Starting cash ($)**.
3. Choose **Start Local Battle**. If you visit the **Arms Dealer**, buy supplies and select **Ready for Battle**.
4. Check the wind and fire a ranging shot. If it falls short, try increasing power while keeping the same angle.

At the Arms Dealer, choose **Save campaign** to keep your local progress. There’s one save slot. Choose **Resume campaign** on the main menu to continue.

## Controls

| Action | Default controls |
| --- | --- |
| Aim | ← / → |
| Adjust power | ↑ / ↓ |
| Make fine adjustments | Hold Shift while using the arrows |
| Aim with the mouse | Drag on the battlefield |
| Fire | Space or Enter |
| Previous / next weapon | Q / E |
| Drive | Press F, move with ← / →, then press F to return to aiming. Requires fuel. |
| Repair | R uses a battery |
| Pause local play | Esc |

For simultaneous play on one keyboard, select **Assign keys** during setup to give each human player separate controls.

## Online play

Choose **Play Online** and enter the WebSocket address from your host, including the server path (for example, `wss://example.org/ws`). Create or join a room. Press **T** to chat during battle. No public server is configured.

## Contribute

Open `project.godot` in Godot 4.4.1 and press F5 to play. Before submitting a change, run `godot --headless --path . --suite` from the repository root. Describe what changed and what you tested, and include screenshots for visible changes.

See [AGENTS.md](AGENTS.md) for project structure, extended tests, builds, and release instructions.
