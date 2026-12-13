# Royal Ur · Studio playtest

**Start locally.** Extract `RoyalUr.rbxlx` from the [Studio ZIP](https://raw.githubusercontent.com/allianvicious/UrRoblox/refs/heads/cursor/ur-move-guidance-af01/RoyalUr-Studio.zip). In Roblox Studio on Windows or macOS, choose **File → Open from File** and select it. Use **Play**, not Run: the controls need a player. Open **Output** to check for errors. The place contains its scripts and models; the [full project](https://codeload.github.com/allianvicious/UrRoblox/zip/refs/heads/cursor/ur-move-guidance-af01) is only needed to rebuild.

## Your first turn
Get all seven pieces **OUT** first. The marks below each name fill as pieces arrive. Your lane is at the bottom on a wide screen and on the left on a tall phone. Ivory pieces have a round center; coral pieces have a diamond.

1. At a near **Training** table, hold E or tap the seat prompt. The opening roll-off is automatic. When **ROLL** lights up, tap it.
2. Tap a piece with a mint dot, or **IN** if marked to enter from reserve. Gold marks your selection. Tap again to cancel, or select a different marked piece.
3. Follow the prompt below the board. Tap **GO** to advance, **TAKE** to capture, or **OUT** to score. **Move** does the same thing. OUT is a target only when your selected piece reaches 15 exactly. For example, from 12 you need a 3.
4. Watch both sides hop along the route. On a capture the displaced piece flies back to its own **IN**. The gold line identifies who moved and whose piece went back. You can take your turn right away; the animation never pauses the clock.

## Playtest checklist
1. **Solo:** play the Oracle. Try the Device Emulator in both orientations, including a rotation mid-move. Check an extra roll, an automatic pass, both capture directions and the final exit. Tap quickly after a capture: the latest legal move should stay playable. **Leave** forfeits; stand up to leave a waiting seat.
2. **Duel:** choose **Test → Server & Clients** with two clients. Sit opposite each other at any of six Duel tables. Check both clients see the same rolls, captures, turns and scores. Try leaving mid-game, then rejoin. Waiting seats expire after two minutes; missing a 45-second action forfeits a match.
3. **Cup:** use three clients for byes, four for two simultaneous games. In the **server** Command Bar during a Studio test, run `workspace:SetAttribute("PreviewCup", true)` for departures every 20 seconds on any day. Stand on either gold platform under the far gate; step off to cancel. In production, groups of 2–4 leave every three minutes on Saturday and Sunday Pacific time. A lone player waits. Each group travels to its own court in the same server, not another Roblox place.
4. **Check rotation:** run `workspace:SetAttribute("PreviewWorld", 3)` in the Studio server, varying 1–7. Both preview switches are ignored outside Studio. Live worlds change at Pacific midnight. Stop the test to discard runtime edits.

**Scoring.** The [RoyalUr.net default rules](https://royalur.net/rules) use the modern seven-piece route. Roll four binary dice. A zero or blocked throw passes. Stars 4, 8 and 14 grant another roll; 8 is protected. Only 5–12 are shared. Reach 15 exactly with all seven. In a Cup, everyone plays each other once: win/draw/loss = 3/1/0 points, eight-minute cap per game then draw, byes score nothing, equal points share rank. Leaving withdraws you; unfinished and future opponents get walkovers while the draw continues. Standings are local to that Cup.

**Publish only after testing.** In Studio choose **File → Publish to Roblox**, create a new experience under the intended owner, and keep it private. In Creator Dashboard verify the audience/access setting and invite testers before opening access. Check the mobile and desktop builds in a private server. Complete Roblox's current publishing eligibility and content-maturity requirements before choosing Public. Nothing has been published.

**Verification boundary:** the place was generated, parsed back and checked against its source. Automated Luau simulations and a mock client/server flow passed. Studio was unavailable on the Linux build host; actual opening, visuals, seating physics, device input and live networking still need the checks above.
