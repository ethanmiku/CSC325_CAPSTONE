# Evidence discovery — Issue #25

Authors: Ethan Mikucki (US-19 implementation). Codex reorganized the discovery
files and wired evidence into the game's existing interaction controls after PR review.

The player can investigate an object by facing it and tapping the shared **!**
button. A first discovery briefly shows **New Clue Found!** above the player
in outlined brass serif text on the topmost canvas layer. The clue's name
and description are available in **CLUES**.

## Repository layout

| Location under `game/` | Responsibility |
| --- | --- |
| `entities/evidence/` | Authored `EvidenceData` and ray-targetable `EvidenceObject` scenes and scripts. |
| `entities/player/player.gd` | Resolves the nearest collider in the player's facing direction through `InteractRay`. |
| `entities/player/interactor.gd` and `.tscn` | Uses the existing interaction button to investigate the evidence the ray hits. |
| `services/evidence_state/` | `EvidenceState` AutoLoad that retains discovered clue resources for the playthrough. |
| `ui/evidence_display/` | Discovery notice. |
| `ui/evidence_journal/` | Clue journal. |
| `maps/evidence_demo/` | Playable demo using the production player and shared interaction button. |
| `tests/evidence_discovery_test.gd` and `.tscn` | Headless discovery regression suite. |

## Interaction and state

- The player ray uses the existing 14-unit reach in the direction the player is
  facing. It hits the first body on its collision mask. A wall or nearer NPC
  prevents investigation of evidence behind it. The ray is refreshed on press
  so a turn made after the last physics frame takes effect immediately.
- `Room` binds the `EvidenceInteractor` to its player and the shared
  `InteractionButton` scene. It reuses the room's button if one is present or
  supplies that same scene for generated rooms. The button appears when the ray
  reaches eligible evidence. Rooms use their existing walk-through doors.
- The discovery notice follows the player and fades on its own. Movement and
  touch controls stay available. The interactor captures the clue resource
  before emitting any signals, so listeners can safely free the world object
  during investigation.
- The first discovery records the full `EvidenceData` resource and emits
  `evidence_discovered`. Revisiting a clue keeps the original record.
  `get_discovered() -> Array[EvidenceData]` returns the
  records in discovery order, including after the source room is freed.
  Treat those records as authored content.
- The clue journal reads discovered evidence from `EvidenceState`. NPC interview
  requests send the discovered clue IDs to the backend so it can select facts
  available to the player. `EvidenceState.reset()` clears the discoveries.

## Authoring objects

1. Instance `res://entities/evidence/evidence_object.tscn` into a level. It is a
   layer-1 `StaticBody2D` in the `interactable` group, with an 8-by-8 collision
   shape. Put the shape where the player can face and reach it. If the prop
   already has a body, use the evidence object as that body so a duplicate
   collider does not block the ray. Use the room generator to place instances
   in generated maps.
2. Set **Object Name** to the world object's label (for example, `Desk`) and add
   the object's artwork as children.
3. Set **Evidence** to **New EvidenceData** for a clue-bearing object. Fill in:
   - `evidence_id`: a stable, case-sensitive ID, such as `case_01_torn_note`;
   - `evidence_name`: the clue's title, such as `Torn Note`;
   - `description`: the information the player should read.
4. Leave **Evidence** empty for an object containing no useful evidence.
5. Leave **Enabled** on unless gameplay should temporarily make the object
   unavailable. Hidden, disabled, deleted, or invalid evidence cannot be
   investigated. Hiding or disabling investigation leaves the body solid.

Use a different ID for each distinct clue. Multiple instances representing the
same clue should share an ID and content. Discovery state is never written onto
the content resource, which may be shared between instances. Whitespace-only
fields and IDs with surrounding whitespace are invalid; malformed evidence is
excluded from investigation and warns on scene startup rather than pretending
to be an intentionally empty object. The demo note is sample content only.

## Manual acceptance test

Open `game/project.godot` in Godot 4.7 and run
`game/maps/evidence_demo/evidence_demo.tscn` with **F6** (Run Current Scene).
A desktop mouse can click the same controls as touch.

Use the dropdown to position the demo objects and face the player. Use WASD or
the arrow keys to walk and turn on desktop. Tap or click the same **!** control
used for room interactions.

The demo props use solid 14-by-14 colliders sized to their visible tiles and
draw in vertical position order, like the rooms. The tile backgrounds and
selection outlines draw below the props. Walk toward either edge of a prop to
check that it blocks movement, then step farther to the side to go around.

| Action | Expected result |
| --- | --- |
| Choose **Evidence in front** and press **!**. | **New Clue Found!** appears above the player. Torn Note is added to **CLUES** and the count becomes 1. |
| Investigate the note again. | The count stays at 1. |
| Choose **Empty object in front** and press **!**. | The count stays the same. |
| Choose **Evidence out of reach** or **Evidence behind player**. | The **!** button is hidden until the player's ray hits an eligible object. |
| Press **Reset demo**, then investigate the note again. | The note counts as a first discovery in a new playthrough. |

Check portrait and landscape on a mobile device as well. Hold the joystick
after finding a clue and verify that the notice follows the player.

## Automated checks

Use a Godot 4.7 executable. From the repository root in PowerShell:

```powershell
$godotExe = 'C:\path\to\Godot_v4.7.2-stable_win64_console.exe'
& $godotExe --headless --path game --import
& $godotExe --headless --path game res://tests/evidence_discovery_test.tscn
```

The import registers GDScript classes on a fresh checkout. The test command exits
with status 1 on a failed check and 0 on success. No extra test plugin is required.
The import must contain no `SCRIPT ERROR`. These commands keep the project's
Mobile renderer setting.

The suite uses the real player ray, interaction button, discovery notice, and
AutoLoad. It covers the ray's reach and facing, blocked targets, a turn between
physics frames, invalid or empty evidence, repeated discovery, retained clue
content, shared room wiring, mouse and simulated touch, and movement around the
demo props. It also checks that the notice follows movement, fits the screen in
either orientation, fades automatically, and appears if a discovery listener
frees the clue.

Verified with Godot **4.7.2** via the headless discovery and room-walk suites.
Physical-device testing remains outstanding.

Relevant Godot documentation:
[touch input](https://docs.godotengine.org/en/stable/tutorials/inputs/input_examples.html#touch-events),
[autoload state](https://docs.godotengine.org/en/stable/tutorials/scripting/singletons_autoload.html),
and [command-line execution](https://docs.godotengine.org/en/stable/tutorials/editor/command_line_tutorial.html).
