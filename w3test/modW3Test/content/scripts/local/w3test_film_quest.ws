// film_quest: one session to record, of a quest played together on the test save. Both players stand by Priscilla
// in the Kingfisher. The host changes the quest it follows; then talks her through the main quest's step while its
// friend's game plays the same scene, waits at the same choices and takes the host's pick. Then both go to the
// Passiflora and do a side quest's step with its scribe the same way, and the host is paid a quest reward.
// Chapters are "FILM chapter <name>"; a moment worth pointing out is "FILM note <text>", which montage.py captions
// on the half of the picture that belongs to whoever logged it. Filming starts at "FILM ready", which both log.
// Usage: run_test.py film_quest --save ManualSave_5258b --size 1248x702 --duration 420 --record 240
//        --record-from "FILM ready"

function W3T_FQNote(text : string)
{
    W3T_Log("FILM note " + text);
}

// the objective whose tag holds `part`, in any quest the journal has (a tag can repeat across quests: give its id)
function W3T_FQObjective(part : string) : CJournalQuestObjective
{
    var manager : CWitcherJournalManager;
    var quests, phases, objectives : array<CJournalBase>;
    var i, j, k : int;

    manager = theGame.GetJournalManager();
    manager.GetActivatedOfType('CJournalQuest', quests);
    for(i = 0; i < quests.Size(); i += 1)
    {
        phases.Clear();
        manager.GetAllChildren(quests[i], phases);
        for(j = 0; j < phases.Size(); j += 1)
        {
            objectives.Clear();
            manager.GetAllChildren(phases[j], objectives);
            for(k = 0; k < objectives.Size(); k += 1)
            {
                if((CJournalQuestObjective)objectives[k]
                    && StrFindFirst(NameToString(objectives[k].GetUniqueScriptTag()), part) >= 0)
                {
                    return (CJournalQuestObjective)objectives[k];
                }
            }
        }
    }
    return NULL;
}

function W3T_FQStatus(journalEntry : CJournalBase) : int
{
    if(!journalEntry)
    {
        return -1;
    }
    return (int)theGame.GetJournalManager().GetEntryStatus(journalEntry);
}

function W3T_FQTrack(part : string)
{
    var objective : CJournalQuestObjective;

    objective = W3T_FQObjective(part);
    if(objective)
    {
        theGame.GetJournalManager().SetTrackedQuest(objective.GetParentQuest());
        W3T_Log("FILM tracks " + GetLocStringById(objective.GetParentQuest().GetTitleStringId()));
    }
    else
    {
        W3T_Log("FILM no objective holds '" + part + "'");
    }
}

function W3T_FQTrackedTitle() : string
{
    var tracked : CJournalQuest;

    tracked = theGame.GetJournalManager().GetTrackedQuest();
    if(!tracked)
    {
        return "";
    }
    return GetLocStringById(tracked.GetTitleStringId());
}

function W3T_FQPin(part : string) : Vector
{
    var pins : array<SCommonMapPinInstance>;
    var found : Vector;
    var i : int;

    pins = theGame.GetCommonMapManager().GetMapPinInstances(theGame.GetWorld().GetDepotPath());
    for(i = 0; i < pins.Size(); i += 1)
    {
        if(NameToString(pins[i].tag) == part)
        {
            found = pins[i].position;
            found.W = 1;
            return found;
        }
    }
    return found;
}

function W3T_FQFind(part : string) : CNewNPC
{
    var actors : array<CActor>;
    var npc : CNewNPC;
    var i : int;

    actors = GetActorsInRange(thePlayer, 30.0, 80, , true);
    for(i = 0; i < actors.Size(); i += 1)
    {
        npc = (CNewNPC)actors[i];
        if(npc && W3T_TalkHasTag(npc, part))
        {
            return npc;
        }
    }
    return NULL;
}

// in front of the person, `side` metres to one side, facing them
function W3T_FQStandBy(npc : CNewNPC, ahead : float, side : float)
{
    var spot : Vector;

    spot = npc.GetWorldPosition() + VecFromHeading(npc.GetHeading()) * ahead
        + VecFromHeading(npc.GetHeading() - 90.0) * side;
    thePlayer.TeleportWithRotation(spot, VecToRotation(npc.GetWorldPosition() - spot));
}

// the member stands at the same choices the leader does
function W3T_FQMemberAtChoices(member : r_RemotePlayer) : bool
{
    return member.menuName == "InCutscene" && member.dialogChoicesActive && member.dialogChoices.Size() > 0;
}

