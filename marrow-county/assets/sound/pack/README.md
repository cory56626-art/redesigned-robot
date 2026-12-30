# The second pack

The owner had these made for the game and gave them to us as MP3s (1,253 takes of 298 sounds). Each was compared with the same sound as it is in version 108 and as it was up to version 101, and `../choice.json` says which one's used:

- `"pack"`: from here.
- `"county"`: version 102's, from `../county`.
- not in the list: as it was up to version 101 (`../bank.py`, `../beasts.txt`), which is the default.

How it was settled: two models that match sounds to descriptions (LAION's CLAP, one general and one smaller) scored every take of every set against what it's meant to be, without being told which set it was from. Then length, noise, how late it starts and how different the takes are from each other. A creature speaks with one voice, so its cries come from one set. Where the older one is a real recording, the new one had to be clearly better.

`../levels.json` is how loud each one was at first, and everything from here is brought to that level, so distances and warnings still mean the same.

To put a sound back or bring one in: change `../choice.json`. Only bringing one in from here needs the MP3s again (`python3 tools/pack_audio.py --from FOLDER`, then without `--from` to upload). Then `python3 tools/sounds.py`.
