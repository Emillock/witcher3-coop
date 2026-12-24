// Scenarios for a co-op game that is interrupted and goes on: a member that leaves and joins again (party_rejoin),
// a save loaded on either side (save_reload), and a server that goes away and comes back (server_restart).

// The n-th active quest with a usable tag, counted from 0: both bots load one save, so both mean the same quest.
function W3T_ActiveQuestAt(n : int) : CJournalQuest
{
    var manager : CWitcherJournalManager;
    var quests : array<CJournalBase>;
    var journalQuest : CJournalQuest;
    var i, found : int;

    manager = theGame.GetJournalManager();
    manager.GetActivatedOfType('CJournalQuest', quests);
    for(i = 0; i < quests.Size(); i += 1)
    {
        journalQuest = (CJournalQuest)quests[i];
        if(journalQuest && manager.GetEntryStatus(journalQuest) == JS_Active && IsNameValid(journalQuest.GetUniqueScriptTag()))
        {
            if(found == n)
            {
                return journalQuest;
            }
            found += 1;
        }
    }
    return NULL;
}

function W3T_InactiveObjective() : CJournalQuestObjective
{
    var manager : CWitcherJournalManager;
    var quests, phases, objectives : array<CJournalBase>;
    var i, j, k : int;

    manager = theGame.GetJournalManager();
    manager.GetActivatedOfType('CJournalQuest', quests);
    for(i = 0; i < quests.Size(); i += 1)
    {
        if(manager.GetEntryStatus(quests[i]) != JS_Active)
        {
            continue;
        }
        phases.Clear();
        manager.GetAllChildren(quests[i], phases);
        for(j = 0; j < phases.Size(); j += 1)
        {
            objectives.Clear();
            manager.GetAllChildren(phases[j], objectives);
            for(k = 0; k < objectives.Size(); k += 1)
            {
                if((CJournalQuestObjective)objectives[k] && manager.GetEntryStatus(objectives[k]) == JS_Inactive
                    && IsNameValid(objectives[k].GetUniqueScriptTag()))
                {
                    return (CJournalQuestObjective)objectives[k];
                }
            }
        }
    }
    return NULL;
}

function W3T_TrackedTag() : name
{
    if(!theGame.GetJournalManager().GetTrackedQuest())
    {
        return '';
    }
    return theGame.GetJournalManager().GetTrackedQuest().GetUniqueScriptTag();
}

function W3T_FailNow(why : string)
{
    W3T_Log("FAIL " + why);
    W3T_Quit(1);
}

// party_rejoin, leader: tracks one quest throughout; is paid a reward while the member is away, and another one once
// it is back.
function W3T_RejoinLeader(bot : W3T_Bot, coop : r_CoopEnemies) : bool
{
    var t : float;

    t = bot.ElapsedS() - bot.scenarioTime;
    if(bot.scenarioCount == 0)
    {
        theGame.GetJournalManager().SetTrackedQuest(W3T_ActiveQuestAt(0));
        W3T_Log("REJOIN leader tracks " + NameToString(W3T_TrackedTag()));
        bot.scenarioCount = 1;
    }
    else if(bot.scenarioCount == 1 && coop.GetRole() == 1)
    {
        W3T_Log("REJOIN leader: the member is here");
        bot.scenarioCount = 2;
    }
    else if(bot.scenarioCount == 2 && coop.GetRole() == 0)
    {
        coop.GiveRewardForTest(W3T_RewardShared());
        W3T_Log("REJOIN leader was paid " + NameToString(W3T_RewardShared()) + " while the member was away");
        bot.scenarioCount = 3;
    }
    else if(bot.scenarioCount == 3 && coop.GetRole() == 1)
    {
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 4;
    }
    else if(bot.scenarioCount == 4 && t >= 6)
    {
        coop.GiveRewardForTest(W3T_RewardBoth());
        W3T_Log("REJOIN leader was paid " + NameToString(W3T_RewardBoth()) + " with the member back");
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 5;
    }
    return bot.scenarioCount == 5 && t >= 8;
}