// the leader's side of a conversation: the first choice at the first set, the way out (the last) at any after it,
// each once the member stands at the same choices (or 12 s on). True once the conversation is over.
function W3T_FQConverse(bot : W3T_Bot, client : r_MultiplayerClient, member : r_RemotePlayer, firstPick : string) : bool
{
    var choices : array<SSceneChoice>;
    var index : int;
    var now : float;

    now = bot.ElapsedS();
    if(client.hasActiveDialogChoices())
    {
        bot.scenarioSeenAt = now;
        if(bot.scenarioValue == 0)
        {
            bot.scenarioValue = now;
            bot.scenarioUntil = 0;
        }
        if(bot.scenarioUntil == 0 && W3T_FQMemberAtChoices(member))
        {
            bot.scenarioUntil = now;
            W3T_Log("FILM leader: the member is at the same choices, " + FloatToStringPrec(now - bot.scenarioValue, 1)
                + " s after this game");
        }
        // a moment for the choices to be read, and for "party ready" to be seen once the member is there
        if(now - bot.scenarioValue < 3.0 || (bot.scenarioUntil == 0 && now - bot.scenarioValue < 12.0)
            || (bot.scenarioUntil > 0 && now - bot.scenarioUntil < 2.0))
        {
            return false;
        }
        choices = client.getDialogChoices();
        index = choices.Size() - 1;
        if(bot.scenarioStep == 0)
        {
            index = 0;
            W3T_FQNote(firstPick);
        }
        W3T_Log("FILM leader picks [" + index + "] " + choices[index].description + " memberAtChoices="
            + W3T_FQMemberAtChoices(member));
        bot.scenarioStep += 1;
        bot.scenarioValue = 0;
        W3T_TalkPick(index);
        return false;
    }
    bot.scenarioValue = 0;
    if(client.getCoopEnemies().SceneNow() != "" || theGame.IsDialogOrCutscenePlaying())
    {
        bot.scenarioSeenAt = now;
        return false;
    }
    return now - bot.scenarioSeenAt > 3.0;
}

function W3T_FQNext(bot : W3T_Bot, chapter : string)
{
    bot.scenarioCount += 1;
    bot.scenarioTime = bot.ElapsedS();
    bot.scenarioStep = 0;
    bot.scenarioValue = 0;
    bot.scenarioSeenAt = bot.ElapsedS();
    if(chapter != "")
    {
        W3T_Log("FILM chapter " + chapter);
    }
}

