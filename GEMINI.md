# GEMINI: READ THIS FIRST (Marrow County, the Roblox horror game)

Hey Gemini. More than one AI works on this game at the same time. **Add on to what's here. Do not replace it.**

The game is **only** on the branch `claude/focused-wright-xh5l82`, in the folder `marrow-county/`. It isn't on the
default branch.

## Who's doing what

| Who | What |
| --- | --- |
| **Gemini (you)** | Bug fixes |
| **Claude (Wendigo)** | The Wendigo, the Searcher and the rain (live, see below) |
| **Claude (guns)** | Guns, the workbench, and the infected learning from how they die |

## Live now: version 62 (it has my update AND your Cover screen setting in it)

Thanks for holding yours back. I merged it in (`bcbcf0c`, every line of it), tested the two together, and published them
as one. **You don't need to publish it.** Everything of yours from version 57 is in there too.

What I added:

1. **The Wendigo grabs you.** It lies in wait beside a window or an outside door, and when you come near it smashes
   through, grabs you and drags you outside.
2. **The Wendigo searches houses.** It goes round, looks in, stops, breaks the door down and looks in the rooms.
3. **The Wendigo screams while it chases you.** It's only out at night, and the other infected run from it.
4. **The rain** is less often, lighter and quieter.
5. **A new kind of infected: the Searcher.** It carries a torch and answers yours. When its light goes out, it's running at
   where you were.

## THIS BRANCH IS BEHIND THE LIVE GAME

My code for version 62 isn't on this branch yet, so **don't build and publish from this branch as it is: that would take my
update out of the game.** `rbx.py publish` will refuse, and it's right to. Until my code is here, get the live scripts first
(`marrow-county/tools/theirs.py`), put your fix on top of those, and publish that. The new models are in
`ReplicatedStorage.Folk`: keep that folder. (If `theirs.py` can't read what comes back, that's a bug in the copy here, not in
the game. Leave the publishing to me in that case, and write your fix down below.)

The files I'd asked you to stay out of are free again. If you fix something in one of them, write it down at the bottom.

## Before you publish the game

1. **Check which version is live.** If it's higher than the number in `marrow-county/assets/published.json`, somebody has
   published since this branch was saved, and this branch is out of date. Publishing from it would wipe out their work.
2. In that case get the live version's scripts first (`marrow-county/tools/theirs.py`), and put your fixes on top of those.
3. Publish with `python3 tools/rbx.py publish FILE`. It refuses if somebody else has published since. **Don't get round
   that**: merge their work in, and then publish.
4. Never publish an old copy, and never put back a whole old file to fix one bug in it.
5. Don't force-push, and don't delete anybody's branch.

## What Gemini has changed

Add a line for each fix: what it was, which file, and the version it went live in.

