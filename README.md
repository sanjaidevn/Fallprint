# Fallprint • Atlas of the Drowned City

Cross fifty levels in ten districts, from Salt on the Sill to The Daybreak Ferry. Each crossing spans six to eight locations. Landings send signals down visible wires. A light step delays the receiver, a hard drop advances it, and an Echo lets you trigger a plate after leaving it.

## Playing

On Windows, extract the ZIP and open Fallprint.exe. On Android, install the APK and play in landscape. The Android package includes ARM64, ARMv7 and x86-64 libraries. It runs offline and keeps progress on the device.

| Action | Keyboard | Gamepad | Touch |
| --- | --- | --- | --- |
| Move | A/D or left/right arrow | Stick or D-pad | Hold an arrow; slide seamlessly between arrows |
| Jump or kick off a wall | Space, W or Up | A / South | Jump (bottom-right). Hold for height |
| Feather a landing | Hold Shift or Z while descending | LB | Hold Feather (left of Jump) |
| Slam | S or Down while airborne | B / East | Tap Slam (above Jump) in the air |
| Echo-Dash | X or C while airborne | X / West | Tap Echo (upper-left arc) in the air |
| Retry | R | View / Select | Pause → Retry from door |
| Pause | Esc | Menu / Start | Ⅱ (top-right header) or Android Back |
| Toggle previous failure trail | G | RB | Pause → Settings & controls |

Reach the **wooden door** to enter the next location and save a checkpoint. The **blue door** completes the level and unlocks the next one. Some doors need a signal puzzle or both glass seals. The status line gives the missing action. The atlas offers practice in unlocked levels. Story progress resumes from the title screen. Completing the campaign unlocks a one-life expedition. Settings include reduced motion, a previous-attempt trail and a 75% speed assist.

Silver rails mark moving decks. Belt chevrons show drift direction. Gold coil decks amplify your next jump. A fuse deck falls shortly after contact. Aim for the etched diamonds with Feather held to preserve glass seals. Jump from violet launch decks and dash across their wide gaps. Orange machinery outlines its strike zone and charges up before firing. On later districts, crossings introduce wall-kick bulkheads, Polarity updrafts, Echo-only gates, Gravity-Flip rings, return shutters and rising floodwater escapes. If a seal breaks, retry from the last door.

## Tuning and level authoring

Each level has a fixed location sequence. Level 01 begins in the Intake Walk training room before introducing moving rails, belts, fuses, coils and lifts. A location always recreates the same geometry, trap phases and wiring on a retry. The design target is roughly 20–30 retries for a new player clearing a full level. No death quota gates progress. The HUD records falls across checkpoints and the atlas retains the best unassisted story clear for each level. First-time human playtests are needed to calibrate that target.

Open project.godot in **Godot 4.7.2**. Press F5 to start. The project uses GDScript, bespoke bundled display/UI/pixel fonts (`art/fonts/`, `art/pixel_font.fnt`), original pixel art and an original adaptive score. Windows and Android use the Compatibility renderer.

- **game/expedition.gd** contains all 50 level names, ten districts, per-level location sequences, traversal motifs, escalating district mechanics, deterministic layout and circuit tuning.
- **pockets/** contains the original ten signal puzzles woven through the expedition. Edit their blockouts in tools/author_pockets.py.
- **game/campaign.gd** owns checkpoint state, landing signals, deck motion and trap resolution at 60 Hz.
- **game/player.gd** integrates courier movement and swept surface contacts. **game/stage.gd** draws the scrolling pixel world and district landmarks.
- **app/touch_deck.gd** handles simultaneous fingers, seamless directional slides and safe-area insets. **app/theme_craft.gd** defines the Floodworks architectural UI components and fonts. **app/main.gd** handles the atlas, HUD and menus.
- **app/profile.gd** maintains rotating local save slots. Version-one saves retain controls and unlock progress. An existing ten-pocket clear opens level eleven. Best times restart for the expanded course.
- **tools/compose_audio.py** contains the music and sound generator. The original v3 design is archived in docs/Fallprint-v3.html.

## Verification and export

From the extracted project folder, create a build directory and run these commands with the matching Godot executable and export templates installed.

```sh
godot --headless --editor --import --quit
godot --headless --audio-driver Dummy --fixed-fps 60 -- --verify-route
godot --headless --audio-driver Dummy -- --verify-state
godot --headless --export-release "Windows x64" build/Fallprint.exe
godot --headless --export-release "Android APK" build/Fallprint.apk
```

The route verifier searches for successful movement inputs, then replays them through all 360 locations, checkpoint transitions, unlocks and the ending. The state checks cover pulse timing, retry, save recovery and room-specific mechanics. Use `--verify-state --profile-check-dir <empty-directory>` to exercise disk recovery in an isolated profile. Android export also needs a configured Android SDK, Java 17 and your signing key. Signing credentials stay outside the source archive. To preview the touch layout on desktop, append `-- --touch` when running the game.

Fast restarts draw on Celeste's approach to linked precision challenges. Fallprint keeps readable landing edges, two distinct door silhouettes and the courier's wire timing as the visual priorities. [Celeste on Steam](https://store.steampowered.com/app/504230/)

Engine license notices are bundled with the Windows and source packages.