function W3T_FilmQuestLeader(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, member : r_RemotePlayer) : bool
{
    var npc : CNewNPC;
    var spot : Vector;
    var phase : float;

    thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
    phase = bot.ElapsedS() - bot.scenarioTime;
    if(bot.scenarioCount >= 1)
    {
        W3T_HoldAt(bot.scenarioVec);
    }

    // 0: once the party stands, off to the Kingfisher (the member follows on the word)
    if(bot.scenarioCount == 0)
    {
        if(coop.GetRole() != 1 || !member.ghost)
        {
            return false;
        }
        spot = W3T_FQPin("priscilla");
        if(spot.W == 0)
        {
            W3T_Log("FAIL no pin for Priscilla on this save");
            W3T_Quit(2);
            return false;
        }
        bot.scenarioVec = spot;
        thePlayer.Teleport(spot);
        mpghosts_chat("To the Kingfisher.");
        W3T_FQNext(bot, "");
        return false;
    }
    // 1: in front of her once the inn has loaded, then wait for the member to stand beside
    if(bot.scenarioCount == 1)
    {
        if(phase < 12.0)
        {
            return false;
        }
        npc = W3T_FQFind("priscilla");
        if(!npc)
        {
            if(phase > 40.0)
            {
                W3T_Log("FAIL Priscilla is not in the Kingfisher");
                W3T_Quit(2);
            }
            return false;
        }
        if(!bot.scenarioFlag)
        {
            bot.scenarioFlag = true;
            bot.scenarioEntity = npc;
            W3T_FQStandBy(npc, 1.7, 0.0);
            bot.scenarioVec = thePlayer.GetWorldPosition();
        }
        if(!member.ghost || VecDistance(member.ghost.GetWorldPosition(), thePlayer.GetWorldPosition()) > 6.0)
        {
            return false;
        }
        W3T_FilmCamera(npc.GetWorldPosition());
        W3T_Log("FILM ready");
        W3T_FQNext(bot, "");
        return false;
    }
    // 2: filming starts 4 s after both are ready
    if(bot.scenarioCount == 2)
    {
        if(phase >= 9.0)
        {
            W3T_FQNext(bot, "focus");
        }
        return false;
    }
    // 3: focus: the quest the host follows, three times over
    if(bot.scenarioCount == 3)
    {
        if(bot.scenarioStep == 0)
        {
            bot.scenarioStep = 1;
            W3T_FQNote("The host focuses a contract");
            W3T_FQTrack("Talk to Hans 2D2503F4");
        }
        else if(bot.scenarioStep == 1 && phase >= 7.0)
        {
            bot.scenarioStep = 2;
            W3T_FQNote("...then a side quest");
            W3T_FQTrack("Find the scribe in Passiflora");
        }
        else if(bot.scenarioStep == 2 && phase >= 14.0)
        {
            bot.scenarioStep = 3;
            W3T_FQNote("...then the main quest");
            W3T_FQTrack("Report to Priscilla 89DC8665");
        }
        else if(bot.scenarioStep == 3 && phase >= 21.0)
        {
            W3T_FQNext(bot, "main_quest");
        }
        return false;
    }
    // 4: the main quest's step: talk Priscilla through it
    if(bot.scenarioCount == 4)
    {
        npc = (CNewNPC)bot.scenarioEntity;
        W3T_FQNote("The host talks to Priscilla (main quest)");
        W3T_Log("FILM leader talks to Priscilla: PlayDialog=" + npc.PlayDialog());
        bot.scenarioCount = 5;
        bot.scenarioSeenAt = bot.ElapsedS();
        return false;
    }
    if(bot.scenarioCount == 5)
    {
        if(W3T_FQConverse(bot, client, member, "The host picks: 'I have news about Dandelion'"))
        {
            W3T_Log("FILM leader: the conversation is over");
            bot.scenarioCount = 6;
            bot.scenarioTime = bot.ElapsedS();
        }
        return false;
    }
    // 6: a few seconds for the journal to say so, then on to the Passiflora
    if(bot.scenarioCount == 6)
    {
        if(phase >= 7.0)
        {
            spot = W3T_FQPin("sq306_contest_scribe");
            bot.scenarioVec = spot;
            thePlayer.Teleport(spot);
            mpghosts_chat("On to the Passiflora.");
            bot.scenarioFlag = false;
            W3T_FQNext(bot, "travel");
        }
        return false;
    }
    if(bot.scenarioCount == 7)
    {
        if(phase < 12.0)
        {
            return false;
        }
        npc = W3T_FQFind("sq306_contest_scribe");
        if(!npc)
        {
            if(phase > 40.0)
            {
                W3T_Log("FAIL the scribe is not in the Passiflora");
                W3T_Quit(2);
            }
            return false;
        }
        if(!bot.scenarioFlag)
        {
            bot.scenarioFlag = true;
            bot.scenarioEntity = npc;
            W3T_FQStandBy(npc, 1.7, 0.0);
            bot.scenarioVec = thePlayer.GetWorldPosition();
            W3T_FilmCamera(npc.GetWorldPosition());
        }
        if(!member.ghost || VecDistance(member.ghost.GetWorldPosition(), thePlayer.GetWorldPosition()) > 6.0)
        {
            return false;
        }
        W3T_FQNext(bot, "side_quest");
        return false;
    }
    // 8: the side quest's step: focus it, then sign up with the scribe
    if(bot.scenarioCount == 8)
    {
        if(bot.scenarioStep == 0)
        {
            bot.scenarioStep = 1;
            W3T_FQNote("The host focuses the side quest");
            W3T_FQTrack("Find the scribe in Passiflora");
        }
        else if(bot.scenarioStep == 1 && phase >= 5.0)
        {
            npc = (CNewNPC)bot.scenarioEntity;
            W3T_FQNote("...and talks to the scribe");
            W3T_Log("FILM leader talks to the scribe: PlayDialog=" + npc.PlayDialog());
            bot.scenarioStep = 0;
            bot.scenarioCount = 9;
            bot.scenarioSeenAt = bot.ElapsedS();
        }
        return false;
    }
    if(bot.scenarioCount == 9)
    {
        if(W3T_FQConverse(bot, client, member, "The host picks: 'I want to enter the tournament'"))
        {
            W3T_Log("FILM leader: the conversation is over");
            bot.scenarioCount = 10;
            bot.scenarioTime = bot.ElapsedS();
        }
        return false;
    }
    if(bot.scenarioCount == 10)
    {
        if(phase >= 6.0)
        {
            W3T_FQNext(bot, "reward");
        }
        return false;
    }
    // 11: a quest reward, paid to the host
    if(bot.scenarioCount == 11)
    {
        if(bot.scenarioStep == 0)
        {
            bot.scenarioStep = 1;
            bot.scenarioValue = thePlayer.GetMoney();
            W3T_FQNote("The host is paid a quest reward");
            coop.GiveRewardForTest(W3T_RewardShared());
            W3T_Log("FILM leader paid " + NameToString(W3T_RewardShared()) + ": crowns +"
                + (thePlayer.GetMoney() - (int)bot.scenarioValue) + " shared=" + coop.rewardsShared);
        }
        else if(phase >= 10.0)
        {
            mpghosts_chat("Good hunting.");
            W3T_FQNext(bot, "end");
        }
        return false;
    }
    return phase >= 3.0;
}

