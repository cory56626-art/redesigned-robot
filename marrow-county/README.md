# Marrow County

A first-person survival horror game for Roblox, for one to four people, on a phone, a keyboard or a controller.
Everything in the county listens. If you can hear it, so can they.

## What's here

- `src/shared` – rules both sides agree on: surfaces, how sound travels, the clock, the land, the walk
- `src/server` – raises the county, runs the infected, doors and boards, the night, players' health and bags
- `src/client` – the body, hands, ears, blood, on-screen display and the three sets of controls
- `src/boot` – starts the client and runs every part of it once a frame
- `assets` – scripts that make the models and sounds, and the finished model kit (`kit.rbxm`)
- `tools` – building the kit and sounds, publishing, and running scripts on Roblox's servers
- `tests` – a pretend engine that plays the game here, and scripts for Roblox's own servers

## Building

[Rojo](https://rojo.space) turns the folder into a place file:

```bash
rojo build default.project.json -o build/MarrowCounty.rbxl
```

`tools/rbx.py` puts it on Roblox. It needs an Open Cloud key in `ROBLOX_API_KEY` (or a proxy that adds one):

```bash
python3 tools/rbx.py publish build/MarrowCounty.rbxl
```

## Checking

All of these use [Lune](https://lune-org.github.io/docs), except the last, which runs on Roblox. Build
`build/x.rbxl` first.

```bash
rojo build default.project.json -o build/x.rbxl
```

The rules, in a few seconds:

```bash
lune run tests/rules.luau
```

The whole game, with somebody at the controls. Stories are in `tests/stories`: `walk`, `house`, `fight`, `night`,
`pad`, and `touch` (which wants `TOUCH=1`):

```bash
lune run tests/play.luau house
```

A plain body on real physics, in a private test server:

```bash
python3 tools/rbx.py live tests/cloud/body.luau
```

Everything the game asks of the engine, asked of the real one:

```bash
python3 tools/ask.py house fight
```

What the last play session wrote down (frame rate, faults, events; players are p1, p2 and never named):

```bash
python3 tools/rbx.py flights
```

## Where the material comes from

- Bodies: MakeHuman's core data and CC0 clothing packs, reshaped by `assets/people`
- Models and materials: [Poly Haven](https://polyhaven.com) and [ambientCG](https://ambientcg.com), both CC0
- Sound: made by `assets/sound`, plus Roblox's licensed Pro Sound Effects library
- Rain and thunder: recorded by the US National Park Service and in the public domain. Credit: NPS.
  [Rain](https://www.nps.gov/nps-audiovideo/legacy/mp3/nri/avElement/nri-RainDEPO.mp3),
  [thunder](https://www.nps.gov/nps-audiovideo/legacy/mp3/nri/avElement/nri-Thunder.mp3) and
  [thunder at Yellowstone](https://www.nps.gov/nps-audiovideo/legacy/mp3/imr/avElement/yell-Thunderandbirds140704.mp3),
  kept in `$MARROW_SRC/nps` when `assets/sound/make.py` needs them
