# TESTING.md — How to test every outcome

No prior modding experience assumed. Every command below is typed into the
in-game console: press the **`~`** key (tilde, above Tab) to open it, type the
command, press **Enter**, press **`~`** again to close.

## Before you start

1. `WhiterunTrial.esp` is enabled in your load order.
2. `bDebugNotifications` is set to `True` on the quest script, so you can see
   the `[WhiterunTrial]` lines on screen.
3. Make a **hard save outside Whiterun's walls** and call it `TRIAL TEST`. You
   will reload it many times.

### Watching the log (PC only)

If you added the `[Papyrus]` logging lines from BUILD.md Step 1.4, the log is at:

```
Documents\My Games\Skyrim Special Edition\Logs\Script\Papyrus.0.log
```

Open it in Notepad after a test and search for `[WhiterunTrial]`. On Xbox there
is no log — the on-screen notifications are your only debug channel, which is
why they are on by default.

---

## Test 1 — The option appears

1. Load `TRIAL TEST` and walk into Whiterun.
2. Give yourself a bounty without any real trouble:
   ```
   player.setcrimegold 500 000267EA
   ```
   (`000267EA` is the Whiterun crime faction. If that ID does not work in your
   install, use `player.setcrimegold 500` while standing in Whiterun — it
   applies to the hold you are in.)
3. Walk up to any Whiterun guard, or wait for one to approach you.
4. When the guard stops you, read the options.

**PASS:** you see **"I demand a trial."** alongside the usual options
("I submit. Take me to jail.", "I'll pay my bounty.", and so on).

**If it is missing:** the topic is probably not linked into the arrest branch —
redo BUILD.md Step 5.6. Also confirm you used a *Whiterun* guard.

---

## Test 2 — Teleport and staging

1. From Test 1, select **"I demand a trial."**

**PASS, all of these:**
* The conversation closes.
* Within a second or two you are standing in **Dragonsreach**, in front of the
  throne, facing the Jarl.
* Several Whiterun guards are standing around you.
* You see these notifications:
  ```
  [WhiterunTrial] Trial requested
  [WhiterunTrial] Bounty held for trial: 500
  [WhiterunTrial] Player moved to Dragonsreach
  [WhiterunTrial] Trial guards initialized
  ```

**If you land in the wrong spot:** your `WT_TrialPlayerMarker` is misplaced.
Move it in the Creation Kit (BUILD.md Step 4c) and re-save.

---

## Test 3 — The exchange

1. A box appears: *"You have demanded trial. What do you say in your defense?"*
2. Pick any of the three answers.
3. A second box appears, then the verdict.

**PASS:** all three answers are selectable, and the log shows
`Defense selected (roleplay only, ignored by verdict): 0`, `1` or `2`.

---

## Test 4 — NOT GUILTY

Because the roll is a true coin flip, just repeat Tests 1–3 until you get an
acquittal (reload `TRIAL TEST` between attempts).

**PASS, all of these:**
* Log shows a roll **below 0.5** and `Verdict: NOT GUILTY`.
* The box says the court finds you not guilty.
* The trial guards vanish.
* You are left standing in Dragonsreach, free to move.
* **Your inventory is untouched.** Check your weapons and gold are still there.
* You can walk out of Dragonsreach and through Whiterun and **no guard arrests
  you** for that crime.
* Confirm the bounty is gone:
  ```
  player.getcrimegold
  ```
  This should report `0` while you are in Whiterun.
* Log ends with `Trial system reset (acquitted)`.

---

## Test 5 — GUILTY

Repeat until you get a conviction.

**PASS, all of these:**
* Log shows a roll of **0.5 or above** and `Verdict: GUILTY`.
* Log shows `Bounty restored for sentencing: 500` then
  `Handing player to vanilla Whiterun jail (SendPlayerToJail)`.
* You are moved into the **Whiterun jail cell** (Dragonsreach Dungeon) —
  the ordinary one, exactly as if you had said "I submit. Take me to jail."
* Your gear has been confiscated to the **evidence chest** in the jail, the way
  vanilla always does it.
* You can serve your sentence by using the bed, **or** pick the cell lock and
  escape — both vanilla behaviours must still work.
* Log ends with `Vanilla jail handoff complete` and
  `Trial system reset (imprisoned)`.

