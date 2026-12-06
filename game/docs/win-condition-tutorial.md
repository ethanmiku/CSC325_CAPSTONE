# US-14: Understanding the win condition

Tracks issue #13. Authors: John Rosario Castro; Codex (AI-assisted implementation).

After US-13 explains the first confirmed-sleep day transition, the final lesson explains the investigation goal, distinguishes advancing days from solving the case, and identifies the Day 3 Brass Key and Financial Ledger as the final evidence objective. The player must acknowledge the explanation. Only then does the shared TutorialProgress service record win_condition and overall tutorial completion and show a completion message. The lesson survives room changes and is hidden outside gameplay rooms. Starting a new case clears its completion.

This branch builds on the US-13 day-progression branch, which builds on #85 and #84. Its own diff contains only this explanation, acknowledgment, completion tracking, tests, and documentation. It does not implement an accusation form, practice verdict, case-solving validator, or victory route.

The final-evidence objective follows the existing story-conclusion integration contract (Day 3 plus Brass Key and Financial Ledger). The standalone ending and its gameplay authorization remain separate work; current main's CaseProgression advances days but does not launch that ending. The tutorial does not claim to implement that integration or mark any case solved.

Run res://tests/win_condition_guide_test.tscn headlessly. It checks acknowledgment, message, shared completion, non-repetition, reset, and unchanged case state both before and after collecting all authored clues. Manually review both study clues, collect the remaining Day 1 clue, confirm Sleep at the ground-floor Guest Room bed and wait for the day explanation, acknowledge the final lesson, and verify normal investigation continues.

The US-13 dependency now incorporates codex/user-story-1-sleep. Collecting clues unlocks sleep instead of advancing automatically. Evidence clearing and a coordinated New Game reset are distinct; this tutorial does not reset gameplay days.
