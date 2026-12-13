# UrRoblox · Royal Ur at Ishtar Coliseum

Play the Royal Game of Ur in Roblox Studio. Practice against the Oracle, challenge another player at a Duel table, or join a weekend Cup.

## Download on Windows

**[Download the game for Roblox Studio (ZIP)](https://raw.githubusercontent.com/allianvicious/UrRoblox/refs/heads/cursor/royal-ur-game-b3ee/RoyalUr-Studio.zip)** · [Download the full project with source and tests (ZIP)](https://github.com/allianvicious/UrRoblox/archive/refs/heads/cursor/royal-ur-game-b3ee.zip)

Neither download requires a GitHub account. Roblox Studio may ask you to sign in to Roblox.

1. Download the Studio ZIP. In File Explorer, right-click it and choose **Extract All**.
2. Open [Roblox Studio](https://create.roblox.com/). Choose **File → Open from File** and select the extracted `RoyalUr.rbxlx`. If you downloaded the full project, the same file is in the top-level project folder.
3. Press **Play** (not **Run**). Walk up to a **Training** table and hold **E** to sit. After the opening roll-off, choose **ROLL** on your turn, select a glowing piece or **IN**, then the highlighted square.

The place includes the scripts and models. You don't need to build it, install plugins or publish it to Roblox. See the [Studio guide](studio.md) for scoring, multiplayer tests and preview controls.

## Rebuild and test

For development, extract the full project and install [Lune 0.11.2](https://github.com/lune-org/lune/releases/tag/v0.11.2) on your PATH. From the folder containing `build.luau`, run:

```sh
lune run test/logic.luau
lune run build.luau
lune run test/flow.luau
```

The build overwrites `RoyalUr.rbxlx`, then reloads it to check the scene and embedded scripts. Save any Studio edits separately first: they don't sync back into source. The flow test uses simulated input, signals, time and players. Test visuals, physics and networking in Studio.

- `scenery.luau` builds the environment and tables. `src/Worlds.luau` defines the seven palettes.
- `src/Rules.luau`, `src/Match.luau`, `src/Cup.luau` and `src/Clock.luau` handle the route, turns, Oracle, tournaments and Pacific calendar.
- `src/Host.luau` runs on the server. `src/Interface.luau` runs in StarterPlayerScripts. Only the rules module is shared.