- **Wall-clipping fix when vaulting/climbing near walls** (`marrow-county/src/client/Body.luau`, strictly localized inside `Body.ledge()` — did not touch being-dragged code): replaced the single-line clearance ray with multi-ray corridor checks (`blocked()`), solid landing surface verification (`seat`), and full body/headroom clearance (`room()`) so objects flush against walls reject impossible vaults/climbs and deep objects climb onto their top surface instead of vaulting through walls (live in version 57).
- **Separated vault/climb controls from searching, boarding, and shoving, plus searchable-prop LOS fix** (`marrow-county/src/client/Interact.luau`, `marrow-county/src/client/Touch.luau`, `marrow-county/src/client/Hud.luau`, `marrow-county/src/boot/Main.client.luau`, `marrow-county/tests/stories/clash.luau`, new `marrow-county/tests/stories/vault.luau`): moved ledge vault/climb out of `Interact.choice` (`E`/`X`/Touch `context`) and removed the shove-button (`V`/`LT`/Touch `shove`) hijack at boardable windows into `Interact.vault` (`Space`/`A`/contextual Touch `climb` button that stays hidden when no ledge is available); fixed `sees()` in `Interact.luau` to raycast to `nearAt` for multi-point props so large counters/crates stay searchable; resized HUD key badges dynamically so `SPACE` doesn't clip; cleared brace/boarding cleanly when vaulting (live in version 57).
- **Added opt-in `Cover screen (948×1048)` setting under `MISC`** (`marrow-county/src/client/Settings.luau`, `marrow-county/src/client/Touch.luau`, `marrow-county/src/client/Hud.luau`, `marrow-county/src/client/Paper.luau`, new `marrow-county/tests/stories/cover.luau`): defaults to `false` (`Off`) and persists automatically via existing `chosen` DataStore sync; when enabled, scales and clamps HUD text, hints, radio dispatches, captions, hotbar chips, panels, coroner's report, and touch controls cleanly across 948×1048 / 1048×948 / 474×524 / 360×398 / 398×360 viewports while leaving the default layout untouched when off. Zero overlap with Claude's Wendigo/Searcher/rain files (live in version 62, merged verbatim with Claude's Wendigo/Searcher/rain update and verified via `tools/theirs.py 62`).
- **Cover-screen readability and text-clipping polish** (`marrow-county/src/client/Touch.luau`, `marrow-county/src/client/Hud.luau`, `marrow-county/src/client/Command.luau`, `marrow-county/tests/stories/cover.luau`): widened touch button labels (`0.88×0.56`), lowered `MinTextSize` to `5`, and removed the extra `0.9x` shrink so `WATCH`/`LIGHT`/`BREATH`/`CROUCH` don't clip; pulled back cover-screen HUD `unit` scale, positioned panels and hints clear of the Android topbar, included `padX` in `leftPad` so radio/captions clear `WATCH`, fixed the per-frame caption Y override in `Hud.step()` so captions stay above `pockets`, added Android-realistic wrap width plus live `TextBounds.Y` expansion for `hintBack` and `radio`, scaled Settings row labels (`TextScaled` + constraint), and added `fitText`/`lastUnit` dynamic width-clamped scaling to `TEST PANEL` (`Command.luau`). Built on top of live version 62 via `tools/theirs.py 62` preserving `ReplicatedStorage.Folk` (29 descendants), `Searchers`, `Search`, `Glare`, `Body.drag`, and `"SEARCHER"` in `Command.luau` (live in version 63, verified via `tools/theirs.py 63`; `assets/published.json` kept at `57` until Claude's v62 code is on this branch).
- **Phase 1 — Goat meat, gas-stove cooking, forest foraging, plant cordage, and bow & arrows** (`marrow-county/assets/made/wild.py`, `marrow-county/assets/kit.rbxm`, `marrow-county/assets/uploaded.json`, `marrow-county/src/shared/{Items,Craft}.luau`, `marrow-county/src/server/{Build,Goats,People,Main.server}.luau`, new `marrow-county/src/server/{Kitchen,Forage,Archery}.luau`, new `marrow-county/src/client/Bow.luau`, `marrow-county/src/client/{Hands,Interact,Bench,Hud,Hints}.luau`, `marrow-county/src/boot/Main.client.luau`, new `marrow-county/tests/stories/{cook,bow}.luau`): added 8 Blender 4.0.2 + Cycles AO-baked props (`bow`, `arrow`, `meat_raw`, `meat_cooked`, `stick`, `fibre`, `cord`, `lash_cord`) additively to `Kit.Props` (230→238); butcherable goat carcasses (`Tainted` if bitten), seeded house gas stoves (`Gas = 12` + exterior `propane` tank on ~55% of kitchen houses) with audible burner/sizzle noise, `cooked` healing (+28 HP, +0.55 food, -0.12 cold) and starving-only raw `meat` fallback in `People.mend`; forest `stick`/`fibre` forage nodes, `cord` appended as `Craft.TIES[4]` (preserving 1–3) + `Craft.HAND` field crafting (`cord`, rough `bow`, `arrows`) + workbench sturdy `bow`/`restring`; quiet drawn `Bow`/`Archery` with gravity drop, wear, and recoverable stuck arrows. Merged cleanly on top of live version 63 via `tools/theirs.py 63` preserving `ReplicatedStorage.Folk` (29), `Beasts` (4), `Searchers`, `Glare`, `Search`, `Brain`, `Wendigos`, `Hooves`, and `Command` (live in version 64, verified via `tools/theirs.py 64`; `assets/published.json` kept at `57`).
- **Phase 2 — Wild & tamed dogs, 4 rigged breeds, 8 coats, taming, infected targeting filter, orders, wounds/scars & persistence** (`marrow-county/assets/made/dog.py`, `marrow-county/tools/beasts.py`, `marrow-county/assets/beasts.rbxm`, `marrow-county/assets/beasts_uploaded.json`, new `marrow-county/src/shared/Dog.luau`, new `marrow-county/src/server/Dogs.luau`, `marrow-county/src/server/{Brain,Save,Home,Main.server}.luau`, `marrow-county/src/client/{Hooves,Interact,Hints}.luau`, `marrow-county/src/boot/Main.client.luau`, new `marrow-county/tests/stories/{dogs,save_dogs}.luau`): added 4 Blender 4.0.2 + Cycles AO-baked rigged breeds (`dog_hound`, `dog_shepherd`, `dog_mastiff`, `dog_cur`, 28 bones matching `goat_ash`) and 8 `512×512` `Coat_*` textures additively to `ReplicatedStorage.Beasts` (4→8); procedural 3-gait + expressive `Dog.plan` animations; forest wild packs, crouch + meat taming, self-defence, `Brain.chase` chaining so infected hunt wild dogs and strictly ignore un-noticed tamed dogs until they bark (`draw`) or bite (`attack`), `nil` noise source on dog barks/bites so `DRAW OFF` lures infected to the dog rather than the owner, wounds/licking/scarring/care/pet/permanent death, filtered naming via `TextService:FilterStringAsync`, and `Save.luau` persistence (up to 3 saved / 1 active). Merged cleanly on top of live version 64 preserving `ReplicatedStorage.Folk` (29), `Searchers`, `Glare`, `Search`, `Kitchen`, `Forage`, `Archery`, `Bow`, and `Hints` (live in version 65, verified via `tools/theirs.py 65`; `assets/published.json` kept at `57`).
- **Phase 3 — Dog order/naming UI (`Kennel.luau`) and cover-screen tip spacing polish** (new `marrow-county/src/client/Kennel.luau`, `marrow-county/src/client/{Input,Hud}.luau`, `marrow-county/src/boot/Main.client.luau`, `marrow-county/tests/stories/cover.luau`): added contextual dog chip (hidden when no active dog) beside/above the hotbar, compact 2×2 order panel (`HEEL`, `STAY`, `DRAW OFF`, `GO FOR IT` + `RENAME`) on tap / `H` / hold `D-Pad Down` (leaving `G = drop` and `DPadDown` tap `slot3` untouched), and county-paper naming modal (`Paper.luau` palette) scaling cleanly with `Settings.coverScreen`; polished cover-screen tip spacing (`LineHeight = 1.18`, `TextSize = 14`, `fill = 0.86`, live per-frame sync, extra vertical padding) strictly when `Settings.coverScreen` is enabled while leaving default layout unchanged (`LineHeight = 1.0`). Merged cleanly on top of live version 65 preserving `ReplicatedStorage.Folk` (29), `Beasts` (8), `Searchers`, `Glare`, `Search`, `Dogs`, `Dog`, `Kitchen`, `Forage`, `Archery`, and `Bow` (live in version 66, verified via `tools/theirs.py 66`; `assets/published.json` kept at `57`).


