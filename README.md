# Summoner Realms

A polished, original **2D sandbox-survival vertical slice** that runs entirely in
the browser — inspired by the genre of games like Terraria, but built from scratch
with original art, names, weapons, enemies, bosses, and mechanics. No external
game assets, sprites, music, or designs are used or copied.

Explore a procedurally generated world of layered biomes, winding wall-backed
caves and flowing water; mine, build and sculpt terrain; fish, farm wildlife and
craft progressively stronger gear across four combat classes; summon minions and
survive the pre-Hardmode realm — solo or in **real peer-to-peer co-op** that works
between PC and mobile.

![vertical slice](https://img.shields.io/badge/status-playable%20demo-7ee0c0)
![version](https://img.shields.io/badge/version-4.1%20Quality%20of%20Realms-c58bff)

## What's new in 4.1 — Quality of Realms

- **Caves rebuilt.** Horizontally elongated, domain-warped noise with per-depth
  profiles, momentum tunnels, chamber clusters, sinkhole entrances and a
  connectivity pass — so the underground reads as a connected system instead of
  a field of bubbles. 100% of underground air is reachable from the surface.
- **Flowing water**, and **fishing** with bug bait, loot tables and crates.
- **Wildlife** — livestock, small game, and catchable bugs that double as bait.
- **Wind weather** that sways foliage and nudges you along the surface.
- **Characters** split out of worlds, Terraria-style, with 22 achievements.
- **Armour is visible on your character**, over a real animation system.
- **A minimap**, **in-game zoom**, a **transparent pause**, and **hammers** that
  sculpt blocks into half-blocks and walkable slopes.
- Four bugs that blocked play: you couldn't place most blocks, swords hit
  through rock, felling a tree stripped its neighbour, and dropped items flew
  straight back into your bag. See `CLAUDE_NOTES.md` for the details.

---

## Quick start (play locally)

It's a static site (HTML5 Canvas + ES modules) — no build step. You just need to
serve the folder over HTTP (ES modules don't load from `file://`):

```bash
# from the repo root
python3 -m http.server 8000
# then open http://localhost:8000
```

Any static server works (`npx http-server`, `php -S`, VS Code Live Server, …).

### Play online (GitHub Pages)

The included workflow (`.github/workflows/pages.yml`) publishes the repo root to
GitHub Pages automatically on push. Enable **Settings → Pages → Build and
deployment → GitHub Actions**, and your live URL will appear after the first run.

---

## How to play

Click **New World**, pick a seed (or leave it blank for random), and start
gathering. Your goal: gather first-world materials, climb the eight pre-Hardmode
ore tiers, survive hostile wildlife, and build a safe realm.

**First-world path**

1. Chop **Oakenwood**, gather **Plant Fiber**, and mine **Stone**. Place a
   **Crafting Bench** (it's in your bag) to unlock recipes.
2. Craft a **Smeltery**, mine **Stoneiron**, and smelt it into bars. Build a
   **Forge**, then make the next pickaxe before hunting the next tier.
3. Explore the biomes and caves: Amber in forests/deserts, Tide by underground
   lakes, Verdant in the Jungle, Storm in sky islands, Shadowglass in corruption,
   and Starsteel at the deepest boundary.

At the end of the pre-Hardmode climb, forge a **Mech Beacon** (5 Starsteel Bars,
4 Storm Bars, and 6 Ember Dust) and use it on the surface to summon **The
Mech**. It is the realm's first boss: dodge the five-second homing missiles,
its crushing super-jump, and the two-handed Plasma Ray. Defeating it grants a
Mech Core and marks the realm Hardmode-ready. Blocks and placeable terrain
materials remain available for construction.

Progress autosaves every 30 seconds and whenever you open a menu.

---

## Controls

Switch between **PC** and **Mobile** controls with the monitor and phone icons
beside your summoner on the main menu (auto-detected). The picture button
switches between the moonlit castle and the animated valley. In the valley,
use the clock to skip to the next time of day.

### PC (keyboard + mouse)

| Action | Key / Button |
| --- | --- |
| Move | `A` / `D` or arrow keys |
| Jump (double-jump with Cloudstep Charm) | `W` / `Space` |
| Use selected item (attack / cast / summon / **place** / mine-with-pickaxe) | **Left mouse** |
| Mine targeted tile with your best pickaxe | **Right mouse** |
| Select hotbar slot | `1`–`0` or scroll wheel |
| Inventory & crafting | `E` |
| Use potion | `Q` |
| Talk to the Guide | `F` |
| **Smart Cursor** (auto-target the best tile) | hold `Ctrl`, or set to Always in Settings |
| Zoom in / out | `+` / `-`, or `Ctrl` + scroll wheel |
| Map (corner → panel → fullscreen) | `M`, or click the map |
| Drop one / a stack / an exact amount | right-click / `Shift`+right-click / `Ctrl`+right-click a bag slot |
| Pause / back | `Esc` |
| Chat (multiplayer) | `Enter` |
| Demo Commands | `/` (also in the pause menu) |

### Mobile (touch)

Two virtual joysticks — **left = move, right = aim** — plus on-screen buttons for
**Jump, Use, Mine, Place, Bag (inventory), Item (potion)**, a **◎ Smart Cursor**
toggle, a **🗺 map** button, a contextual **Talk** button near the Guide, and the
menu. Pinch anywhere to zoom the view; the minimap has its own drag-to-pan and
pinch-to-zoom. The whole UI is responsive and safe-area aware for phones and
iPads.

**Smart Cursor** matters most here: aiming one specific tile with a thumbstick is
impractical, so the game picks the most useful tile in the direction you point —
the nearest block worth mining, the next legal spot to build, or a dark wall that
wants a torch. It's on by default on touch.

### Playing with the inventory — or the pause menu — open

The world keeps running while your bag is open and you can still move, jump and
use items, the way Terraria does. The panel is anchored in the corner rather than
covering the screen, so the rest of the view stays visible and clickable.

As of 4.1 the **pause menu works the same way**: it is a translucent side panel
offset from your character, and the world keeps simulating behind it — so you can
read it, save, or check achievements without losing sight of what you were doing.
Enemies stay live while it is open.

---

## Multiplayer (real online co-op)

Open **Multiplayer** from the main menu:

- **Create Server** — you become the host (the host simulates the authoritative
  world). You get a **room code** and a shareable **invite link** (`?room=CODE`).
- **Join Server** — enter a room code, or just open someone's invite link.

Player movement, mining, building, combat, health, enemies, minions, items, and
world changes are synchronized. You get player names, colors, a live player list,
chat, a connection indicator, and a **Leave Server** button.
No bots, no duplicated characters. Single-player runs fully offline.

> Multiplayer runs through a small **Node.js + Socket.IO** backend (in
> [`server/`](server/)) hosted on **[Render](https://render.com)**, over HTTPS +
> WebSockets. The game is still **host-authoritative** — the backend only manages
> rooms and relays the game's messages between the host and joined clients, so all
> gameplay/saves/inventory logic is unchanged. Cross-platform PC ↔ mobile works
> because both platforms feed the exact same normalized input into the netcode.

### Backend setup (Render)

1. Deploy the [`server/`](server/) folder to Render as a **Node Web Service**
   (Root Directory `server`, Build `npm install`, Start `npm start`). Full steps
   are in [`server/README.md`](server/README.md).
2. Paste the URL Render gives you into `index.html`:

   ```html
   <script>
     window.SUMMONER_SERVER_URL = 'https://your-service.onrender.com';
   </script>
   ```

   (Or test without editing files by adding
   `?server=https://your-service.onrender.com` to the game link.)

Run it locally with `cd server && npm install && npm start`
(health check at <http://localhost:10000/health>), then load the game with
`?server=http://localhost:10000`.

---

## Saving

Progress is saved to `localStorage` (multiple named world slots). Saved data
includes the **world seed**, all **mined/placed blocks** (stored as diffs),
**inventory / equipment / hotbar**, **health**, **position**, **defeated bosses**,
**unlocked recipes**, and **time of day**.

- **New World**, **Load World**, **Save Game**, **Delete Save** (with a
  confirmation), and **Reset World** are all available.
- **Autosave** runs every 30 seconds and when you open a menu.
- A live indicator shows **Saving… / Saved / Unsaved Changes**.

---

## Demo Commands (testing panel)

Open the pause menu → **Demo Commands** (or press `/`). A console with
autocomplete and a full command list — you never need these for normal play, but
they make testing fast:

```
/help                 show all commands
/give [item] [amount] give an item        /giveall   give all demo items
/spawn [enemy]        spawn an enemy
/killall              defeat nearby enemies
/resetcombat          clear projectiles/particles & combat state
/resetworldstate      clear enemies & projectiles (keep terrain)
/heal                 restore health       /mana      restore Aether
/fly                  toggle flight        /godmode   toggle invincibility
/time day|night       set time of day      /teleport [biome]  forest|jungle|underground|corrupt
/clearinventory       clear inventory      /save      manually save
/resetdemo            reset the demo world

# 4.1
/spawnfauna [animal]  spawn wildlife (cow, rabbit, firefly, glowmoth, …)
/water [radius]       pour water above you (exercises the flow simulation)
/dryup [radius]       remove water around you
/wind [-1..1]         force the wind, or blank to re-roll it
/achievements         show achievement progress
/unlockall            unlock every achievement
```

Item and enemy names are matched loosely — `/give plantfiber`, `/give plant fiber`
and `/give fiber` all work, and `/spawn slime` maps to the Slugling. Every command
prints a success or error message, and names autocomplete (Tab) as you type.

---

## Claude's Notes (dev annotations)

The main menu and pause menu have a **Claude's Notes** button (and there's a
`CLAUDE_NOTES.md` in the repo root). It's a developer commentary written to sit
beside the QA/stress-test review: for each reported issue it says whether it was a
real bug (and how it was fixed), a misunderstanding, or intended behaviour, plus a
crib sheet for driving the game via `window.__game` and the console — so a
reviewer can test the right things the right way.

---

## Content

- **Six surface biomes** in seeded bands with blended seams — Sunken Dunes,
  Verdant Reach, Verdant Jungle, Frostpine Hollow, Snowy Taiga, and Corrupted
  Lands — over a layered underground of dirt, stone and deepstone.
- **Background walls** behind every naturally-solid tile. Carving a cave leaves
  the wall, and walls block daylight, which is what makes the underground read as
  underground.
- Starter weapons plus thirteen ore-forged class weapons — including three new
  melee, three new mage, and three new summoner weapons — with eight ore-specific
  pickaxes. Summoner minions use line-of-sight targeting and do not fire through
  solid blocks.
- **6 throwables:** Blast Bomb, Dynamite, Cling Charge, Ember Flask, Iron
  Shuriken, Balanced Knife. They arc, bounce off terrain, and the explosive ones
  destroy tiles and walls (and you, if you're standing too close).
- **5 minion types** and **10 enemy types** with health bars and telegraphed
  attacks. Boss progression is intentionally disabled in this reset.
- **Vesper Thane, the Guide** — an NPC who spawns with your world and will
  explain any item you're carrying, including where it comes from.
- Eight pre-Hardmode ores and bars, eight mining picks, thirteen ore weapons,
  starter armor, accessories, potions, materials, and a Forge, plus day/night cycling
  with biome/time-based enemy spawns.
- **Optional soundtrack:** drop audio files into `assets/music/` and they play,
  crossfading by biome, depth, time of day and boss fight. See that folder's
  README for the filenames.
- All art is generated procedurally at runtime (no image files) — original by
  design.

---

## Project structure

```
index.html            markup + all UI overlays
css/styles.css        theme + responsive/mobile layout
vendor/socket.io.min.js  vendored Socket.IO client (CDN fallback)
server/               Node.js + Socket.IO multiplayer backend (deploy on Render)
js/
  config.js  utils.js
  engine/    loop, camera, input (PC + mobile), renderer
  art/       procedural sprite generation
  world/     tiles, walls, biomes, seeded worldgen, runtime world + lighting
  data/      items, recipes, enemies, minions, bosses, guide dialogue (pure data)
  entities/  player, enemy, minion, boss, npc, projectile, thrown item,
             dropped item, physics
  systems/   combat, ai, explosions, smart cursor, inventory, crafting,
             progression, spawner, day/night
  ui/        HUD, menus, NPC dialogue, controls-mode
  net/       protocol, Socket.IO transport, host-authoritative sync
  commands.js  save.js  main.js (orchestrator + game loop)
tools/
  worldgen-check.mjs   headless world generation test (no dependencies)
  stamp-build.mjs      cache-bust stamper driven by config.js BUILD
assets/
  art/       original Moonkeep title illustration (generated for this game)
  fonts/     Cinzel Bold, distributed under the SIL Open Font License (see OFL.txt)
  audio/     sound effects
  music/     optional soundtrack — drop files here (see its README)
```

### Checks

```bash
npm run check            # worldgen invariants + build stamps
npm run check:worldgen   # generator invariants across many seeds
npm run check:build      # every module stamped with the current BUILD

npm run serve            # static server on :8899 (needed by the smoke test)
npm run check:smoke      # boots the real game in a headless browser
```

`tools/worldgen-check.mjs` runs in plain node with no dependencies, because
worldgen and everything it imports are DOM-free. It asserts spawn safety,
walkable slopes, biome contiguity, wall coverage, valid ore placement, and that no tree
is left disconnected from the ground — plus, since 4.1, the cave-shape
properties the generator is responsible for: no isolated pockets, horizontal
elongation, surface reachability, an increasing depth profile, and that water is
never inside rock or unsupported.

`tools/smoke-test.mjs` boots the game in Playwright and drives each system
through the **actual input path** — the mouse position and the primary button —
rather than by calling internals. That distinction matters: the bugs 4.1 fixed
lived in the dispatch between an input and an action, so a test that called the
action directly would have passed against the broken build.

---

## Tech notes

- Pure vanilla JS + Canvas 2D, ES modules, ~zero front-end dependencies
  (Socket.IO client only, for multiplayer).
- Fixed-timestep simulation with viewport-culled rendering and a smooth lightmap.
- Host-authoritative netcode: world/enemies/drops on the host; each client
  owns its inventory and reports actions. Normalized input makes PC ↔ mobile
  interoperate directly.
- `window.__game` is exposed as a test hook.
- There is no bundler, so ES modules are cache-busted by a `?v=` stamp applied to
  every relative import from the single `BUILD` constant in `js/config.js`. Bump
  it and run `node tools/stamp-build.mjs` before a release, so a deploy can never
  serve a half-updated module graph.

Have fun, summoner. ✦
