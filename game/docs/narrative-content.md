# Blackwood Manor narrative reference

Epic #73 · Story & Narrative Integration

Issue #75 · Narrative Content Integration

- Contributor: Fred Zheng
- Implementation assistant: Codex

The official storyline supplied for Issue #75 is reproduced in full below. The implementation reference that follows records established facts and marks unspecified details as **TBD**.

## Official storyline

Blackwood Manor — The Last Guest?
During a devastating winter storm, a young traveler named Arlen Elseworth becomes separated from his family and stumbles upon Blackwood Manor, an isolated mansion surrounded by a vast forest. The manor's wealthy owner, Edmund Blackwood, welcomes Arlen inside, offering him food and shelter until the storm passes. Among the manor's occupants are Edmund's daughter Clara Blackwood, his longtime butler and groundskeeper Arthur Graves, a former priest turned hunter named Benedict Saintclair, a former housekeeper turned merchant named Eve Appleton, and another stranded traveler named Victor Cain. Although Edmund presents himself as a generous and respectable gentleman, Arlen briefly witnesses him harshly reprimanding Arthur before immediately returning to his welcoming demeanor upon noticing Arlen.
The seemingly peaceful gathering takes a horrifying turn when the mansion suddenly loses power. Shortly afterward, Edmund is discovered murdered inside his locked study. With the roads buried beneath the snow and no means of contacting the authorities, everyone is forced to remain inside the mansion. Arlen takes it upon himself to investigate the murder, gathering evidence and questioning the five suspects over the course of three days. Each character possesses different knowledge, personal secrets, and connections to the Blackwood family, making it difficult to determine who is telling the truth.
Throughout the first day, Arlen discovers several pieces of evidence, including a broken pocket watch, a bloodstained letter opener, and a medicine vial. These clues establish the circumstances surrounding Edmund's death while raising suspicions about several inhabitants. Clara is devastated by her father's murder, Arthur remains composed but secretive, Benedict behaves mysteriously, Victor offers little information about his background, and Eve appears particularly warm and cooperative. At this stage, the investigation remains a relatively traditional murder mystery, with no clear indication of who committed the crime.
During the second day, the investigation takes a darker turn as Arlen discovers additional evidence, including torn fabric, mysterious footprints, and a torn letter mentioning someone named Lazarus. Through conversations with the inhabitants, Arlen learns that Lazarus was a young boy who disappeared approximately ten years earlier during a similarly devastating winter storm. Victor vaguely remembers Lazarus as a childhood friend but recalls very little about the circumstances surrounding his disappearance or his connection to the Blackwood family.
Arlen also learns of an old local legend concerning a mysterious creature that inhabits the surrounding forest. According to the legend, the creature possesses the ability to imitate the appearance and voices of other people, potentially luring unsuspecting victims into the wilderness. While Arthur dismisses much of the legend as superstition, Benedict takes it considerably more seriously. Arlen eventually learns that shortly before Lazarus disappeared, a disturbing, animalistic growl was heard outside the mansion. Whether the boy's disappearance was caused by the storm or something more sinister remains unknown.
On the third day, Arlen discovers the final pieces of evidence, including a brass key and an old financial ledger. The ledger finally reveals the boy's full name: Lazarus Appleton, the son of Eve Appleton. Approximately ten years earlier, while Eve was employed as a housekeeper at Blackwood Manor, Edmund developed a particular dislike toward her son. Lazarus was a clumsy child who struggled with social communication and was frequently criticized by Edmund for his perceived lack of manners. As punishment for his behavior, Edmund ordered Lazarus to shovel snow outside while a winter storm was gradually intensifying. The boy never returned.
Rather than publicly acknowledging his responsibility for the tragedy, Edmund concealed the circumstances surrounding Lazarus's disappearance to protect his family's reputation. Eve received financial compensation and eventually left her employment at the manor, establishing her own business as a merchant. Despite appearing to have moved forward with her life, Eve secretly carried years of resentment toward Edmund for his cruelty and refusal to take responsibility for what happened to her son.
The investigation ultimately reveals that Eve is Edmund's murderer. Her unexpected return to Blackwood Manor during another devastating winter storm presented her with the perfect opportunity to take revenge. Having retained an old key from her years of employment, Eve was able to access Edmund's study and lock it behind her after committing the murder. To her, killing Edmund during a storm similar to the one that took her son was a form of poetic justice. However, in avenging Lazarus, Eve has inflicted the same pain upon Clara that she herself endured: the loss of someone she deeply loved.
Following the revelation of Edmund's murderer, the storm finally begins to subside. The following morning, Arlen notices Eve standing motionless in the distance among the snow-covered trees, staring directly toward the mansion. As he watches her, a familiar voice suddenly speaks from behind him. Arlen turns around to discover Eve standing nearby, asking him what he is looking at. Confused, he looks back toward the forest, only to find the other Eve still standing in the exact same position. A disturbing, animalistic growl breaks the silence, resembling the very same sound heard on the night Lazarus disappeared.
The screen fades to black, leaving the player with one final, unanswered question: Which Eve was the real Eve?


