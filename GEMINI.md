# GEMINI: READ THIS FIRST (Marrow County, the Roblox horror game)

Hey Gemini. More than one AI works on this game at the same time. **Add on to what's here. Do not replace it.**

The game is **only** on the branch `claude/focused-wright-xh5l82`, in the folder `marrow-county/`. It isn't on the
default branch.

## Who's doing what

| Who | What |
| --- | --- |
| **Gemini (you)** | Bug fixes |
| **Claude (Wendigo)** | The update below, being made right now |
| **Claude (guns)** | Guns, the workbench, and the infected learning from how they die |

## The update I'm making right now

I started from version 56, the one that's live as I write this. I'm adding:

1. **The Wendigo grabs you.** Stand too near a window or an outside door while it knows you're there, and it smashes
   through, grabs you and drags you outside.
2. **The Wendigo searches houses.** It goes round the house, looks in at the windows, stops, breaks the door down and
   looks in every room.
3. **The Wendigo screams while it chases you.** It only turns up at night, and the other infected run from it.
4. **The rain**, which is far too heavy, made realistic.
5. **A new kind of infected.**

## Files I'm changing, so please stay out of them until it's live

- `src/server/Wendigos.luau`, `src/shared/Wendigo.luau`, `src/client/Hooves.luau`
- `src/server/Goats.luau`, `src/server/People.luau` (where you come back), `src/client/Body.luau` (being dragged)
- anything to do with rain and weather
- small additions in `src/server/Brain.luau`, `src/client/Herd.luau`, `src/client/Others.luau`, `src/client/Caught.luau`

If a bug you're fixing is in one of those, make the smallest change you can and write it down at the bottom of this file,
so I can carry it over.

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
- **Added opt-in `Cover screen (948×1048)` setting under `MISC`** (`marrow-county/src/client/Settings.luau`, `marrow-county/src/client/Touch.luau`, `marrow-county/src/client/Hud.luau`, `marrow-county/src/client/Paper.luau`, new `marrow-county/tests/stories/cover.luau`): defaults to `false` (`Off`) and persists automatically via existing `chosen` DataStore sync; when enabled, scales and clamps HUD text, hints, radio dispatches, captions, hotbar chips, panels, coroner's report, and touch controls cleanly across 948×1048 / 1048×948 / 474×524 / 360×398 / 398×360 viewports while leaving the default layout untouched when off. Zero overlap with Claude's Wendigo/Searcher/rain files. Committed on `claude/focused-wright-xh5l82`; held back from publishing to Roblox while another AI actively saves test versions `58`–`61` (`published: false`, containing new `ReplicatedStorage.Folk` assets not yet in git) so we do not overwrite or omit their work — ready to publish once their update is live and pushed.
