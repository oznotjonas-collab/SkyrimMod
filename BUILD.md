# BUILD.md — Making the mod, click by click

Written for someone who has never used the Creation Kit. Do the steps in order.
Nothing here requires SKSE or any third-party tool.

If a step says **GUI ONLY**, it is something that genuinely cannot be scripted —
Skyrim plugins are binary files authored by the editor.

---

## Step 0 — Install the tools

1. Install **The Elder Scrolls V: Skyrim Special Edition** (Steam).
2. Install the **Skyrim Special Edition Creation Kit** — free. In Steam:
   *Library → search "Skyrim Special Edition Creation Kit" → Install*.
   (Or via the Bethesda.net launcher.)
3. Launch the Creation Kit once and close it. This creates its config files.

## Step 1 — Turn on the Papyrus compiler and logging

1. Go to your Skyrim SE install folder. Typically:
   `C:\Program Files (x86)\Steam\steamapps\common\Skyrim Special Edition\`
2. Open **`CreationKit.ini`** in Notepad. Find or add this section:

   ```ini
   [Papyrus]
   sScriptSourceFolder = "Data\Source\Scripts"
   sCompilerFolder = "Papyrus Compiler"
   bAllowClassNameCache = 1
   ```

3. Confirm which folder actually holds the vanilla `.psc` files. Look in both:
   * `Data\Source\Scripts\`
   * `Data\Scripts\Source\`

   One of them contains **hundreds** of `.psc` files (`Actor.psc`, `Faction.psc`,
   `ObjectReference.psc`…). That is the source folder. If it is
   `Data\Scripts\Source`, change the ini line above to match. If neither exists,
   look for `Data\Scripts.zip` or `Data\Source.zip` and extract it there.

4. To read the debug log later, open
   `Documents\My Games\Skyrim Special Edition\Skyrim.ini` and add:

   ```ini
   [Papyrus]
   bEnableLogging=1
   bEnableTrace=1
   bLoadDebugInformation=1
   ```

## Step 2 — Copy the scripts in

Copy these two files from this repository:

```
Source/Scripts/WT_TrialControllerScript.psc
Source/Scripts/WT_TrialPlayerAliasScript.psc
```

into the **source folder you identified in Step 1.3** (the one with all the
vanilla `.psc` files).

## Step 3 — Compile the scripts

1. Open the Creation Kit.
2. **File → Data…**, tick `Skyrim.esm` and `Update.esm`, click **OK**.
   (Leave "Set as Active File" alone for now.) Loading takes a few minutes.
3. **Gameplay → Compile Papyrus Scripts…**
4. Tick `WT_TrialControllerScript` and `WT_TrialPlayerAliasScript`.
5. Click **Compile**.

You should get two successes. If you get errors, they will name a file and a
line number — fix and recompile. Compiled `.pex` files land in `Data\Scripts\`.

> Compile now, before anything else. The rest of the build needs these scripts
> to already exist so the Creation Kit can list them.

---

## Step 4 — Create the records — **GUI ONLY**

Everything below is created in the Object Window (the tree on the left).
Right-click inside the list on the right → **New** to create a record.

### 4a. Global variable

*Object Window → Miscellaneous → Global*

| Field | Value |
|---|---|
| ID | `WT_TrialActive` |
| Type | **Short** |
| Constant | unticked |
| Value | `0` |

### 4b. Messages

*Object Window → Miscellaneous → Message*

For each one: create it, **tick "Message Box"**, and type the text. To add
buttons, right-click in the **Menu Buttons** list → **New**.

**1. `WT_MsgTrialOpening`** — Message Box, **3 buttons in this exact order**

Message text:
```
The Jarl of Whiterun:

"You have demanded trial. What do you say in your defense?"
```
Buttons:
```
1.  I am innocent.
2.  I acted in self-defense.
3.  I ask for mercy.
```

**2. `WT_MsgJarlDeliberates`** — Message Box, 1 button
```
The Jarl hears you out in silence, then turns to his court.

"Enough. Let judgment be passed."
```
Button: `Continue`

**3. `WT_MsgVerdictNotGuilty`** — Message Box, 1 button
```
The Jarl of Whiterun:

