# US-14: Understanding the win condition

Tracks issue #13. Authors: John Rosario Castro; Codex (AI-assisted implementation).

After US-13 explains the first confirmed-sleep day transition, the final lesson explains the investigation goal, distinguishes advancing days from solving the case, and identifies the Day 3 Brass Key and Financial Ledger as the final evidence objective. The player must acknowledge the explanation. Only then does the shared TutorialProgress service record win_condition and overall tutorial completion and show a completion message. The lesson survives room changes and is hidden outside gameplay rooms. Starting a new case clears its completion.

This branch builds on the US-13 day-progression branch, which builds on #85 and #84. Its own diff contains only this explanation, acknowledgment, completion tracking, tests, and documentation. It does not implement an accusation form, practice verdict, case-solving validator, or victory route.

The final-evidence objective follows the existing story-conclusion integration contract (Day 3 plus Brass Key and Financial Ledger). The standalone ending and its gameplay authorization remain separate work; current main's CaseProgression advances days but does not launch that ending. The tutorial does not claim to implement that integration or mark any case solved.

Run res://tests/win_condition_guide_test.tscn headlessly. It confirms sleep in the actual Guest Room, checks that the Day 2 explanation finishes before the final lesson appears, and verifies that acknowledging the lesson leaves the case and player controls intact. It also checks shared completion, non-repetition, reset, and behavior with all authored clues collected. Manually review both study clues, collect the remaining Day 1 clue, confirm Sleep at the ground-floor Guest Room bed and wait for the day explanation, acknowledge the final lesson, and verify normal investigation continues.

The US-13 dependency now incorporates codex/user-story-1-sleep. Collecting clues unlocks sleep instead of advancing automatically. Evidence clearing and a coordinated New Game reset are distinct; this tutorial does not reset gameplay days.

## Replay the final lesson during testing

Tutorial completion is stored outside Git, so restarting with F6 does not clear it. To replay only US-14 safely: stop the running game; use Godot's Project > Open User Data Folder and back up tutorial_progress.cfg. In that file's completed_steps list remove only &"win_condition" and &"tutorial", preserving other entries and preferences. For example, [&"investigation_intro", &"day_progression", &"win_condition", &"tutorial"] becomes [&"investigation_intro", &"day_progression"]. Do not delete the user-data folder, game saves, or account data. Restart the first-clue scene with F6, collect Day 1 requirements, confirm Sleep, and wait for the day explanation. The win-condition lesson can now appear again. This changes only tutorial test completion flags; it is not a gameplay New Game/reset implementation.

The sleep gameplay dependency (#95) is now merged into main. This branch inherits the current baseline through #84, #85, and #93. Main's F5 entry opens the account/menu shell; New Game and Continue routing remains separate work, so use the documented F6 scene for tutorial checks.


The explanation uses the same mahogany background, gold border/text, and 6px corners as the journal and sleep hints. The lesson appears below a visible story banner. Authors: John Rosario Castro; Codex (AI-assisted visual consistency).