## Implementation reference

### Character roster

| Character | Established background and relationships | Motive, testimony, and secrets |
| --- | --- | --- |
| **Arlen Elseworth** | Young traveler separated from his family during the storm. Edmund offers him food and shelter. Arlen investigates the murder and questions the five suspects. | Sees Edmund harshly reprimand Arthur before resuming his welcoming demeanor. Witnesses the two appearances of Eve in the epilogue. |
| **Edmund Blackwood** | Wealthy owner of Blackwood Manor, Clara's father, and employer of Arthur and formerly Eve. Murder victim. | Disliked Lazarus and criticized his perceived lack of manners. Sent him outside to shovel snow as the storm intensified. Concealed the circumstances of the disappearance to protect the Blackwood family's reputation. |
| **Clara Blackwood** | Edmund's daughter and one of the five suspects. | Devastated by her father's death. Specific motive and secrets are TBD. |
| **Arthur Graves** | Edmund's longtime butler and groundskeeper and one of the five suspects. | Composed but secretive on Day 1. Dismisses much of the forest legend as superstition. Specific motive and secrets are TBD. |
| **Benedict Saintclair** | Former priest turned hunter and one of the five suspects. | Behaves mysteriously on Day 1 and takes the forest legend considerably more seriously than Arthur. Specific motive and secrets are TBD. |
| **Eve Appleton** | Former Blackwood Manor housekeeper, now a merchant. Lazarus's mother and one of the five suspects. | Appears warm and cooperative on Day 1. Secretly resents Edmund for his cruelty and refusal to take responsibility for her son's disappearance. Retained an old manor key. Eve killed Edmund in revenge. |
| **Victor Cain** | Another stranded traveler, Lazarus's childhood friend, and one of the five suspects. | Offers little about his background on Day 1. On Day 2, vaguely remembers Lazarus as a childhood friend and recalls little about the disappearance or Lazarus's connection to the Blackwood family. Specific motive and secrets are TBD. |
| **Lazarus Appleton** | Eve's son and Victor's childhood friend. Disappeared as a boy approximately ten years before the present investigation. | Struggled with social communication and was frequently criticized by Edmund. Went outside to shovel snow on Edmund's orders and never returned. His fate is unknown. |

Corroboration for the suspects' Day 1 accounts and exact dialogue are **TBD**. The testimony below records what characters say or remember. Their accounts of their whereabouts carry no independent verification in the approved material.

### Three-day investigation and NPC disclosures

#### Day 1 — The Murder

Interviews cover personal backgrounds, claimed alibis, and immediate murder testimony only. Arlen discovers the broken pocket watch, bloodstained letter opener, and medicine vial.

