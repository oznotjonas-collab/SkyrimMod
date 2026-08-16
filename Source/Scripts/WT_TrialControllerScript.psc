Scriptname WT_TrialControllerScript extends Quest
{Whiterun Trial - main controller.

Owns the entire trial: entry point, teleport, temporary guards, the text-only
exchange with the Jarl, the 50/50 verdict roll, resolution and full state reset.

Attach this script to the quest WT_TrialControllerQuest (Start Game Enabled).
This is the ONLY script that holds trial state. There is no second quest and no
custom jail: a GUILTY verdict is handed straight to vanilla Whiterun jail via
Faction.SendPlayerToJail().}

; ---------------------------------------------------------------------------
; PROPERTIES - filled in the Creation Kit (see BUILD.md, Step 6)
; ---------------------------------------------------------------------------

Faction Property CrimeFactionWhiterun Auto
{Vanilla Skyrim.esm faction record. Used to verify this really is a Whiterun
 confrontation, and as a fallback if the guard has no crime faction.}

GlobalVariable Property WT_TrialActive Auto
{0 = no trial running, 1 = trial running. Read by the dialogue condition on the
 "I demand a trial." topic so the option cannot be re-entered mid-trial.}

ObjectReference Property WT_TrialPlayerMarker Auto
{XMarkerHeading in Dragonsreach, in front of the throne, facing the Jarl.}

ObjectReference Property WT_TrialGuardMarker01 Auto
ObjectReference Property WT_TrialGuardMarker02 Auto
ObjectReference Property WT_TrialGuardMarker03 Auto
ObjectReference Property WT_TrialGuardMarker04 Auto
{XMarkerHeadings flanking the player marker. Any that are left empty are simply
 skipped, so the mod still runs with fewer than four markers.}

Actor Property JarlBalgruufRef Auto
{Optional. Vanilla Jarl. Used only as a fallback teleport target and to confirm
 the throne room is populated. Not required for the trial to work.}

Actor Property VignarGraymaneRef Auto
{Optional. The post-Civil-War Whiterun Jarl. Same fallback role as above.}

