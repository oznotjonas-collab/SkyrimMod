# Whiterun Trial

A small Skyrim Special Edition mod. When a **Whiterun** guard confronts you for a
crime, you get one extra dialogue option:

> **"I demand a trial."**

Choosing it takes you to Dragonsreach, stands you in front of the Jarl under
guard, runs a short text-only exchange, and then decides your fate on a single
**exact 50/50 coin flip**. Not guilty clears the Whiterun bounty and leaves you
free with all your belongings. Guilty hands you to the **ordinary vanilla
Whiterun jail** — the same result as surrendering to the guard.

Whiterun only. That is deliberate.

## Constraints this mod respects

| Requirement | How it is met |
|---|---|
| Xbox compatible | No SKSE, no DLLs, no PC-only runtime. Base-game Papyrus only. |
| No voice acting / audio / lip-sync | The trial is presented with `Message` boxes (text). |
| No new animations, escort, or cinematic | Straight teleport, guards stand still. |
| Reuse vanilla assets | Vanilla Jarl, vanilla guard actors, vanilla jail, vanilla crime faction. |
| No custom jail | Guilty calls `Faction.SendPlayerToJail()` and steps out of the way. |
| Verdict has no modifiers | One `Utility.RandomFloat(0.0, 1.0)`, threshold `0.5`. Nothing else is read. |

## What is in this repository

```
Source/Scripts/
  WT_TrialControllerScript.psc      Main controller: the whole trial lives here.
  WT_TrialPlayerAliasScript.psc     Player watchdog: save/load and death.
  WT_DialogueFragment_Snippet.txt   The one snippet you paste into the CK.
tools/
  papyrus_lint.py                   Offline structural checker for the scripts.
BUILD.md                            Exact click-by-click Creation Kit steps.
DESIGN.md                           Architecture and state handling.
TESTING.md                          How to test every outcome.
```

This repository contains **source and instructions**, not a finished `.esp`.
See "Important: what you still have to do" below.

## Quick start

1. Install Skyrim Special Edition and the **Skyrim Special Edition Creation Kit**
   (free, from Steam or the Bethesda launcher).
2. Copy `Source/Scripts/*.psc` into
   `...\Steam\steamapps\common\Skyrim Special Edition\Data\Source\Scripts\`.
3. Follow **[BUILD.md](BUILD.md)** from top to bottom. It creates the plugin,
   the records, and the dialogue option, and compiles the scripts.
4. Test using **[TESTING.md](TESTING.md)**.

## Important: what you still have to do

A Skyrim plugin (`.esp`) is a binary file that is authored in the Creation Kit.
There is no supported, safe way to generate one from a text file, so the records
(quest, messages, markers, dialogue) must be created in the Creation Kit GUI.
`BUILD.md` walks through every click.

The Papyrus code — which is the part that actually contains the logic — is
complete and ready to compile as-is.

## Compatibility note

To add a player option to the guard arrest conversation, this mod must add one
topic to the vanilla quest `DialogueCrimeGuards`. That means the plugin contains
an override of that quest record, so it will conflict with any other mod that
edits the same quest (most guard-dialogue overhauls do). Load order decides the
winner. This is unavoidable: the arrest conversation is a *blocking* dialogue
branch, so a new option cannot be added from a separate quest.