---

## Test 6 — The system resets for a second crime

This is the one people forget.

1. Finish **any** trial (Test 4 or Test 5). If you were jailed, serve the
   sentence or escape and get clear of the guards.
2. Commit a new crime in Whiterun, or:
   ```
   player.setcrimegold 200 000267EA
   ```
3. Let a guard confront you again.

**PASS:** **"I demand a trial."** is offered again, and a complete second trial
runs from start to finish.

---

## Test 7 — Repeated interaction (no double trials)

1. Start a trial (Test 2).
2. While the Jarl's question box is on screen, do **not** answer. Alt-tab out
   and back if you like, then answer.

**PASS:** exactly one trial runs. You never see two verdicts, and the log never
shows `Trial requested` twice in a row without a reset in between.

---

## Test 8 — Saving and loading during a trial

1. Start a trial and get as far as Dragonsreach.
2. Answer the Jarl's question so no box is on screen, then immediately save:
   ```
   save MIDTRIAL
   ```
3. Load it:
   ```
   load MIDTRIAL
   ```

**PASS:**
* Log shows `Save/load detected during a trial - unwinding`, then
  `Original bounty restored: 500`, then `Trial system reset (aborted)`.
* The trial guards are gone.
* You can move freely — **you are not stuck**.
* Your original bounty is back, so Whiterun guards will confront you again
  normally. Demanding a trial a second time works.

This is intended behaviour: a blocking message box cannot survive a reload, so
the mod unwinds to a safe, ordinary state rather than leaving you stranded.

---

## Test 9 — Player death during a trial

1. Start a trial.
2. With the Jarl's box dismissed, kill yourself:
   ```
   player.kill
   ```

**PASS:** log shows `Player died during a trial - unwinding`. After you reload,
the system is idle and a new trial can be demanded.

---

## Test 10 — Missing references

Prove the mod degrades gracefully.

1. In the Creation Kit, clear the `WT_TrialGuardMarker03` and
   `WT_TrialGuardMarker04` properties (select the property → Edit Value → None).
   Save and run a trial.

**PASS:** log shows `Guard marker 3 not set - skipping` and
`Guard marker 4 not set - skipping`. The trial runs normally with two guards.

2. Put the properties back when you are done.

---

## Test 11 — Other holds are untouched

1. Go to **Riften** (or any hold that is not Whiterun) and get a bounty:
   ```
   player.setcrimegold 500
   ```
2. Let a guard confront you.

**PASS:** there is **no** "I demand a trial." option. Only vanilla options
appear. The mod is Whiterun-only by design.

---

## Test 12 — Manual recovery

If a trial ever does get stuck, this is your escape hatch:

```
cqf WT_TrialControllerQuest ResetTrialSystem
```

**PASS:** log shows `Manual reset requested`, then `Trial system reset
(aborted)`, your bounty is restored, and stray trial guards are removed.

---

## Handy console commands

| Command | What it does |
|---|---|
| `player.setcrimegold 500 000267EA` | Give yourself a 500 Whiterun bounty |
| `player.getcrimegold` | Show your bounty in the current hold |
| `player.paycrimegold 0 0` | Clear the current hold's bounty, free, no jail |
| `coc WhiterunDragonsreach` | Teleport straight to the throne room |
| `sqv WT_TrialControllerQuest` | Dump the quest's script variables (`iTrialState` should be `0` when idle) |
| `cqf WT_TrialControllerQuest ResetTrialSystem` | Force the trial system back to idle |
| `tdetect` | Stop NPCs noticing you, useful when setting up |

## Final checklist

- [ ] Test 1 — option appears on a Whiterun guard
- [ ] Test 2 — teleport to Dragonsreach with guards around you
- [ ] Test 3 — three defense answers work
- [ ] Test 4 — NOT GUILTY clears the bounty, inventory intact, walk out free
- [ ] Test 5 — GUILTY drops you into the normal Whiterun jail
- [ ] Test 6 — a second crime produces a second trial
- [ ] Test 7 — no double trials
- [ ] Test 8 — save/load unwinds safely
- [ ] Test 9 — death unwinds safely
- [ ] Test 10 — missing markers degrade gracefully
- [ ] Test 11 — other holds unaffected
- [ ] Test 12 — manual reset works
