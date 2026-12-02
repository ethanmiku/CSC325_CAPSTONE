# US-20 Collect Evidence in the Journal

Author: Codex, implementing Ethan Mikucki's requested US-20 scope.
[GitHub issue #26](https://github.com/ethanmiku/CSC325_CAPSTONE/issues/26)

## How collection works

US-20 builds on the shared interaction changes in US-19 at commit `0bfc90a`.
The player's 14-pixel ray selects a clue and the existing **!** button completes
the investigation. The US-19 interactor records the result in `EvidenceState`
before it shows the discovery panel. The journal reads those same
`EvidenceData` records through `EvidenceState.get_discovered()` and refreshes on
discovery and reset signals.

The existing ID guard keeps the original record when a clue is found again.
Each new ID adds one entry in discovery order. Records contain the ID, name,
description, and an optional location. They live in memory for the playthrough.
An empty object or a missed ray leaves the collection as it was.

## Journal UI and files

- `entities/evidence/evidence_data.gd` adds the optional location field.
- `entities/player/interactor.gd` exposes the existing display lock for the
  journal. While the journal is open, movement and the **!** action are paused.
- `ui/evidence_display/` hosts the journal and uses the shared lock to prevent
  both panels from opening together. In gameplay rooms, the CLUES tab sits to
  the left of Settings and matches its height and font size. The list opens
  below the tab and keeps its responsive text scale.
- `ui/evidence_journal/` contains the Figma Clue Log as a Godot control. It shows
  live found and missing counts and a scrolling list of names, descriptions,
  and any authored locations.
- The journal reuses Pixelify Sans from `ui/settings_menu/` and adds Silkscreen
  Bold under `shared_assets/fonts/journal/` with its Open Font License and Godot
  import metadata.
- `maps/evidence_demo/` provides two clues that use the shared **!** button.
- `tests/evidence_collection_test.tscn` runs the journal checks in the existing
  headless test workflow.

The Clue Log uses the prototype's eight slots as a display target. The total is
configurable in the Inspector and grows when discoveries exceed it. Missing rows
show placeholders. The same upper-right **CLUES** tab opens and closes the panel.
[Figma Clue Log](https://www.figma.com/design/zzwNNu4B3vjq5VeYKZuX4K/MurderMystery-Prototype?node-id=76-242)

## Manual check

1. Open `game/maps/evidence_demo/evidence_demo.tscn` and press **F6** (Run Current
   Scene). **F5** starts the Main Hall. The demo starts facing the gold-outlined
   note, with the **!** button at the bottom right.
2. Open **CLUES** and verify the count is zero and the list is empty. Click the
   tab again to close it.
3. Choose **Evidence in front** and press **!**. Close the discovery result, then
   open **CLUES** and verify that Torn Note and its location appear.
4. Investigate Torn Note again. Verify the result says **Already discovered**
   and the journal count stays at one.
5. Choose **Second clue in front** and press **!**. Close the result and open
   **CLUES**. Verify that both clues appear and the count is two.
6. Investigate the **Empty object in front** and verify that the count stays at
   two. Close the panel and select **Reset demo** to clear discoveries and return
   to the starting note. The **!** button dims when the player faces away or gets
   out of reach.

## Validation

Godot 4.7.2 imported the project without script errors. The headless collection
suite passed 76 checks, the discovery suite passed 105, and the room-walk suite
passed 105. The Settings suite and Django checks passed. Room-data validation
passed with existing missing-sprite notices.
The collection suite checks mouse and simulated touch, portrait and landscape
layout, access to the journal alongside Settings, scrollable lists, duplicate
prevention, and the shared display lock.

The demo covers the US-20 collection criteria. US-21 covers the full review
interface, and US-22 covers evidence behavior through actual room transitions.
