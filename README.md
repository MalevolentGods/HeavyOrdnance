# Heavy Ordnance

Heavy Ordnance is an artillery game for 2–10 combatants. Play against bots, share a keyboard with friends, or join an online room. Watch the wind, lob a shot over the terrain, and use your winnings to restock between rounds.

The Fantasy landscapes use original AI-generated artwork. Godot draws the siege engines, spells and destructible terrain during play.

## Download and play

Open [Releases](https://github.com/MalevolentGods/HeavyOrdnance/releases) and expand **Assets** under the version you want. Choose the ZIP for your computer. The source code archives are for developers.

- **Windows 11 (x64)** — Extract the whole ZIP. Keep the `.exe`, `.pck` and WebRTC `.dll` together and run **Heavy Ordnance.exe**. The executable is unsigned.
- **macOS (Apple Silicon or Intel)** — Extract the ZIP and open **Heavy Ordnance.app**. macOS may block the app because it lacks Developer ID signing and notarization.

To silence the title track, open **Game Settings** and set **Music** to **Off**. The game remembers your choice on this device. Battle sound effects have a separate control.

## Your first battle

1. Under **Battle settings**, choose **Modern** for tanks or **Fantasy** for magical siege engines. The era lasts for the entire campaign. Set one combatant to **Human** and pick a bot opponent. Choose the terrain, number of rounds, and firing format under **Battle settings**.
2. To buy equipment before the first shot, open **Game Settings** and increase **Starting cash ($)**.
3. Choose **Start Local Battle**. If you visit the **Arms Dealer** or **Arcane Merchant**, buy supplies and select **Ready for Battle**.
4. Check the wind and fire a ranging shot. If it falls short, try increasing power while keeping the same angle.

At either shop, choose **Save campaign** to keep your local progress. There’s one save slot. Choose **Resume campaign** on the main menu to continue. Saves from before the era update open in Modern.

## Your first Fantasy round

Try **Forked Flame** against a ridge. A low shot spills fire down the slope. A high arc splits into three flames at its peak. Use **Q** and **E** to cycle through the spellbook and **Space** to cast. Hover over the current spell to see what it does.

| Starter spell | Free casts per round | Use |
| --- | ---: | --- |
| Arcane Bolt | Unlimited | Aim a single explosive shot. |
| Forked Flame | 2 | Concentrate fire or split it across a wide area. |
| Stone Wall | 1 | Raise destructible cover between engines. |
| Mirror Ward | 1 | Spend an action to reflect one incoming projectile. |
| Frost Nova | 1 | Leave a cold cloud that slows passing shots from either side. |

The Kingdoms, the Arcane Realms and the Ashlands are chosen randomly each round. Scenery has no effect on physics. The foreground ridge blocks shots. Distant castles and floating islands do not.

The **Arcane Merchant** sells extra casts and equipment from eight schools. **Game Settings → Magic level** sets the highest tier available (0–4). All players keep the five starter spells. The shop displays purchased stock. In battle, your total includes free casts, which are spent first. Unused paid casts carry forward. Only paid stock can be sold or count toward Greedy wealth.

## Controls

| Action | Default controls |
| --- | --- |
| Aim | ← / → |
| Adjust power | ↑ / ↓ |
| Make fine adjustments | Hold Shift while using the arrows |
| Aim with the mouse | Drag on the battlefield |
| Fire | Space or Enter |
| Previous / next weapon or spell | Q / E |
| Drive | Press F, move with ← / →, then press F to return to aiming. Requires fuel in Modern or a Wind Charm in Fantasy. |
| Repair | R uses a battery or Life Crystal |
| Pause local play | Esc |

For simultaneous play on one keyboard, select **Assign keys** during setup to give each human player separate controls.

## Online play

**MG Connect** supports private games for up to eight people including the host and spectators. The host can fill out the battlefield with bots up to ten combatants. The host chooses the era in the lobby. Changing it clears all votes. All participants, including spectators, need the updated multiplayer protocol in both eras.

1. To host, sign in to MG Launcher and choose **Host online** on the Heavy Ordnance card. Choose **Copy invite** in the battle lobby and share the code privately.
2. To join, open the game directly and choose **Play Online**, or use **Join by invite** or **Play online** in MG Launcher. Paste the code and choose **Join by invite**. Guests do not need accounts.
3. The host can change rules, set teams and add bots. Everyone playing votes to start. Press **T** to chat during battle. People joining mid-campaign can watch and chat until the next match.

If you lose your connection, AI takes over your tank. Rejoin on the same device with the same invite within two minutes to reclaim it. Choosing **Leave match** gives up your seat immediately. If the host leaves or crashes, the session ends. Completed MG Connect scores have their own local leaderboard on each device.

For an existing WebSocket room choose **Play Online → Custom Server**, enter the full address from your host (for example, `wss://example.org/ws`) and create or join a room. Custom servers keep their own leaderboards and continue to use Modern.

## Contribute

Run `make webrtc` to install the checksum-verified Godot WebRTC 1.2.2 desktop extension. Open `project.godot` in Godot 4.4.1 and press F5 to play. Run `make check` for import, game tests and screenshots. Describe what changed and what you tested, and include screenshots for visible changes.

Run `MG_CONNECT_CHECKOUT=/path/to/mg-connect GODOT=/path/to/godot tests/mg_multiplayer.sh --headless` with Node and the service dependencies installed. The test runs a loopback service with a temporary account and exercises all three firing formats. Set `TEST_FULL=1` for eight clients and two bots. Set `TEST_RELAY=1` with `MG_TURN_URLS` and `MG_TURN_SECRET` for a disposable TURN server. The game and tests negotiate a multiplayer protocol version independently of the release tag.

Use `--fantasy` with `--stress` or `--self-test` to exercise the siege engines. The packaged `--suite` covers both eras. See [the era mechanics](MECHANICS.md#campaign-eras) for the catalog and simulation rules.

See [AGENTS.md](AGENTS.md) for project structure, extended tests, builds, and release instructions.
