# Marrow County field recordings

The four FieldBed files replace BedForest, BedNight, BedHouse and BedSurf. FieldCues holds HouseSettle, SignSwing and FreshAlert with a gap between each pair. Keep the offsets in sheets.json in seconds. The county walk preview is a mix of the same sounds and is excluded from the game.

Run `python3 tools/sounds.py --field` from marrow-county after replacing a recording. This selects only these five files for upload. Keep assets/sound/uploaded.json with the generated SoundBank.luau so later builds reuse the IDs. Ordinary bank generation also retains this mix. The existing recipes still control pitch, distance and captions.

Run `python3 tests/all.py build/x.rbxl --only '^mix small$'` on a fresh build to check the four looping players and all three playback regions.