ActorBase Property WT_FallbackGuardBase Auto
{Optional. Only used if the arresting guard's own base cannot be read.}

Message Property WT_MsgTrialOpening Auto
{Message Box, 3 buttons: innocent / self-defense / mercy.}

Message Property WT_MsgJarlDeliberates Auto
Message Property WT_MsgVerdictNotGuilty Auto
Message Property WT_MsgVerdictGuilty Auto
Message Property WT_MsgTrialFailed Auto

Bool Property bDebugNotifications = True Auto
{True = also print [WhiterunTrial] lines on screen. Papyrus log tracing is
 always on, but the Papyrus log is PC-only, so screen notifications are the
 only debug channel that works on Xbox.}

Float Property fWatchdogGameHours = 2.0 Auto
{In-game hours after which an unfinished trial force-resets itself.}

; ---------------------------------------------------------------------------
; STATE (persisted in the save)
; ---------------------------------------------------------------------------

; 0  = idle
; 10 = requested (queued, not yet running)
; 20 = player teleported
; 30 = guards placed
; 40 = questioning
; 50 = verdict rolled
; 60 = resolving
Int iTrialState = 0

Int iStoredBounty = 0
Faction ActiveCrimeFaction
Actor ArrestingGuard
ObjectReference[] SpawnedGuards

; ---------------------------------------------------------------------------
; LOGGING
; ---------------------------------------------------------------------------

Function Log(String asText)
    Debug.Trace("[WhiterunTrial] " + asText)
    if bDebugNotifications
        Debug.Notification("[WhiterunTrial] " + asText)
    endif
EndFunction

; ---------------------------------------------------------------------------
; ENTRY POINT - called from the "I demand a trial." dialogue fragment
; ---------------------------------------------------------------------------

Function RequestTrial(Actor akGuard)
    Log("Trial requested")

    ; --- Defensive: never allow a second trial on top of a running one.
    if iTrialState != 0
        Log("ABORT: a trial is already in progress (state " + iTrialState + ")")
        return
    endif

    if akGuard == None
        Log("ABORT: no guard reference passed in")
        ShowFailureMessage()
        return
    endif

    ; --- Work out which crime faction this confrontation belongs to.
    Faction kFaction = akGuard.GetCrimeFaction()
    if kFaction == None
        Log("Guard has no crime faction; falling back to CrimeFactionWhiterun")
        kFaction = CrimeFactionWhiterun
    endif

    if kFaction == None
        Log("ABORT: no usable crime faction")
        ShowFailureMessage()
        return
    endif

    ; --- Whiterun only. This mod deliberately does not apply to other holds.
    if CrimeFactionWhiterun != None && kFaction != CrimeFactionWhiterun
        Log("ABORT: not a Whiterun crime faction - leaving vanilla arrest alone")
        return
    endif

    ; --- Latch state before doing anything that can fail.
    ActiveCrimeFaction = kFaction
    ArrestingGuard = akGuard
    iStoredBounty = kFaction.GetCrimeGold()
    iTrialState = 10
    SetTrialActiveGlobal(1)

    Log("Bounty held for trial: " + iStoredBounty)

    ; --- Suspend the arrest so guards stop hunting the player during the trial.
    ;     The bounty is remembered in iStoredBounty and restored on a GUILTY
    ;     verdict, so the vanilla sentence length is unchanged.
    kFaction.SetCrimeGold(0)
    kFaction.SetPlayerEnemy(false)
    Game.GetPlayer().StopCombatAlarm()

    ; --- Watchdog so an interrupted trial can never wedge the system forever.
    RegisterForSingleUpdateGameTime(fWatchdogGameHours)

    ; --- Run the trial on its own thread. The dialogue fragment must return
    ;     immediately: blocking it would hang the dialogue menu.
    RegisterForSingleUpdate(0.5)
EndFunction

; ---------------------------------------------------------------------------
; MAIN FLOW
; ---------------------------------------------------------------------------

Event OnUpdate()
    if iTrialState == 10
        RunTrial()
    endif
EndEvent

Function RunTrial()
    ; --- 1. Teleport -------------------------------------------------------
    if !MovePlayerToTrialPosition()
        Log("ABORT: teleport to Dragonsreach failed")
        ShowFailureMessage()
        AbortTrial("failed teleport")
        return
    endif
    iTrialState = 20
    Log("Player moved to Dragonsreach")

    ; --- 2. Guards ---------------------------------------------------------
    SpawnTrialGuards()
    iTrialState = 30
    Log("Trial guards initialized")

    ; --- 3. Text-only exchange with the Jarl -------------------------------
    iTrialState = 40
    Int iDefense = 0
    if WT_MsgTrialOpening != None
        iDefense = WT_MsgTrialOpening.Show()
    endif
    Log("Defense selected (roleplay only, ignored by verdict): " + iDefense)

    if WT_MsgJarlDeliberates != None
        WT_MsgJarlDeliberates.Show()
    endif

    ; --- 4. Verdict: one exact 50/50 roll, no modifiers of any kind --------
    iTrialState = 50
    Float fRoll = Utility.RandomFloat(0.0, 1.0)
    Log("Random roll: " + fRoll)

    iTrialState = 60
    if fRoll < 0.5
        Log("Verdict: NOT GUILTY")
        ResolveNotGuilty()
    else
        Log("Verdict: GUILTY")
        ResolveGuilty()
    endif
EndFunction

; ---------------------------------------------------------------------------
; VERDICT RESOLUTION
; ---------------------------------------------------------------------------

Function ResolveNotGuilty()
    ; The held bounty is discarded, never restored.
    iStoredBounty = 0

    if ActiveCrimeFaction != None
        ActiveCrimeFaction.SetCrimeGold(0)
        ActiveCrimeFaction.SetPlayerEnemy(false)

        Int iRemaining = ActiveCrimeFaction.GetCrimeGold()
        if iRemaining > 0
            ; Violent bounty can survive SetCrimeGold on some setups. Clear it
            ; the vanilla way, taking no gold and sending nobody to jail.
            Log("WARNING: bounty still " + iRemaining + " - clearing via PlayerPayCrimeGold")
            ActiveCrimeFaction.PlayerPayCrimeGold(false, false)
        endif
    endif

    Actor kPlayer = Game.GetPlayer()
    kPlayer.StopCombatAlarm()

    Log("Whiterun bounty cleared - player keeps all belongings")

    if WT_MsgVerdictNotGuilty != None
        WT_MsgVerdictNotGuilty.Show()
    endif

    ; Guards go away, player is simply left standing in Dragonsreach.
    CleanupGuards()
    ResetTrialState("acquitted")
EndFunction

Function ResolveGuilty()
    if WT_MsgVerdictGuilty != None
        WT_MsgVerdictGuilty.Show()
    endif

    ; Remove the trial dressing BEFORE the jail handoff so nothing of ours is
    ; still standing in Dragonsreach once vanilla takes over.
    CleanupGuards()

    if ActiveCrimeFaction == None
        Log("ABORT: no crime faction for jail handoff")
        ShowFailureMessage()
        ResetTrialState("guilty but no faction")
        return
    endif

    ; Restore the exact original bounty so the vanilla sentence is the same one
    ; the player would have served by surrendering to the guard.
    ActiveCrimeFaction.SetCrimeGold(iStoredBounty)
    Log("Bounty restored for sentencing: " + iStoredBounty)

    Actor kPlayer = Game.GetPlayer()
    Cell kCellBefore = kPlayer.GetParentCell()

    ; Vanilla Whiterun imprisonment. Identical to the vanilla surrender result:
    ; inventory confiscated to the evidence chest, real jail, vanilla sentence,
    ; vanilla escape/jailbreak behaviour from here on.
    Log("Handing player to vanilla Whiterun jail (SendPlayerToJail)")
    ActiveCrimeFaction.SendPlayerToJail(true, true)

    Utility.Wait(3.0)

    ; --- Verify the handoff actually happened.
    Cell kCellAfter = kPlayer.GetParentCell()
    if kCellAfter == kCellBefore && ActiveCrimeFaction.GetCrimeGold() == iStoredBounty
        ; Player did not move and the bounty is untouched: jail did not take.
        ; Leave the bounty standing so ordinary guards can arrest normally,
        ; and get out of the way.
        Log("WARNING: jail handoff could not be confirmed - reverting to normal wanted state")
        ShowFailureMessage()
    else
        Log("Vanilla jail handoff complete")
    endif

    iStoredBounty = 0
    ResetTrialState("imprisoned")
EndFunction

; ---------------------------------------------------------------------------
; TELEPORT
; ---------------------------------------------------------------------------

Bool Function MovePlayerToTrialPosition()
    Actor kPlayer = Game.GetPlayer()
    ObjectReference kDest = WT_TrialPlayerMarker

    if kDest != None
        kPlayer.MoveTo(kDest)
    else
        ; Fallback: stand the player in front of whichever Jarl is in office.
        Actor kJarl = GetCurrentJarl()
        if kJarl == None
            Log("No trial marker and no Jarl reference available")
            return false
        endif
        Log("Trial marker missing - falling back to an offset from the Jarl")
        kPlayer.MoveTo(kJarl, 0.0, 220.0, 0.0)
        kDest = kJarl
    endif

    Utility.Wait(1.0)

    ; Confirm we actually arrived. A silently failed MoveTo would otherwise
    ; leave the player in the street being tried by nobody.
    if kPlayer.GetParentCell() != kDest.GetParentCell()
        return false
    endif

    return true
EndFunction

Actor Function GetCurrentJarl()
    if JarlBalgruufRef != None && !JarlBalgruufRef.IsDead() && !JarlBalgruufRef.IsDisabled()
        return JarlBalgruufRef
    endif
    if VignarGraymaneRef != None && !VignarGraymaneRef.IsDead() && !VignarGraymaneRef.IsDisabled()
        return VignarGraymaneRef
    endif
    return None
EndFunction

; ---------------------------------------------------------------------------
; TEMPORARY TRIAL GUARDS
; ---------------------------------------------------------------------------

Function SpawnTrialGuards()
    SpawnedGuards = new ObjectReference[4]

    ; Reuse the arresting guard's own base actor: guaranteed to be a genuine
    ; Whiterun guard, with no hardcoded record IDs.
    ActorBase kBase = None
    if ArrestingGuard != None
        kBase = ArrestingGuard.GetBaseObject() as ActorBase
    endif
    if kBase == None
        kBase = WT_FallbackGuardBase
    endif
    if kBase == None
        Log("WARNING: no guard base available - trial continues without guards")
        return
    endif

    PlaceOneGuard(0, WT_TrialGuardMarker01)
    PlaceOneGuard(1, WT_TrialGuardMarker02)
    PlaceOneGuard(2, WT_TrialGuardMarker03)
    PlaceOneGuard(3, WT_TrialGuardMarker04)
EndFunction

Function PlaceOneGuard(Int aiIndex, ObjectReference akMarker)
    ActorBase kBase = None
    if ArrestingGuard != None
        kBase = ArrestingGuard.GetBaseObject() as ActorBase
    endif
    if kBase == None
        kBase = WT_FallbackGuardBase
    endif
    if kBase == None
        return
    endif

    ObjectReference kSpawnPoint = akMarker
    if kSpawnPoint == None
        ; No marker for this slot: skip it rather than dropping a guard on the
        ; player's head.
        Log("Guard marker " + (aiIndex + 1) + " not set - skipping")
        return
    endif

    Actor kGuard = kSpawnPoint.PlaceActorAtMe(kBase) as Actor
    if kGuard == None
        Log("WARNING: failed to place trial guard " + (aiIndex + 1))
        return
    endif

    ; Stand still, stay peaceful, take no part in combat.
    kGuard.SetActorValue("Aggression", 0)
    kGuard.StopCombatAlarm()
    kGuard.StopCombat()
    kGuard.SetRestrained(true)

    SpawnedGuards[aiIndex] = kGuard
EndFunction

Function CleanupGuards()
    if SpawnedGuards == None
        return
    endif

    Int i = 0
    while i < SpawnedGuards.Length
        ObjectReference kRef = SpawnedGuards[i]
        if kRef != None
            Actor kGuard = kRef as Actor
            if kGuard != None
                kGuard.SetRestrained(false)
                kGuard.StopCombat()
            endif
            kRef.Disable()
            kRef.Delete()
            SpawnedGuards[i] = None
        endif
        i += 1
    endwhile

    Log("Trial guards dismissed")
EndFunction

; ---------------------------------------------------------------------------
; ABORT / RESET / RECOVERY
; ---------------------------------------------------------------------------

Function AbortTrial(String asReason)
    {Safely unwind a trial that cannot finish. The player is left free, the
     original bounty is put back, and Whiterun goes back to normal - so the
     guards will simply arrest the player again the ordinary way.}

    Log("Aborting trial: " + asReason)

    if ActiveCrimeFaction != None && iStoredBounty > 0
        ActiveCrimeFaction.SetCrimeGold(iStoredBounty)
        ActiveCrimeFaction.SetPlayerEnemy(false)
        Log("Original bounty restored: " + iStoredBounty)
    endif

    iStoredBounty = 0
    CleanupGuards()
    ResetTrialState("aborted")
EndFunction

Function ResetTrialState(String asReason)
    {Return the system to a clean idle state so a future Whiterun crime can
     start a brand new trial.}

    UnregisterForUpdate()
    UnregisterForUpdateGameTime()

    iTrialState = 0
    iStoredBounty = 0
    ActiveCrimeFaction = None
    ArrestingGuard = None
    SpawnedGuards = new ObjectReference[4]
    SetTrialActiveGlobal(0)

    Log("Trial system reset (" + asReason + ")")
EndFunction

Function ResetTrialSystem()
    {Manual recovery hook. From the console:
       cqf WT_TrialControllerQuest ResetTrialSystem}
    Log("Manual reset requested")
    AbortTrial("manual reset")
EndFunction

Function SetTrialActiveGlobal(Int aiValue)
    if WT_TrialActive != None
        WT_TrialActive.SetValue(aiValue as Float)
    endif
EndFunction

Function ShowFailureMessage()
    if WT_MsgTrialFailed != None
        WT_MsgTrialFailed.Show()
    endif
EndFunction

; ---------------------------------------------------------------------------
; INTERRUPTION HANDLERS - called from WT_TrialPlayerAliasScript
; ---------------------------------------------------------------------------

Function OnGameLoaded()
    {A save made mid-trial cannot resume a blocking message box, so the safe
     answer is to unwind rather than leave the player stranded.}
    if iTrialState != 0
        Log("Save/load detected during a trial - unwinding")
        AbortTrial("game loaded mid-trial")
    endif
EndFunction

Function OnPlayerDied()
    if iTrialState != 0
        Log("Player died during a trial - unwinding")
        AbortTrial("player death")
    endif
EndFunction

Event OnUpdateGameTime()
    {Watchdog. If a trial is somehow still open hours later, force it closed.}
    if iTrialState != 0
        Log("Watchdog fired - trial never completed")
        AbortTrial("watchdog timeout")
    endif
EndEvent