// The member's watch over its own journal and purse, once a second: what changed here is logged as a note.
// scenarioBones holds what it saw last: 0 Priscilla's objective, 1 its quest, 2 the scribe's objective, 3 the
// objective after it, 4 crowns, 5 experience.
function W3T_FQMemberWatch(bot : W3T_Bot)
{
    var objective : CJournalQuestObjective;
    var seen : array<int>;
    var i, money, xp : int;
    var title : string;

    objective = W3T_FQObjective("Report to Priscilla 89DC8665");
    seen.PushBack(W3T_FQStatus(objective));
    if(objective)
    {
        seen.PushBack(W3T_FQStatus(objective.GetParentQuest()));
    }
    else
    {
        seen.PushBack(-1);
    }
    seen.PushBack(W3T_FQStatus(W3T_FQObjective("Talk to scribe 27B8F66B")));
    seen.PushBack(W3T_FQStatus(W3T_FQObjective("Gather a strong deck 8C104453")));
    money = thePlayer.GetMoney();
    xp = GetWitcherPlayer().levelManager.GetPointsTotal(EExperiencePoint);
    seen.PushBack(money);
    seen.PushBack(xp);

    if(bot.scenarioBones.Size() == seen.Size())
    {
        if(seen[0] == 2 && bot.scenarioBones[0] != 2)
        {
            W3T_FQNote("Objective completed in their journal too");
        }
        if(seen[1] == 2 && bot.scenarioBones[1] != 2)
        {
            W3T_FQNote("Main quest completed for them too");
        }
        if(seen[2] == 2 && bot.scenarioBones[2] != 2)
        {
            W3T_FQNote("Side quest objective completed for them too");
        }
        if(seen[3] == 1 && bot.scenarioBones[3] != 1)
        {
            W3T_FQNote("...and the next objective opens");
        }
        if(seen[4] > bot.scenarioBones[4] || seen[5] > bot.scenarioBones[5])
        {
            W3T_FQNote("Paid here too: +" + (seen[4] - bot.scenarioBones[4]) + " crowns, +"
                + (seen[5] - bot.scenarioBones[5]) + " XP");
        }
    }
    bot.scenarioBones.Clear();
    for(i = 0; i < seen.Size(); i += 1)
    {
        bot.scenarioBones.PushBack(seen[i]);
    }

    title = W3T_FQTrackedTitle();
    if(bot.scenarioText != "" && title != bot.scenarioText)
    {
        W3T_FQNote("Their tracker follows the host's");
    }
    bot.scenarioText = title;
}

