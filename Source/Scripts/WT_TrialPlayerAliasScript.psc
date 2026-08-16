Scriptname WT_TrialPlayerAliasScript extends ReferenceAlias
{Whiterun Trial - player alias watchdog.

Attach to the PlayerAlias reference alias on WT_TrialControllerQuest.
Its only job is to tell the controller when the world changed underneath a
running trial, so the trial can unwind instead of wedging.}

WT_TrialControllerScript Property Controller Auto
{Point this at WT_TrialControllerQuest.}

Event OnPlayerLoadGame()
    if Controller != None
        Controller.OnGameLoaded()
    endif
EndEvent

Event OnDeath(Actor akKiller)
    if Controller != None
        Controller.OnPlayerDied()
    endif
EndEvent
