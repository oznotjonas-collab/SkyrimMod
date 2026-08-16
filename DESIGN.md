# Whiterun Trial — Design

## 1. What was investigated, and what it means for the build

| Question | Finding | Consequence |
|---|---|---|
| How is Whiterun guard arrest dialogue implemented? | It lives in the vanilla quest **`DialogueCrimeGuards`**. Guards reach it by being in **`GuardDialogueFaction`** (dialogue access) and **`IsGuardFaction`** (arrest AI). The confrontation is a **Blocking dialogue branch**, entered by a **ForceGreet**. | A blocking branch only offers topics inside itself, so "I demand a trial." must be a topic **added to `DialogueCrimeGuards`**. It cannot live in our own quest. |
| Safest way to add the option? | Add one new Topic to the arrest branch, restricted by conditions, with a one-line End fragment. Do not touch any existing vanilla topic. | The plugin overrides the `DialogueCrimeGuards` quest record but changes nothing that already existed. |
| How does vanilla surrender-and-jail work? | The vanilla jail info calls `akSpeaker.GetCrimeFaction().SendPlayerToJail()`. Signature: `Faction.SendPlayerToJail(bool abRemoveInventory = true, bool abRealJail = true)`. | A GUILTY verdict makes the exact same call with the exact same arguments. No custom jail, no escort, no re-implementation. |
| Which crime faction? | `CrimeFactionWhiterun` (Skyrim.esm). It owns the hold's bounty, jail marker and evidence chest. | We never hardcode its Form ID in script — it is a CK-filled property, and the live faction is read from the arresting guard with `Actor.GetCrimeFaction()`. |
| Safest teleport? | `ObjectReference.MoveTo()` onto a hand-placed `XMarkerHeading` inside the Dragonsreach interior cell. | Exact, repeatable, and it carries the marker's rotation so the player faces the throne. A Jarl-relative offset is the fallback. |
| Safest way to position guards? | Spawn temporary copies with `ObjectReference.PlaceActorAtMe()` on markers, then `Disable()` + `Delete()` them afterwards. | Vanilla NPCs are never moved, so no schedules or AI packages are disturbed. |
| Safest way to clear the crime? | `Faction.SetCrimeGold(0)` plus `Faction.SetPlayerEnemy(false)`. | Clears the bounty without taking the player's gold. (`PlayerPayCrimeGold` would charge them, so it is only used as a last-resort cleanup if a violent bounty survives.) |
| Which Jarl? | Balgruuf normally, **Vignar Gray-Mane** if the Stormcloaks took Whiterun. | Both are optional properties; `GetCurrentJarl()` picks whichever is alive and enabled. Message text says "The Jarl of Whiterun", never a name. |

## 2. Why the trial is message boxes, not spoken dialogue

The spec forbids voice acting, custom audio and lip-sync. In Skyrim, **player
prompts** need no audio, but **NPC responses** do: a response with no `.fuz`
displays for a moment and moves on, which makes a text-only trial unreliable to
read.

So the trial uses `Message` records (message boxes):

* They hold on screen until the player clicks, so nothing can be missed.
* `Message.Show()` returns the button index, which gives the player's choices.
* They need no audio, no lip files, no voice type, and work identically on Xbox.

The single piece of *real* dialogue is the player prompt **"I demand a trial."**,
which is text by nature and needs no audio. Its guard response is one short line
flagged `Goodbye`, so the conversation closes and the script takes over.

## 3. Architecture

One quest, one controller script. There is deliberately no second quest, no
scene, no package and no alias-driven staging — fewer moving parts is the whole
point.

```
Whiterun guard arrest conversation  (vanilla DialogueCrimeGuards)
        │
        │  player picks "I demand a trial."
        ▼
End fragment  ──►  WT_TrialControllerScript.RequestTrial(akSpeaker)
        │
        │  validate, latch state, suspend arrest, schedule
        ▼
OnUpdate()  ──►  RunTrial()
        │
        ├─ MovePlayerToTrialPosition()   marker, else Jarl-relative fallback
        ├─ SpawnTrialGuards()            PlaceActorAtMe on 4 markers
        ├─ WT_MsgTrialOpening.Show()     3 roleplay defenses (result ignored)
        ├─ WT_MsgJarlDeliberates.Show()
        ├─ Utility.RandomFloat(0.0, 1.0) ← the ONLY input to the verdict
        │
        ├─ roll <  0.5 ──► ResolveNotGuilty()  bounty cleared, guards removed
        └─ roll >= 0.5 ──► ResolveGuilty()     bounty restored, SendPlayerToJail
                                                then state reset
```