// the member's side of a conversation it should be following: logs when the leader's scene plays here, when it
// stands at the same choices, and when the leader's pick is taken here (it never picks itself)
function W3T_FQMemberScene(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, leader : r_RemotePlayer,
    npcTag : string)
{
    var npc : CNewNPC;
    var now : float;

    now = bot.ElapsedS();
    if(leader.inScene && bot.filmSawMounted == 0)
    {
        bot.filmSawMounted = now;      // when the leader's scene was first seen
    }
    if(bot.filmSawMounted > 0 && coop.SceneNow() != "")
    {
        bot.filmRode = true;           // it has been in a scene since the leader's began
    }
    if(coop.sceneFollows > bot.scenarioMark && coop.SceneNow() != "")
    {
        bot.scenarioMark = coop.sceneFollows;
        W3T_FQNote("The host's scene plays here too");
        W3T_Log("FILM member follows " + coop.SceneNow() + " after " + coop.sceneFollowTries + " tries, "
            + FloatToStringPrec(now - bot.filmSawMounted, 1) + " s after the leader's began");
    }
    // a scene that would not follow: the friend walks up and talks to her itself, as a player would
    if(bot.filmSawMounted > 0 && !bot.filmRode && now - bot.filmSawMounted > 10.0 && !bot.filmCalled)
    {
        bot.filmCalled = true;
        npc = W3T_FQFind(npcTag);
        W3T_Log("FILM member: the scene did not follow (" + coop.lastFollowFault + "); talks itself");
        if(npc)
        {
            W3T_FQNote("(their game did not follow; they start the talk themselves)");
            npc.PlayDialog();
        }
    }
    if(client.hasActiveDialogChoices())
    {
        if(!bot.scenarioWindowOn)
        {
            bot.scenarioWindowOn = true;
            bot.filmRideFrom = now;
            bot.scenarioWindows = leader.lastDialogCount;
            W3T_FQNote("The same choices: waiting for the host's pick");
            W3T_Log("FILM member at the choices:" + W3T_TalkChoicesStr(client));
        }
        if(leader.lastDialogCount != bot.scenarioWindows && bot.filmLootFrom == 0)
        {
            bot.filmLootFrom = now;    // when the leader's pick was heard here
        }
    }
    else if(bot.scenarioWindowOn)
    {
        bot.scenarioWindowOn = false;
        if(bot.filmLootFrom > 0)
        {
            W3T_FQNote("The host's pick is taken here");
            W3T_Log("FILM member: the leader's pick was taken here " + FloatToStringPrec(now - bot.filmLootFrom, 1)
                + " s after it was heard");
        }
        else
        {
            W3T_Log("FILM member: the choices closed without the leader's pick");
        }
        bot.filmLootFrom = 0;
    }
    if(!leader.inScene && coop.SceneNow() == "")
    {
        bot.filmSawMounted = 0;
        bot.filmCalled = false;
        bot.filmRode = false;
    }
}

// who the member stands by: Priscilla until the leader sends it on, then the scribe
function W3T_FQPlace(bot : W3T_Bot) : string
{
    if(bot.scenarioCount <= 2)
    {
        return "priscilla";
    }
    return "sq306_contest_scribe";
}

function W3T_FilmQuestMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, leader : r_RemotePlayer) : bool
{
    var npc : CNewNPC;
    var spot : Vector;
    var now : float;
    var where : string;

    thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
    now = bot.ElapsedS();
    if(!client.getInParty())
    {
        if(leader.ghost && !bot.scenarioFlag && now > 15.0)
        {
            bot.scenarioFlag = true;
            W3T_Log("PARTY join " + leader.username);
            client.joinParty(leader.username);
        }
        return false;
    }
    if(bot.scenarioCount >= 1)
    {
        W3T_HoldAt(bot.scenarioVec);
    }

    // the leader's word sends it after them; where it stands is found again in its own world
    where = "";
    if(bot.scenarioCount == 0 && StrFindFirst(leader.lastChat, "Kingfisher") >= 0)
    {
        where = "priscilla";
    }
    if(bot.scenarioCount == 2 && StrFindFirst(leader.lastChat, "Passiflora") >= 0)
    {
        where = "sq306_contest_scribe";
    }
    if(where != "")
    {
        spot = W3T_FQPin(where);
        bot.scenarioVec = spot;
        thePlayer.Teleport(spot + Vector(1.5, 1.0, 0));
        W3T_Log("FILM member goes to " + where);
        bot.scenarioCount += 1;
        bot.scenarioTime = now;
        bot.scenarioFlag2 = false;
        return false;
    }
    // 1 and 3: once the place has loaded, beside the leader in front of the person, facing them
    if(bot.scenarioCount == 1 || bot.scenarioCount == 3)
    {
        if(now - bot.scenarioTime < 12.0)
        {
            return false;
        }
        npc = W3T_FQFind(W3T_FQPlace(bot));
        if(!npc)
        {
            return false;
        }
        W3T_FQStandBy(npc, 1.9, 1.5);
        bot.scenarioVec = thePlayer.GetWorldPosition();
        W3T_FilmCamera(npc.GetWorldPosition());
        if(bot.scenarioCount == 1)
        {
            W3T_Log("FILM ready");
            W3T_FQMemberWatch(bot);
        }
        bot.scenarioCount += 1;
        return false;
    }
    if(bot.scenarioCount < 2)
    {
        return false;
    }

    if(now - bot.scenarioActAt >= 1.0)
    {
        bot.scenarioActAt = now;
        W3T_FQMemberWatch(bot);
    }
    W3T_FQMemberScene(bot, client, coop, leader, W3T_FQPlace(bot));
    if(StrFindFirst(leader.lastChat, "Good hunting") >= 0)
    {
        if(bot.scenarioFlag2)
        {
            return now - bot.scenarioUntil > 3.0;
        }
        bot.scenarioFlag2 = true;
        bot.scenarioUntil = now;
    }
    return false;
}