| NPC | Claimed whereabouts and testimony | Behavior |
| --- | --- | --- |
| Clara Blackwood | Says she was reading in the library. Heard a disturbance and hurried footsteps. | Devastated by her father's death. |
| Arthur Graves | Says he was preparing dinner in the kitchen. Heard a loud noise and claims he witnessed nothing. | Composed and secretive. |
| Benedict Saintclair | Claims he was alone. His location is **TBD**. | Reserved and reluctant to discuss his history with Edmund. |
| Eve Appleton | Claims she was resting elsewhere in the manor. Her claimed location within the manor is **TBD**. | Warm, helpful, and seemingly sympathetic toward Clara. |
| Victor Cain | Claims he was resting after his difficult journey through the storm. His claimed location is **TBD**. | Knows little about the household. |

#### Day 2 — The Forgotten Child

Arlen discovers the torn fabric, mysterious footprints, and torn letter. The torn letter introduces Lazarus by first name and hints at a cover-up. NPC disclosures cover his first name, his disappearance approximately ten years earlier, and the forest legend. Nobody may disclose his surname, his relationship to Eve, or the details of the cover-up on Day 2.

| NPC | Approved knowledge and behavior |
| --- | --- |
| Clara Blackwood | Vaguely remembers a boy who once lived at the manor. She was too young to understand what happened. |
| Arthur Graves | Remembers Lazarus's disappearance but is reluctant to discuss it. Dismisses the forest legend as superstition. |
| Benedict Saintclair | Explains the legend of the creature that imitates people's appearances and voices. Remembers the disturbing growl from ten years ago. His account leaves the source of the growl unknown. |
| Eve Appleton | Becomes noticeably uncomfortable when Lazarus is mentioned and avoids discussing her personal connection to him. |
| Victor Cain | Recognizes Lazarus's name as that of a childhood friend but remembers little about his disappearance. |

#### Day 3 — The Truth

Arlen discovers the brass key and financial ledger. Disclose Lazarus's full identity, his relationship to Eve, the historical cover-up, and Eve's motive only after the relevant evidence is discovered. The ledger establishes that Lazarus Appleton was Eve Appleton's son and records the confidential compensation. Exact prerequisites for individual disclosures beyond Eve's acknowledgment after the ledger is found are **TBD**.

| NPC | Approved knowledge and behavior |
| --- | --- |
| Clara Blackwood | Learns about her father's cruelty and the historical cover-up. Struggles to reconcile what she learns with her love for him. |
| Arthur Graves | Acknowledges Edmund's punishment of Lazarus and the subsequent cover-up. Confirms that the study's lock has not changed since Eve's employment. |
| Benedict Saintclair | Discusses the circumstances surrounding Lazarus's disappearance and expresses regret over what happened. |
| Eve Appleton | Acknowledges that Lazarus was her son after the financial ledger is discovered. Admits to murdering Edmund only during the final revelation. Ordinary NPC questioning must never elicit the confession. |
| Victor Cain | Expresses sorrow upon learning what happened to his childhood friend. He had no involvement in Edmund's murder. |

#### Disclosure rules for integration

- **AI Dialogue.** Keep each character's replies within their own knowledge and the disclosures authorized for the current day and discovered evidence. Treat recollections and claimed alibis as testimony. Keep the creature's existence and identity, the origin of the growl, and which Eve is real ambiguous.
- **Clues & Evidence.** Use discovery of the existing clues to support the approved disclosures. The torn letter supplies the first name on Day 2. The financial ledger supplies the full name and relationship to Eve on Day 3.
- **Day Progression.** Use the active investigation day to enforce the disclosure boundaries above. Reserve Eve's confession for the final revelation.
- **Current profile constraint.** Keep restricted narrative knowledge in this reference until the dialogue system supports day- and evidence-specific disclosure. The current backend profiles send their known facts without those restrictions.


### Day 1 NPC profile mapping

The source defaults in `backend/dialogue/management/commands/seed_npc_profiles.py` use the existing NPC profile fields for Day 1 personalities, backgrounds, and testimony. Each whereabouts statement is the suspect's own account. Corroboration remains **TBD**.