`RequestTrial()` does the minimum and returns immediately, then schedules
`OnUpdate()` half a second later. This matters: the trial blocks on message
boxes, and blocking inside a dialogue fragment can hang the dialogue menu.

## 4. The verdict

```papyrus
Float fRoll = Utility.RandomFloat(0.0, 1.0)
Log("Random roll: " + fRoll)
if fRoll < 0.5
    ; NOT GUILTY
else
    ; GUILTY
endif
```

That is the entire verdict system. No race, gender, Thane status, reputation,
relationship rank, crime type, bounty amount, Companion status, witnesses,
prior crimes, or selected defense is read anywhere in the code path. The
player's defense choice is stored in a local variable that is used only for the
debug log line.

## 5. Bounty handling — the one piece of real state

The bounty has to survive the trial, because a GUILTY verdict must produce the
*same sentence* the player would have served by surrendering.

1. **On trial start:** `iStoredBounty = faction.GetCrimeGold()`, then
   `SetCrimeGold(0)` and `SetPlayerEnemy(false)`. This stops guards hunting the
   player mid-trial.
2. **NOT GUILTY:** `iStoredBounty` is zeroed and thrown away. The bounty is
   confirmed at 0 and never restored. Inventory is untouched.
3. **GUILTY:** `SetCrimeGold(iStoredBounty)` restores the exact original figure,
   then `SendPlayerToJail(true, true)` runs — inventory to the evidence chest,
   real jail, vanilla sentence, vanilla escape behaviour.
4. **Any abort:** the original bounty is restored and the player is simply
   "wanted" again. Guards will arrest normally.

## 6. State machine and reset

`iTrialState`: `0` idle → `10` requested → `20` teleported → `30` guards placed
→ `40` questioning → `50` rolled → `60` resolving → back to `0`.

`ResetTrialState()` is the single exit. It unregisters both timers, clears the
state integer, the stored bounty, the faction, the guard reference and the
spawned-guard array, and sets the `WT_TrialActive` global back to `0`. After it
runs, a future Whiterun crime produces a brand new trial.

## 7. Defensive handling

| Risk | Handling |
|---|---|
| Repeated guard interactions | `RequestTrial()` returns immediately if `iTrialState != 0`, and the dialogue condition `GetGlobalValue WT_TrialActive == 0` hides the option while a trial runs. |
| Dialogue interruption | The fragment only latches state and schedules; nothing depends on the conversation staying open. |
| Save/load during a trial | `OnPlayerLoadGame` on the player alias calls `AbortTrial()`. A blocking message box cannot resume across a load, so the trial unwinds: bounty restored, guards removed, player free. |
| Player death | `OnDeath` on the player alias calls `AbortTrial()`. |
| Missing actors/references | Every property is null-checked. Missing guard markers are skipped; a missing trial marker falls back to a Jarl-relative `MoveTo`; a missing guard base skips guards entirely and the trial still runs. |
| Failed teleport | After `MoveTo` the script compares the player's parent cell to the destination's. Mismatch → failure message and clean abort. |
| Failed jail handoff | After `SendPlayerToJail` the script waits and checks whether the player's cell changed or the bounty cleared. If neither, it logs a warning and leaves the bounty standing so ordinary guards can arrest normally. |
| Permanently stuck | `RegisterForSingleUpdateGameTime(2.0)` watchdog force-aborts any trial still open two in-game hours later. Manual escape hatch: `cqf WT_TrialControllerQuest ResetTrialSystem`. |
| Leftover actors | Spawned guards are runtime references held in a script array; `CleanupGuards()` unrestrains, disables and deletes each one, and runs on every exit path including aborts. |

## 8. Debug logging

Every step traces `[WhiterunTrial] ...` to the Papyrus log, and optionally to the
screen (`bDebugNotifications`, default on — the Papyrus log is PC-only, so screen
notifications are the only debug channel on Xbox).

```
[WhiterunTrial] Trial requested
[WhiterunTrial] Bounty held for trial: 40
[WhiterunTrial] Player moved to Dragonsreach
[WhiterunTrial] Trial guards initialized
[WhiterunTrial] Defense selected (roleplay only, ignored by verdict): 1
[WhiterunTrial] Random roll: 0.370000
[WhiterunTrial] Verdict: NOT GUILTY
[WhiterunTrial] Whiterun bounty cleared - player keeps all belongings
[WhiterunTrial] Trial guards dismissed
[WhiterunTrial] Trial system reset (acquitted)
```

Turn `bDebugNotifications` off in the Creation Kit (quest → Scripts → property)
for a clean playthrough.
