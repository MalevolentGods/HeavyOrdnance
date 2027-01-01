# Heavy Ordnance

Heavy Ordnance is an artillery game for 2–10 combatants. Play against bots, share a keyboard with friends, or join an online room. Watch the wind, lob a shot over the terrain, and use your winnings to restock between rounds.

The Fantasy landscapes use original AI-generated artwork. Godot draws the siege engines, spells and destructible terrain during play.

## Download and play

Open [Releases](https://github.com/MalevolentGods/HeavyOrdnance/releases) and expand **Assets** under the version you want. Choose the ZIP for your computer. The source code archives are for developers.

- **Windows 11 (x64)** — Extract the whole ZIP. Keep the `.exe`, `.pck` and WebRTC `.dll` together and run **Heavy Ordnance.exe**. The executable is unsigned.
- **macOS (Apple Silicon or Intel)** — Extract the ZIP and open **Heavy Ordnance.app**. macOS may block the app because it lacks Developer ID signing and notarization.

To silence the title track, open **Settings → Music & chatter** and turn off **Menu music**. The game remembers your choice on this device. Battle sounds are unaffected.

## Your first battle

Choose **Quick Play** to jump straight into five rounds of Modern artillery against three bots (Easy, Medium and Hard). You take turns on random terrain and start with no cash. Quick Play keeps your custom setup and saved campaign intact. Use the mouse or the arrow keys and Enter to choose a main menu item.

For a custom match, open **Custom Game**.

1. Under **Players**, choose 2–10 human players or bots. Click a name to edit it or a unit to change its color. Choosing an occupied color swaps the two units’ colors.
2. Under **Battle Rules**, choose **Modern** for tanks or **Fantasy** for magical siege engines. The era lasts for the entire campaign. Set the rounds, firing mode and terrain. If you enable teams, assign players to at least two teams using the letters beside their names.
3. To buy equipment before the first shot, open **Advanced settings → Arms & economy** (or **Magic & economy** in Fantasy) and increase **Starting cash**.
4. Choose **Start Battle**. If you visit the **Arms Dealer** or **Arcane Merchant**, buy supplies and select **Ready for Battle**.
5. Check the wind and fire a ranging shot. If it falls short, try increasing power while keeping the same angle.

## Shopping between rounds

Use **All equipment** or **All schools** to filter the catalog. Select an item to see what it does. **Pack** shows how many units you get for the listed price. **Buy** and **Sell** trade one whole pack at a time. Selling returns 80% of the current price, rounded down.

Buy **Auto Defense** or **Ward Ritual** to choose a starting shield and set up fall protection before battle. The price covers the remaining rounds. Choose **Ready for Battle** when you’re finished shopping. In a shared local game, the next commander shops before the round starts.

At either shop, choose **Save campaign** to keep your local progress. There’s one save slot. Choose **Continue** on the main menu to return to the shop before the indicated round. Saves from before the era update open in Modern.

## Advanced settings

Use **Settings** on the main menu or **Advanced settings** in Custom Game. Both edit the same local rules. Quick Play uses its own preset. Choose **Done** to return to the previous screen.

- Click a number to type an exact amount, or use the minus and plus buttons. Press Enter to finish editing.
- **Reset section** restores only the current category after confirmation.
- In an MG Connect lobby, the host can set a **Turn timer** under **Match**. Room rules stay separate from local rules.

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

The **Arcane Merchant** sells extra casts and equipment from eight schools. **Advanced settings → Magic & economy → Magic level** sets the highest tier available (0–4). All players keep the five starter spells. The shop displays purchased stock. In battle, your total includes free casts, which are spent first. Unused paid casts carry forward. Only paid stock can be sold or count toward Greedy wealth.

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
| Open room chat online | T, then Enter to send |
| Pause local play or open the online menu | Esc |

Select the weapon or spell name to see your loadout. **Equipment** lets you repair or toggle fall protection. Choose **All equipment** for shields, targeting and other settings. **Standings** shows each commander’s health and score. The firing controls move up when they would cover a tank on low ground.

In **All equipment**, choose a shield and confirm to replace the current one. Each replacement uses one spare. Set **Deploy at** to the minimum fall damage that should trigger your parachute or Featherfall. Hold a minus or plus button to change the threshold faster. Repairs and energy shots draw from the same supply of batteries or Life Crystals.

Select **Guidance** to choose how your next compatible shot will travel, then choose **Target** if needed. In simultaneous play, configure shields at the shop using Auto Defense or Ward Ritual. Guidance and contact triggers are unavailable in that mode.

Online matches continue while menus are open. Equipment closes when your turn ends. Press Esc to close a panel or leave drive mode.

For shared-keyboard play, set **Firing mode** to **Simultaneous** in Custom Game and select **Assign keys**. Choose a control in a human player's row and press its new key. If another control uses that key, the two swap. Press Esc to cancel a change or select **Done** to return to setup.

## Round results

The flag shows who survived the round. The highlighted rows show who leads the campaign. Select **Ranked by score** or **Ranked by worth** to see how ties are decided. Team totals appear below the standings.

In local play, choose **Arms Dealer** or **Arcane Merchant** to prepare for the next round. After the last round, **Play Again** starts a new campaign with the same roster. Online games advance automatically between rounds. MG Connect players can return to the lobby after the campaign.

## Leaderboards

Select **Local**, **MG Connect** or **Custom Server** to see the top ten scores. Use ↑ and ↓ to switch boards. **How scores work** explains ties. Esc closes the explanation or returns to the main menu.

Local and MG Connect records are saved separately on this device. The Custom Server board shows the rankings received when you connected during this session.

## Online play

**MG Connect** supports private games for up to eight people including the host and spectators. The host can fill out the battlefield with bots up to ten combatants. The host chooses the era in the lobby. Changing it clears all votes. All participants, including spectators, need the updated multiplayer protocol in both eras.

1. To host, sign in to MG Launcher and choose **Host online** on the Heavy Ordnance card. Choose **Copy invite** in the battle lobby and share the code privately.
2. To join, open the game directly and choose **Multiplayer**, or use **Join by invite** or **Play online** in MG Launcher. Use **Paste** or enter the code, then choose **Join Match** or press Enter. Guests do not need accounts.
3. In **Battle Lobby**, the host can choose the era, use **Settings** to change rules, assign teams and select **Add bot**. At least two combatants are required.
4. Choose **Vote to start** when ready. Only human players vote. Choose **Withdraw vote** to change your mind before the match starts. Use **Room Chat** to send a message with Enter or the send button. Press **T** to chat during battle. People joining mid-campaign can watch and chat until the next match.

If you lose your connection, AI takes over your tank. Enter the same invite on the same device and choose **Rejoin Match** within two minutes to reclaim it. Choosing **Leave match** gives up your seat immediately. If the host leaves or crashes, the session ends. Completed MG Connect scores have their own local leaderboard on each device.

For an existing WebSocket room choose **Multiplayer → Custom Server**, enter the full address from your host (for example, `wss://example.org/ws`) and connect. Choose **Join** beside a room, enter a four-letter code, or name your own room and select **Create Room**. Choose **Watch** to spectate when a battle is underway or all playing seats are taken. **Server settings** lets you change your commander name or address and reconnect. Custom servers keep their own leaderboards and use Modern.

## Contribute

Run `make webrtc` to install the checksum-verified Godot WebRTC 1.2.2 desktop extension. Open `project.godot` in Godot 4.4.1 and press F5 to play. Run `make check` for import, game tests and screenshots. Describe what changed and what you tested, and include screenshots for visible changes.

Run `MG_CONNECT_CHECKOUT=/path/to/mg-connect GODOT=/path/to/godot tests/mg_multiplayer.sh --headless` with Node and the service dependencies installed. The test runs a loopback service with a temporary account and exercises all three firing formats. Set `TEST_FULL=1` for eight clients and two bots. Set `TEST_RELAY=1` with `MG_TURN_URLS` and `MG_TURN_SECRET` for a disposable TURN server. The game and tests negotiate a multiplayer protocol version independently of the release tag.

Use `--fantasy` with `--stress` or `--self-test` to exercise the siege engines. The packaged `--suite` covers both eras. See [the era mechanics](MECHANICS.md#campaign-eras) for the catalog and simulation rules.

See [AGENTS.md](AGENTS.md) for project structure, extended tests, builds, and release instructions.