// party_rejoin, member: joins, leaves, tracks a quest of its own, joins again. The leader's quest must be the tracked
// one again, the reward paid meanwhile must not come, and the one paid after must.
function W3T_RejoinMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, leader : r_RemotePlayer) : bool
{
    var t : float;
    var wanted : name;

    t = bot.ElapsedS() - bot.scenarioTime;
    wanted = W3T_ActiveQuestAt(0).GetUniqueScriptTag();
    if(bot.scenarioCount == 0)
    {
        if(bot.ElapsedS() < 8)
        {
            return false;
        }
        theGame.GetJournalManager().SetTrackedQuest(W3T_ActiveQuestAt(1));
        client.joinParty(leader.username);
        bot.scenarioCount = 1;
        bot.scenarioTime = bot.ElapsedS();
        return false;
    }
    W3T_Log("REJOIN member step=" + bot.scenarioCount + " tracked=" + NameToString(W3T_TrackedTag()) + " wanted=" + NameToString(wanted)
        + " applied=" + coop.trackedApplied + " rewards=" + coop.rewardsApplied + " last=" + NameToString(coop.lastRewardApplied)
        + " crowns=" + thePlayer.GetMoney());
    if(bot.scenarioCount == 1)
    {
        if(W3T_TrackedTag() == wanted && t >= 4)
        {
            client.leaveParty();
            theGame.GetJournalManager().SetTrackedQuest(W3T_ActiveQuestAt(1));
            bot.scenarioValue = thePlayer.GetMoney();
            bot.scenarioCount = 2;
            bot.scenarioTime = bot.ElapsedS();
        }
        else if(t > 20)
        {
            W3T_FailNow("the leader's quest never became the tracked one, so rejoining measures nothing");
        }
    }
    else if(bot.scenarioCount == 2 && t >= 6)
    {
        client.joinParty(leader.username);
        bot.scenarioCount = 3;
        bot.scenarioTime = bot.ElapsedS();
    }
    else if(bot.scenarioCount == 3)
    {
        if(thePlayer.GetMoney() != (int)bot.scenarioValue)
        {
            W3T_FailNow("the member was paid " + (thePlayer.GetMoney() - (int)bot.scenarioValue)
                + " crowns its leader earned while it was away");
        }
        else if(coop.rewardsApplied == 1 && coop.lastRewardApplied == W3T_RewardBoth() && W3T_TrackedTag() == wanted)
        {
            W3T_Log("REJOIN member is back on the leader's quest and paid only for what came after");
            return true;
        }
        else if(t > 25)
        {
            W3T_FailNow("after joining again: tracked " + NameToString(W3T_TrackedTag()) + ", rewards " + coop.rewardsApplied);
        }
    }
    return false;
}

