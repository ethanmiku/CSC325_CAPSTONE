# Investigation audio

Contributor: Fred Zheng. OpenAI Codex implemented and tested the Godot changes and wrote this document.

## Playback and Settings

One ambience player stays alive through room changes and keeps playing across Days 1–3. Its default trim is −20 dB on the Master bus. Opening Settings pauses movement and gameplay, and the music continues so Master Volume changes are immediately audible.

The door cue plays once when a door with an opening sprite successfully changes rooms. Approaching the sprite, traversing the open staircase, and scripted scene changes are quiet. The cue and Preview Sound both use the existing SFX bus, so SFX Volume and Enable Sound Effects apply to both.

### Investigation effects

All six effects use the SFX bus. Master Volume controls the whole mix. SFX Volume and Enable Sound Effects also cover the door and Preview Sound.

| Effect | Player trim | Playback |
|---|---:|---|
| Wood footsteps | −20 dB | One step per 28 world pixels of actual post-collision movement. Pitch varies between 0.94 and 1.06. |
| Snow footsteps | −20 dB | Same cadence, with five individually trimmed clips selected at random in Snowy Backyard. |
| Fireplace | -3.74 dB | One positional player per fireplace, with a 160-world-pixel range and a 0.7 attenuation exponent. The listener follows the player even in rooms with a fixed camera. |
| Evidence pickup | −12 dB | The interaction plays the cue only after successfully adding a new clue. Journal access, duplicates, and direct state restoration are silent. |
| Snowy Backyard wind | −10 dB | A stereo loop plays only in the backyard. It fades up over 0.6 seconds and fades down during the outgoing room transition. |
| New day | −15 dB | One cue at the genuine day title. The opening cutscene supplies the Day 1 hook. |

Fireplace players come from the existing `fireplace_lit.png` and `fireplace_mahogany.png` sprites. The seven local fireplace rooms are Main Hall, Dining Room, Library Study, Master Bedroom, Guest Room B, Grand Study, and Edmund's Bedroom. The room scenes and generator do not require audio-specific edits. Fireplaces and wind share one stream resource per sound type. Both loops use a crossfaded edit encoded as Ogg Vorbis at 24 kHz for mobile. The fireplace is mono, wind was downmixed from surround to stereo, and the step and chime excerpts are 24 kHz mono WAVs.

The previous fireplace loop measured −39.2 dBFS RMS with a −3.5 dBFS peak before player gain. Offline 2.2:1 compression, makeup gain, and peak limiting raised the quieter crackle without amplifying the loudest transients. The updated 23-second loop measures −28.8 dBFS RMS and peaks at −17.3 dBFS before positional attenuation. Sean's PR #98 listening feedback prompted a source trim of -3.74 dB (about 65% of the previous linear amplitude) and a shorter audible range. With the existing 0.7 attenuation exponent, the distance curve reduces gain by about 8.4 dB at 120 world pixels relative to the source position. The sound reaches silence at 160 world pixels. [Godot 4.7.2 attenuation implementation](https://github.com/godotengine/godot/blob/4.7.2-stable/scene/2d/audio_stream_player_2d.cpp#L142-L174)

Before the gain and range adjustment, an in-engine capture in Main Hall measured −34.7 dBFS RMS at 24 pixels and −39.3 dBFS RMS at 120 pixels on the SFX bus. At 264 pixels the fireplace was silent. A separate Master bus capture with fireplace, music, door, wood step, evidence, and day audio playing together peaked at −14.3 dBFS with Master and SFX at full volume.

## Audio credits