| Suspect | Profile ID | Status |
| --- | --- | --- |
| Arthur Graves | `butler` | Existing ID |
| Clara Blackwood | `clara_blackwood` | Existing ID |
| Benedict Saintclair | `benedict_saintclair` | Provisional, pending Angel's confirmation |
| Eve Appleton | `eve_appleton` | Provisional, pending Angel's confirmation |
| Victor Cain | `victor_cain` | Provisional, pending Angel's confirmation |

Production interviews depend on Angel's confirmation of the new IDs and the manor's NPC-to-profile bindings. The seed command creates missing records and leaves existing Arthur and Clara records as they are. Applying the revised defaults to existing records needs a separate rollout. Later testimony depends on verified day and evidence state and dialogue context selection. Eve's confession is reserved for the final revelation.

### Eight physical clues

These descriptions and narrative purposes complement Ethan's existing Clues & Evidence system. The torn letter and financial ledger are the only physical clues that reference Lazarus. The confirmed murder weapon and the torn letter's author are **TBD**.

#### Day 1 — The Murder

##### 1. Broken Pocket Watch

**Player-facing description**

Edmund's pocket watch has a cracked glass face and damaged hands. The damage suggests that it may have been broken during a struggle.

**Developer-only narrative purpose**

Establishes a possible struggle before Edmund's death.

##### 2. Bloodstained Letter Opener

**Player-facing description**

An ornate letter opener stained with blood. It appears to belong to Edmund, although it is unclear whether it was used to commit the murder.

**Developer-only narrative purpose**

Introduces a potential murder weapon.

##### 3. Medicine Vial

**Player-facing description**

A small medicine vial containing traces of an unidentified substance. Its connection to Edmund's death remains uncertain.

**Developer-only narrative purpose**

Raises the possibility of poisoning as a red herring.

#### Day 2 — The Forgotten Child

##### 4. Torn Fabric

**Player-facing description**

A small piece of lavender fabric caught against a rough surface. Its color resembles the clothing worn by Clara.

**Developer-only narrative purpose**

Temporarily raises suspicion toward Clara.

##### 5. Mysterious Footprints

**Player-facing description**

An unusual trail of footprints leading toward the surrounding forest. The falling snow has partially obscured their shape, making their origin difficult to determine.

**Developer-only narrative purpose**

Introduces supernatural uncertainty and suspicion toward Benedict.

##### 6. Torn Letter

**Player-facing description**

A fragment of an old handwritten letter reads:

> "Mr. Blackwood,
>
> Years have passed, yet I still find myself remembering that dreadful winter. You assured us that remaining silent about Lazarus was for the benefit of everyone involved. I am beginning to question whether our silence protected anyone but yourself..."

The remainder of the letter is missing.

**Developer-only narrative purpose**

Introduces Lazarus's first name and suggests a historical cover-up without revealing his relationship to Eve.

#### Day 3 — The Truth

##### 7. Brass Key

**Player-facing description**

An old brass key showing considerable signs of wear. Its design matches the lock of Edmund's study, suggesting that another person may have been able to enter and leave the room without forcing the door.

**Developer-only narrative purpose**

Explains how the locked-room murder was possible.

##### 8. Financial Ledger

**Player-facing description**

An old financial ledger contains a confidential compensation entry dating back approximately ten years.

Subject: Lazarus Appleton

Recipient: Eve Appleton — Mother

Purpose: Private compensation following disappearance.

The entry indicates that the matter was to remain confidential.

**Developer-only narrative purpose**

Reveals Lazarus's full identity, his relationship to Eve, and her potential motive.


### Evidence resource mapping