// save_reload, leader: is paid a reward and reaches an objective with the member in the party; when the member has
// died and is back, dies itself. Its save knows nothing of the objective, so it may not go on telling the member of it.
function W3T_ReloadLeader(bot : W3T_Bot, coop : r_CoopEnemies, players : array<r_RemotePlayer>) : bool
{
    var objective : CJournalQuestObjective;
    var t : float;
    var alive : bool;

    t = bot.ElapsedS() - bot.scenarioTime;
    alive = true;
    if(players.Size() > 0)
    {
        alive = players[0].isAlive;
    }
    W3T_Log("RELOAD leader step=" + bot.scenarioCount + " role=" + coop.GetRole() + " memberAlive=" + alive + " objective="
        + coop.JournalStatusOf(bot.scenarioName) + " sent=" + coop.JournalRecorded(bot.scenarioName));
    if(bot.scenarioCount == 0 && coop.GetRole() == 1)
    {
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 1;
    }
    else if(bot.scenarioCount == 1 && t >= 4)
    {
        objective = W3T_InactiveObjective();
        bot.scenarioName = objective.GetUniqueScriptTag();
        theGame.GetJournalManager().ActivateEntry(objective, JS_Active, true, true);
        coop.GiveRewardForTest(W3T_RewardShared());
        W3T_Log("RELOAD leader was paid and reached " + NameToString(bot.scenarioName));
        bot.scenarioCount = 2;
    }
    else if(bot.scenarioCount == 2 && !alive)
    {
        bot.scenarioCount = 3;
    }
    else if(bot.scenarioCount == 3 && alive)
    {
        W3T_Log("RELOAD leader: the member is back");
        FactsAdd("w3t_reload_fact", 2);   // a quest's mark that its save knows nothing of
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 4;
    }
    else if(bot.scenarioCount == 4 && t >= 20)
    {
        if(!coop.JournalRecorded(bot.scenarioName))
        {
            W3T_FailNow("the objective was not in the change list before the reload, so its absence would say nothing");
            return false;
        }
        W3T_Log("RELOAD leader dies");
        bot.scenarioCount = 5;
        thePlayer.SetImmortalityMode(AIM_None, AIC_Cheat, true);
        thePlayer.SetImmortalityMode(AIM_None, AIC_Default, true);
        thePlayer.Kill('W3T', true);
    }
    else if(bot.scenarioCount == 5 && thePlayer.IsAlive())
    {
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 6;
    }
    else if(bot.scenarioCount == 6 && t >= 5 && coop.GetRole() == 1)
    {
        if(coop.JournalStatusOf(bot.scenarioName) > 0)
        {
            W3T_FailNow("the save the leader woke in has the objective, so this measures nothing");
            return false;
        }
        if(coop.JournalRecorded(bot.scenarioName))
        {
            W3T_FailNow("the leader still sends " + NameToString(bot.scenarioName) + ", which its save has not reached");
            return false;
        }
        if(FactsQuerySum("w3t_reload_fact") != 0)
        {
            W3T_FailNow("the save the leader woke in has the fact, so this measures nothing");
            return false;
        }
        W3T_Log("RELOAD leader sends nothing of the game it abandoned");
        bot.scenarioCount = 7;
    }
    return bot.scenarioCount == 7;
}

// save_reload, member: gets the leader's reward, dies and wakes in a save from before it. The reward must come back,
// once, and the objective too (scenarioValue: the crowns the save has).
function W3T_ReloadMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, players : array<r_RemotePlayer>) : bool
{
    var t : float;
    var more : int;

    t = bot.ElapsedS() - bot.scenarioTime;
    if(bot.scenarioCount == 0)
    {
        if(players.Size() > 0 && bot.ElapsedS() >= 8)
        {
            bot.scenarioValue = thePlayer.GetMoney();
            client.joinParty(players[0].username);
            bot.scenarioCount = 1;
        }
        return false;
    }
    more = thePlayer.GetMoney() - (int)bot.scenarioValue;
    W3T_Log("RELOAD member step=" + bot.scenarioCount + " alive=" + thePlayer.IsAlive() + " crowns +" + more + " applied="
        + coop.rewardsApplied + " repaid=" + coop.rewardsRepaid + " objective=" + NameToString(coop.lastJournalApplied));
    if(bot.scenarioCount == 1 && coop.rewardsApplied == 1 && IsNameValid(coop.lastJournalApplied))
    {
        if(more != 90)
        {
            W3T_FailNow("the leader's reward paid " + more + " crowns, not 90");
            return false;
        }
        bot.scenarioName = coop.lastJournalApplied;
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 2;
    }
    else if(bot.scenarioCount == 2 && t >= 3)
    {
        W3T_Log("RELOAD member dies");
        bot.scenarioCount = 3;
        thePlayer.SetImmortalityMode(AIM_None, AIC_Cheat, true);
        thePlayer.SetImmortalityMode(AIM_None, AIC_Default, true);
        thePlayer.Kill('W3T', true);
    }
    else if(bot.scenarioCount == 3 && thePlayer.IsAlive())
    {
        W3T_Log("RELOAD member alive again");
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 4;
    }
    else if(bot.scenarioCount == 4 && more > 90)
    {
        W3T_FailNow("the reward came back more than once: " + more + " crowns");
    }
    else if(bot.scenarioCount == 4 && t >= 12)
    {
        if(more != 90 || coop.rewardsRepaid != 1)
        {
            W3T_FailNow("the reload cost the member its leader's reward: crowns +" + more + ", paid again " + coop.rewardsRepaid);
            return false;
        }
        if(coop.JournalStatusOf(bot.scenarioName) != (int)JS_Active)
        {
            W3T_FailNow("the leader's objective did not come back after the reload");
            return false;
        }
        // a player's record starts empty after a load; without its Gwent version every challenge is refused
        if(!client.gwentProtocolMatches(players[0]))
        {
            W3T_FailNow("the leader's Gwent version is unknown 12 s after the reload");
            return false;
        }
        W3T_Log("RELOAD member has its leader's reward and objective again");
        bot.scenarioCount = 5;
    }
    else if(bot.scenarioCount == 5 && FactsQuerySum("w3t_reload_fact") == 2)
    {
        W3T_Log("RELOAD member has the leader's fact");
        bot.scenarioCount = 6;
    }
    else if(bot.scenarioCount == 6 && players.Size() > 0 && !players[0].isAlive)
    {
        bot.scenarioCount = 7;
    }
    else if(bot.scenarioCount == 7 && players.Size() > 0 && players[0].isAlive)
    {
        W3T_Log("RELOAD member: the leader is back");
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 8;
    }
    else if(bot.scenarioCount == 8 && t >= 15)
    {
        if(FactsQuerySum("w3t_reload_fact") != 0)
        {
            W3T_FailNow("the leader's fact is still here (" + FactsQuerySum("w3t_reload_fact") + ") though its reload took it back");
            return false;
        }
        W3T_Log("RELOAD member let the leader's fact go");
        bot.scenarioCount = 9;
    }
    return bot.scenarioCount == 9;
}