- **Horror Ambience** by **AtlasAudio**, Pixabay Content License. [Original track](https://pixabay.com/music/horror-scene-horror-ambience-512255/) · [Pixabay license terms](https://pixabay.com/service/terms/)
- **Open Door #1** by **BenjaminNelan**, Creative Commons CC0 1.0 Universal. [Original recording](https://freesound.org/people/BenjaminNelan/sounds/321086/) · [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)
- **Walk wood (Footsteps SFX Free)** by **heyheytheree**, CC BY 4.0. Trimmed, faded, level-adjusted, and converted to 24 kHz mono. [Original recording](https://freesound.org/people/heyheytheree/sounds/874047/) · [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)
- **Footsteps_Mountain_Boots_Snow_Walk_Mono.wav** by **Nox_Sound**, CC0 1.0. Five trimmed, faded, level-adjusted excerpts converted to 24 kHz mono. [Original recording](https://freesound.org/people/Nox_Sound/sounds/613849/) · [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)
- **Fireplace crackling wood little flame.wav** by **BonnyOrbit**, CC0 1.0. Excerpt downmixed to mono, crossfaded, compressed, and peak-limited for the loop. [Original recording](https://freesound.org/people/BonnyOrbit/sounds/484338/) · [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)
- **Item Pickup Chime** by **Irolan**, CC0 1.0. Faded, level-adjusted, and converted to 24 kHz mono. [Original recording](https://freesound.org/people/Irolan/sounds/735168/) · [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)
- **Cold Wind Winter Animals Snow Birds Water Atmo Ambiance Atmosphere Mastered Surround.wav** by **szegvari**, CC0 1.0. Excerpt downmixed to stereo, level-adjusted, and crossfaded into a loop. [Original recording](https://freesound.org/people/szegvari/sounds/608270/) · [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)
- **Richcraft - multiple chime 2 20181219.wav** by **richcraftstudios**, CC BY 4.0. Faded, level-adjusted, and converted to 24 kHz mono. [Original recording](https://freesound.org/people/richcraftstudios/sounds/454611/) · [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)

## Install the music locally

1. Download `atlasaudio-horror-ambience-512255.mp3` from the original track page above.
2. Copy it to `game/shared_assets/audio/atlasaudio-horror-ambience-512255.mp3`.
3. Open the Godot project and let it import the file, or run `godot --headless --path game --import` from the repository root.

Git ignores the MP3 and its `.mp3.import` sidecar while redistribution permission is pending. A checkout without the local file plays the door cue and Preview Sound normally. For local Android testing with music, use an export preset that includes all project resources so it picks up the locally imported track.

## Main menu and Continue integration

- **John, New Game.** The current development launch into Main Hall starts the investigation automatically. With a main menu as the startup scene, the tutorial and intro stay free of investigation music, fireplaces, wind, and footsteps. The intro still plays the Day 1 title cue and arms investigation audio as it transitions into Main Hall.
- **John, Continue.** After the save loader successfully changes to the restored room, call `GameAudio.begin_investigation()`. This starts the room's ambience and enables footsteps. Leaving gameplay for a menu scene ends the investigation audio session. If the menu stays in the current room, call `GameAudio.end_investigation()` when returning to it. Entering another room after the session ends leaves investigation ambience and footsteps silent until the next begin call.
- **Day progression.** The opening cutscene calls `GameAudio.play_new_day(1)` when it presents the Day 1 title. The case now advances when the current day's required clues are collected. That path updates the HUD. Once the later-day title sequence is integrated, call `GameAudio.play_new_day(day)` when it first shows the genuine title. Keep this call out of label refresh, room initialization, and Continue. If a later day uses a separate cutscene scene, preserve the investigation's music session across it.

## Test

From the repository root, run `godot --headless --path game res://tests/game_audio_test.tscn` after import. The test generates a silent loop for lifecycle checks when the source track is unavailable.

1. In Godot 4.7.2, press **F5** to start in Main Hall. Listen for quiet ambience. Walk to the Kitchen through the east door. Listen for one opening cue and check that the music continues from its existing position.
2. Open **Settings**. Change Master Volume while the music plays. Adjust SFX Volume and use **Preview Sound**. Turn off **Enable Sound Effects**, try Preview Sound again, close Settings, and walk through another door. Only the ambience should be audible. Restore defaults and confirm the cue returns.
3. Stop the game. Open `res://maps/story_intro/story_intro.tscn` and press **F6**. Advance through the intro. Music should start on arrival in Main Hall, and that handoff should have no door cue.

For the new effects, run `godot --headless --path game res://tests/investigation_effects_test.tscn`. For a listening check:

1. In Main Hall, walk on wood and then hold movement against a wall. Approach the fireplace in the northwest corner, then walk away across the hall. Listen for quieter crackle up close, a gradual fade with distance, and silence at 160 world pixels from the emitter (10 map tiles). Walk back toward it and listen for the crackle to return.
2. Walk from Main Hall through the Kitchen into Snowy Backyard. Wait for wind to fade in, walk to hear the snow clips, and return indoors to check that the wind fades away and wooden steps return.
3. **Evidence cue.** Open `res://maps/evidence_demo/evidence_demo.tscn` and press **F6**. Use **!** on the highlighted demo clue. Dismiss the result, investigate the same object again, and open **CLUES**. Only the first discovery should chime. The scene provides its own clues.
4. **Day cue.** Open `res://maps/story_intro/story_intro.tscn` and press **F6**. Use **Continue** until **Day 1 — The Murder** appears. Listen for one chime at the title. This uses the scripted opening title and requires no evidence or sleep progression. The isolated test also exercises the Day 2 and Day 3 hooks.
5. **Footstep mixer.** Try a low **SFX Volume** setting on wood and then in snow. Turn off **Enable Sound Effects**, close Settings, and walk again. Both surfaces should be quiet while horror music keeps playing at its current level. Re-enable SFX to check that the previous SFX volume applies again. **Master Volume** changes both music and effects.

### Test the placed Day 1 clues

Run the project with **F5** to start at Main Hall, then go up the central staircase. Enter the **Grand Study** through the rightmost door on the north wall of Upstairs Hallway. Look for the **Broken Pocket Watch** just right of the executive chair and the **Bloodstained Letter Opener** near the fireplace. For the **Medicine Vial**, take the door at the far left of Upstairs Hallway into the **Master Bedroom**, then use the east door to reach the **Attached Bathroom**. The vial is by the cabinet.

Face each sparkling object and press **!**. Each new pickup plays one chime and shows the non-blocking **New Clue Found!** notice. Opening **CLUES** or returning to an already collected clue should be silent. The production `case_evidence_test.tscn` covers the chime on the actual placed clues.