"The court finds you NOT GUILTY. The charge against you is dismissed.
You are free to go."
```
Button: `Continue`

**4. `WT_MsgVerdictGuilty`** — Message Box, 1 button
```
The Jarl of Whiterun:

"The court finds you GUILTY. Guards — take this one to the cells."
```
Button: `Continue`

**5. `WT_MsgTrialFailed`** — Message Box, 1 button
```
The court is not in session. The guards will deal with you themselves.
```
Button: `Continue`

> Message text says "The Jarl of Whiterun", never a name, so it still reads
> correctly if Vignar Gray-Mane holds Whiterun after the Civil War.

### 4c. The markers in Dragonsreach — **GUI ONLY**

You are placing five invisible markers. This has to be done by eye in the 3D
view; there is no safe way to hardcode coordinates for you.

1. In the **Cell View** window (top-left), set **World Space** to `Interiors`.
2. In the Cell filter box, type `DragonsReach`. Double-click
   **`WhiterunDragonsreach`**. The throne room loads in the Render Window.
3. Navigate to the Jarl's throne. (In the Render Window: hold **right mouse** to
   look, **W/A/S/D** or the mouse wheel to move. Double-clicking a cell in Cell
   View then pressing **T** gives a top-down view.)
4. In the **Object Window**, go to *WorldObjects → Static*, and type
   `XMarkerHeading` in the filter box.
5. Drag `XMarkerHeading` from the list into the Render Window, onto the floor in
   front of the throne.
6. With it selected, press **F** to drop it flat onto the floor.
7. Double-click it. In **Reference Editor ID**, type `WT_TrialPlayerMarker`.
   Click OK.
8. Rotate it so its **arrow points at the throne** — the player will face
   whichever way the marker points. (Select it, then use the Z-rotation field in
   the reference window, or hold **Ctrl** and drag.)

Now place four more the same way, standing around that first marker:

| Reference Editor ID | Roughly where |
|---|---|
| `WT_TrialGuardMarker01` | ~120 units to the player's **left**, facing the player |
| `WT_TrialGuardMarker02` | ~120 units to the player's **right**, facing the player |
| `WT_TrialGuardMarker03` | ~150 units **behind** the player, left, facing the throne |
| `WT_TrialGuardMarker04` | ~150 units **behind** the player, right, facing the throne |

(120 units is roughly two metres. Exact placement does not matter — nudge them
until it looks like an escort. Leave a clear gap so nobody is standing inside
the player.)

> If you leave any guard marker out, the mod just skips that guard. It will not
> break.

### 4d. The quest

*Object Window → Character → Quest*, right-click → **New**.

**Quest Data tab**

| Field | Value |
|---|---|
| ID | `WT_TrialControllerQuest` |
| Quest Name | *leave blank* (keeps it out of the journal) |
| Start Game Enabled | **ticked** |
| Run Once | **unticked** |
| Priority | leave as-is |

Click **OK** once to save the quest, then reopen it (the CK needs the quest to
exist before you can add scripts and aliases).

**Scripts tab**

1. Click **Add**, choose **`WT_TrialControllerScript`** from the list, OK.
2. Select the script, click **Properties**. Fill in each one: select the
   property, click **Edit Value**, pick the record.

| Property | Set to |
|---|---|
| `CrimeFactionWhiterun` | `CrimeFactionWhiterun` (vanilla) |
| `WT_TrialActive` | `WT_TrialActive` |
| `WT_TrialPlayerMarker` | `WT_TrialPlayerMarker` |
| `WT_TrialGuardMarker01`…`04` | the four guard markers |
| `JarlBalgruufRef` | the Jarl Balgruuf reference in Dragonsreach *(optional)* |
| `VignarGraymaneRef` | the Vignar Gray-Mane reference *(optional)* |
| `WT_FallbackGuardBase` | *(optional — leave empty)* |
| `WT_MsgTrialOpening` … `WT_MsgTrialFailed` | the five Message records |
| `bDebugNotifications` | `True` while testing, `False` when you are done |
| `fWatchdogGameHours` | `2.0` |

> To fill a marker property, the CK asks you to pick a **reference**. Click
> "Select Reference in Render Window" and click the marker, or use the Cell/Ref
> pickers and choose it by its Reference Editor ID.

**Quest Aliases tab**

1. Right-click in the empty list → **New Reference Alias**.
2. Alias Name: `PlayerAlias`
3. Fill Type: **Unique Actor** → choose **Player**.
4. In the alias window's **Scripts** box, click **Add** → pick
   **`WT_TrialPlayerAliasScript`**.
5. Select it → **Properties** → set `Controller` to **`WT_TrialControllerQuest`**.
6. OK, OK.

### 4e. Save the plugin

**File → Save**. Name it exactly **`WhiterunTrial.esp`**.

Then note its Form ID: in *Character → Quest*, find `WT_TrialControllerQuest` and
read the **Form ID** column. You need the **last six digits** for the next step.

---

## Step 5 — Add "I demand a trial." to the guard dialogue — **GUI ONLY**

This is the only step that touches a vanilla record.

1. *Object Window → Character → Quest* → find **`DialogueCrimeGuards`** →
   double-click. (It is large; give it a moment.)
2. Go to the **Player Dialogue** tab.
3. In the **Branches** list on the left, find the arrest branch. To identify it:
   click through the branches and look at the topics until you find the one
   whose prompt text is **"I submit. Take me to jail."** That branch is the
   arrest confrontation.
4. Right-click in the **Topics** list → **New**.
   * Topic ID: `WT_DemandTrial`
   * Branch: **the same branch** you just identified
   * Topic Text (the prompt the player sees): `I demand a trial.`
5. With `WT_DemandTrial` selected, right-click in the **Info** pane on the right
   → **New**. In the Topic Info window:
   * **Response text:** `Very well. The Jarl will hear this.`
   * **Flags:** tick **Goodbye** (this closes the conversation so the script can
     take over).
   * **Conditions** — right-click in the Conditions box → **New**, twice:

     | Condition Function | Parameter | Comparison | Run On |
     |---|---|---|---|
     | `GetInFaction` | Faction: `CrimeFactionWhiterun` | `== 1.00` | **Subject** |
     | `GetGlobalValue` | Global: `WT_TrialActive` | `== 0.00` | **Subject** |

     The first keeps this option to Whiterun guards only. The second hides it
     while a trial is already running.

   * **Papyrus Fragment — End box:** paste the snippet from
     `Source/Scripts/WT_DialogueFragment_Snippet.txt`, **with the Form ID
     replaced by yours from Step 4e**:

     ```papyrus
     Quest wtTrialQuest = Game.GetFormFromFile(0x000D62, "WhiterunTrial.esp") as Quest
     if wtTrialQuest != None
         (wtTrialQuest as WT_TrialControllerScript).RequestTrial(akSpeaker)
     endif
     ```

     Replace `0x000D62` with `0x` followed by the **last six digits** of your
     quest's Form ID. If the Form ID column shows `01000D62`, you write
     `0x000D62`.

   * Click **OK**. The Creation Kit compiles the fragment straight away. If it
     reports an error, the message names the problem — the usual cause is a
     typo in the Form ID or the script name.

6. Now make the option appear. Go to the **Dialogue Views** tab of
   `DialogueCrimeGuards`, open the view containing the arrest conversation, and
   drag a link from the guard's arrest greeting box to your `WT_DemandTrial`
   box, exactly like the links feeding the other arrest options.

7. **File → Save** again.

---

## Step 6 — Verify before you play

1. Re-open the quest and confirm no script property shows `[NONE]` except the
   optional ones.
2. Run the repository's checker on your copies of the scripts if you edited
   them:
   ```
   python3 tools/papyrus_lint.py
   ```
3. Confirm `Data\Scripts\WT_TrialControllerScript.pex` and
   `WT_TrialPlayerAliasScript.pex` exist.
4. Enable `WhiterunTrial.esp` in your mod manager or in
   `Documents\My Games\Skyrim Special Edition\Plugins.txt`.

Then go to **[TESTING.md](TESTING.md)**.

---

## Appendix — packaging for Xbox

The mod uses only base-game Papyrus, so it is already console-safe: no SKSE, no
DLLs, no loose scripts beyond `.pex`, no custom audio or meshes. To ship it to
Xbox you upload it to Bethesda.net from the Creation Kit
(**File → Upload Plugin and Archive to Bethesda.net**) with a signed-in
Bethesda.net account. Everything the mod needs is inside the `.esp` and the two
`.pex` files.