// server_restart, both: once in a party, the harness stops the server for 10 s (run_test.py waits for the leader's
// "HARNESS restart the server") and starts it again with a stranger that takes the leader's player id. Each must hear
// the other again within 15 s, still in the party, and the member its leader's co-op lines too.
function W3T_ServerRestart(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, players : array<r_RemotePlayer>) : bool
{
    var now : float;
    var sequence, role : int;

    now = bot.ElapsedS();
    if(players.Size() > 0)
    {
        sequence = players[0].lastMovementSequence;
    }
    if(sequence != bot.scenarioStep && sequence != 0)
    {
        bot.scenarioStep = sequence;
        bot.scenarioSeenAt = now;   // the other one is heard
    }
    role = coop.GetRole();
    W3T_Log("RESTART step=" + bot.scenarioCount + " id=" + WO_Str(-5) + " role=" + role + " heard "
        + FloatToStringPrec(now - bot.scenarioSeenAt, 1) + " s ago, seq=" + sequence + " journal lines=" + coop.journalMessages);
    if(bot.scenarioCount == 0)
    {
        if(W3T_GetEnv("W3T_ROLE") != "mover" && !client.getInParty() && players.Size() > 0 && now >= 8)
        {
            client.joinParty(players[0].username);
        }
        if(role != 0 && now - bot.scenarioSeenAt < 1.5)
        {
            bot.scenarioCount = 1;
            bot.scenarioTime = now;
        }
    }
    else if(bot.scenarioCount == 1 && now - bot.scenarioTime >= 5)
    {
        if(role == 1)
        {
            W3T_Log("HARNESS restart the server");
        }
        bot.scenarioCount = 2;
    }
    else if(bot.scenarioCount == 2 && now - bot.scenarioSeenAt > 5)
    {
        W3T_Log("RESTART the server is down");
        bot.scenarioCount = 3;
        bot.scenarioMark = coop.journalMessages;
        bot.scenarioFrom.X = bot.scenarioSeenAt;
    }
    else if(bot.scenarioCount == 3 && now - bot.scenarioFrom.X > 40)
    {
        W3T_FailNow("nothing heard from the other player for 40 s: the 10 s without a server cut this one off");
    }
    else if(bot.scenarioCount == 3 && bot.scenarioSeenAt > bot.scenarioFrom.X && now - bot.scenarioSeenAt < 1.5 && role != 0)
    {
        if(role == 1 || coop.journalMessages > bot.scenarioMark + 2)
        {
            W3T_Log("RESTART the other player is back, " + FloatToStringPrec(now - bot.scenarioFrom.X, 1) + " s after it was last heard");
            bot.scenarioCount = 4;
        }
    }
    return bot.scenarioCount == 4;
}