The generated rooms place the existing Godot evidence resources at the locations
below and show the matching sprites from the Blackwood Clue Asset Pack. A small
gold sparkle marks the edge of each clue while it can be inspected. Face it
and press **!** to investigate it. The sparkle stops after inspection.
Picked-up objects disappear, and the journal keeps their descriptions and
locations. In the Grand Study, the pocket watch peeks out from behind the desk
to the right of the executive chair. In the Snowy Backyard, the walkable
footprint trail appears on Day 2. The middle set of prints can be inspected
once. The journal keeps the observation, and the trail stays visible.
The letter opener, torn fabric, and brass key have solid collision on their
pickup side and draw in depth order with the player and furniture.

| Day | Resource under `game/entities/evidence/blackwood_manor/` | Evidence ID | Location |
| --- | --- | --- | --- |
| 1 | `broken_pocket_watch.tres` | `blackwood_broken_pocket_watch` | Grand Study, executive desk |
| 1 | `bloodstained_letter_opener.tres` | `blackwood_bloodstained_letter_opener` | Grand Study, fireplace |
| 1 | `medicine_vial.tres` | `blackwood_medicine_vial` | Attached Bathroom, cabinet |
| 2 | `torn_fabric.tres` | `blackwood_torn_fabric` | Clara's Bedroom, beside the dressing screen |
| 2 | `mysterious_footprints.tres` | `blackwood_mysterious_footprints` | Snowy Backyard, snow path |
| 2 | `torn_letter.tres` | `blackwood_torn_letter` | Guest Room B, between the ochre and plum beds |
| 3 | `brass_key.tres` | `blackwood_brass_key` | Library Study, table between the red armchairs |
| 3 | `financial_ledger.tres` | `blackwood_financial_ledger` | Edmund's Bedroom, writing desk |

Day 1 and Day 2 each allow any order within the day. Finding the last clue in
either set advances the day. Earlier clues remain available in the journal.
The ledger appears in the center of the writing desk on Day 3 once all seven
other case clues are in the journal. It can be inspected from either side of
the desk.
`CASE_CLUE_PLACEMENTS` in `tools/build_rooms.py` controls the interaction
points and sprite offsets.

Gameplay evidence integration by OpenAI Codex.

### Historical mystery

- Approximately ten years earlier, Edmund ordered Lazarus to shovel snow as punishment while a winter storm intensified. Lazarus never returned.
- Edmund concealed the circumstances to protect his family's reputation. Eve received financial compensation, left her employment at the manor, and established her own business as a merchant.
- A local legend describes a forest creature said to imitate appearances and voices and lure people into the wilderness. An animalistic growl was heard outside the mansion shortly before Lazarus disappeared. The cause of the disappearance and the source of the growl remain unknown.

### Opening, murder revelation, and conclusion

- **Opening sequence.** Arlen arrives during the storm and accepts Edmund's hospitality. He sees Edmund reprimand Arthur. The power goes out, and Edmund is discovered murdered inside his locked study. Snow blocks the roads, and the occupants have no means of contacting the authorities.
- **Murder revelation.** **Eve Appleton is the canonical murderer.** She used an old key retained from her employment to access Edmund's study and lock it behind her after killing him. She sought revenge for Edmund's treatment of Lazarus and his refusal to take responsibility. The exact method of killing is **TBD**.
- **Conclusion.** Eve's revenge inflicts on Clara the same pain Eve endured in losing someone she loved. After the murderer is revealed, the storm begins to subside. The exact reveal dialogue and staging are **TBD**.

### Supernatural epilogue

The following morning, Arlen sees Eve standing motionless among the snow-covered trees. A familiar voice speaks behind him. He turns to find Eve nearby asking what he is looking at, then looks back to see the other Eve in the same spot. An animalistic growl resembling the one heard before Lazarus disappeared breaks the silence. The screen fades to black on the question, “Which Eve was the real Eve?”

The creature's existence, the origin of the growl, and the identity of the real Eve are intentionally unresolved. Exact dialogue and presentation details are **TBD**.

### Implementation scope

This reference establishes narrative content. Delivery details for interviews and other story beats are **TBD**.
