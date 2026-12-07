# US-13: Tutorial - Sleep-based day progression

Tracks issue #12. Authors: John Rosario Castro; Codex (AI-assisted integration).

After the two study clues are acknowledged, the tutorial reads DailyRequirements through DayProgression.requirements. Missing clues keep Sleep blocked. Once all assigned clues are collected, the explanation directs players to the existing ground-floor Guest Room bed, explains Sleep and its confirmation, and says Keep investigating cancels. Collection does not change the day.

Only CaseProgression's actual day_changed signal after confirmed sleep completes the objective. The day-change explanation lasts five seconds, records shared tutorial completion, and emits lesson_finished for US-14. Later day changes do not repeat it. The tutorial does not change requirements or call end_day itself.

Production sleep is now merged into main through PR #95. The original sleep commits remain preserved in history, while the PR diff is limited to tutorial changes relative to the updated #85 base. CaseProgression preserves its public query and day-change signal.

EvidenceState.reset clears discoveries without rewinding the gameplay day. The guide refreshes its missing count but does not treat this as a new Day 1 case. A coordinated New Game controller must reset gameplay and tutorial services together; the tutorial's explicit _reset method resets only its own lesson. Implementing the global New Game reset remains separate integration work.

Validation: day_progression_guide_test uses the real Guest Room bed to check blocked attempts, completed clue requirements without advancement, cancellation, confirmed sleep, success text, completion tracking, non-repetition, and reset semantics. Production sleep, requirements, and case tests remain part of validation. For manual testing, F6 the first-clue tutorial, review both study clues, collect the medicine vial, travel to the Guest Room bed, select Sleep, and confirm. US-14 follows the day explanation when its branch is present.

When the last required clue is found on Day 1 or 2, a persistent reminder activates. If the study lesson is in progress, the reminder waits until both study clues have been acknowledged. The reminder also works when the study lesson was skipped. A world-space arrow and ring guide the next door along the authored room graph to the ground-floor Guest Room, then mark its bed. The reminder survives room transitions, pauses behind journal/sleep overlays, and clears on actual day advancement or revoked requirements. Day 3 has no sleep reminder. The tiredness line is newly authored tutorial flavor consistent with the storm/shelter premise in narrative-content.md, not a quotation or a new canonical story event.

Placeholder reminder wording now prioritizes why to sleep: it begins the next investigation day and makes new clues available. The route arrow uses a single outlined gold silhouette with a joined shaft/head and subtle bevel, replacing the separate line and unoutlined triangle.


Sleep hints share the journal tutorial's 6px corner radius, mahogany background, and gold border/text. The sleep hint appears below visible story banners. Authors: John Rosario Castro; Codex (AI-assisted visual consistency).
