# County recordings

The MP3 pack supplied 1,233 takes for 297 sound names. Four ambience tracks and three effects match the previous field pack and keep their original, approved audio. The other 1,226 takes are stored here as 34 mono Vorbis files at 44.1 kHz. Each named effect in sheets.json uses the supplied index order and playback regions in seconds. Keep the gaps between takes.

Run `python3 tools/county_audio.py` only after changing these assets. It uploads changed recordings to the experience owner and writes ids.json. Confirm moderation and playback access before using new IDs. Run `python3 tools/sounds.py` to regenerate the shared bank. The generator retains cue names, captions, spatial range, priority and main layer controls. A complete recording replaces the old layered sounds. Cues outside this pack, including BarkGrip, keep their own definitions.

MCLodger also carries several environmental effects. Ear preloads it on join and uses the old recipes in SoundBank.fallback until the fetch succeeds. A failed fetch leaves all 19 older cues available for that session.

Since version 109 none of these is in the game: the owner asked for them to be replaced (`../choice.json`, `../../../tools/pack_audio.py`). They're kept, and `"county"` in `../choice.json` brings any one of them back.
