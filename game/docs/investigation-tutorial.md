# US-10: Introduction to Movement

As a first-time player, I want to learn how to move and follow an on-screen marker so I can start exploring Blackwood Manor on my own.

Snowy Backyard hosts the lesson when loaded as the opening room. The introduction explains the mystery and shows movement instructions for the device. After choosing **Start walking**, the player uses the joystick on mobile or arrow keys or WASD on desktop to check off all four directions. Diagonal movement checks off both directions. Settings is available below the tutorial text. Clues stays hidden during the lesson and becomes available when exploration starts. A gold arrow stays a fixed distance from the player and moves around them to point toward the ring marking the kitchen door. As the player approaches it, the guide closes and the player can walk straight into the kitchen.

## Acceptance criteria

- **Given** the player starts a new game or tutorial, **when** the investigation tutorial begins, **then** the game explains the main objective of the investigation.
- **Given** the tutorial is displaying investigation instructions, **when** the player advances through the instructions, **then** the game explains how to search the environment for relevant objects and information.
- **Given** the player completes the investigation introduction, **when** the tutorial step is completed, **then** the game allows the player to begin investigating the designated area.

## Implementation

- The room generator attaches a backyard-specific script. The base room class handles the player, camera, and gameplay systems.
- The lesson begins on a direct load of Snowy Backyard. Returning through a room transition keeps the backyard available for ordinary exploration.
- Reusable instructions and the movement guide live under game/ui/tutorial. Evidence inspection belongs to US-11.
- Epic 3 development and testing start directly in Snowy Backyard. Connecting **New Game** from the shared login screen is deferred.

## Manual checks

1. Open snowy_backyard.tscn in Godot and press **F6**.
2. Advance through the instructions, then check off all four directions (diagonal movement counts for both). Use arrow keys or WASD on desktop and the on-screen joystick on mobile. Verify that the mobile prompt shows joystick instructions.
3. Verify that Clues stays hidden and Settings sits below the guide. Open and close Settings, then resume movement.
4. Follow the gold marker to the kitchen door. Keep walking into the doorway to reach the kitchen.
5. Walk back into the backyard from the kitchen. The lesson should stay closed and the Clues button should be visible.

The headless test in game/tests/investigation_intro_test.tscn checks keyboard and joystick input, tutorial control placement, the normal kitchen door transition, and returning to the backyard.

Authors — rosaj21 (project work) and Codex (AI-assisted tutorial implementation).

## PR #89 compatibility

The movement lesson now shares the production evidence runtime from PR #89. Discovery uses a non-blocking gold notice and CaseProgression owns day availability. Backyard movement guidance and its door transition remain unchanged. The movement test explicitly clears its fixture state before checking saved-completion behavior.

Author: Codex, at John Rosario Castro's request.

## Fountain arrival

The direct tutorial start is now at (264, 175), immediately east of the frozen fountain, matching the reviewed screenshot. The room generator owns this start override; door-arrival spawn points are unchanged. The movement test checks the initial position and walks below the fountain before heading west to the kitchen.

Author: Codex, at John Rosario Castro's request.
