// talk_probe (one game): where do the save's quests send Geralt, and what does the person there say? Lists the
// quest map pins, goes to the one whose tag holds W3T_TALK_PIN, talks to whoever there holds W3T_TALK_NPC in a tag
// (else the nearest who will talk) and logs the conversation: its scene, each set of choices, and what the journal
// did. W3T_TALK_PICK lists the choice to take at each set of choices, by index (default 0).

function W3T_TalkTagsStr(actor : CActor) : string
{
    var tags : array<name>;
    var text : string;
    var i : int;

    tags = actor.GetTags();
    for(i = 0; i < tags.Size(); i += 1)
    {
        if(i > 0)
        {
            text += ",";
        }
        text += NameToString(tags[i]);
    }
    return text;
}

function W3T_TalkHasTag(actor : CActor, part : string) : bool
{
    var tags : array<name>;
    var i : int;

    tags = actor.GetTags();
    for(i = 0; i < tags.Size(); i += 1)
    {
        if(StrFindFirst(StrLower(NameToString(tags[i])), StrLower(part)) >= 0)
        {
            return true;
        }
    }
    return false;
}

// the quest pins of this world, logged; returns the position of the first whose tag holds `part`
function W3T_TalkPins(part : string) : Vector
{
    var pins : array<SCommonMapPinInstance>;
    var manager : CCommonMapManager;
    var found : Vector;
    var i : int;

    manager = theGame.GetCommonMapManager();
    pins = manager.GetMapPinInstances(theGame.GetWorld().GetDepotPath());
    W3T_Log("TALK " + pins.Size() + " pins, highlighted=" + NameToString(manager.GetHighlightedMapPinTag()));
    for(i = 0; i < pins.Size(); i += 1)
    {
        if(!manager.IsQuestPinType(pins[i].type))
        {
            continue;
        }
        W3T_Log("TALK pin tag=" + NameToString(pins[i].tag) + " type=" + NameToString(pins[i].type)
            + " at=" + W3T_VecStr(pins[i].position) + " dist="
            + FloatToStringPrec(VecDistance(thePlayer.GetWorldPosition(), pins[i].position), 0));
        if(found.W == 0 && part != "" && StrFindFirst(StrLower(NameToString(pins[i].tag)), StrLower(part)) >= 0)
        {
            found = pins[i].position;
            found.W = 1;
        }
    }
    return found;
}

function W3T_TalkChoicesStr(client : r_MultiplayerClient) : string
{
    var choices : array<SSceneChoice>;
    var text : string;
    var i : int;

    choices = client.getDialogChoices();
    for(i = 0; i < choices.Size(); i += 1)
    {
        text += " [" + i + "] " + choices[i].description + " <" + client.choiceMark(choices[i].description) + ">";
        if(choices[i].disabled)
        {
            text += " (disabled)";
        }
    }
    return text;
}

// the person to talk to near here: one with `part` in a tag, else the nearest who will talk
function W3T_TalkTarget(part : string) : CNewNPC
{
    var actors : array<CActor>;
    var npc, best : CNewNPC;
    var dist, bestDist : float;
    var i : int;

    actors = GetActorsInRange(thePlayer, 30.0, 60, , true);
    for(i = 0; i < actors.Size(); i += 1)
    {
        npc = (CNewNPC)actors[i];
        if(!npc)
        {
            continue;
        }
        dist = VecDistance(thePlayer.GetWorldPosition(), npc.GetWorldPosition());
        W3T_Log("TALK near: " + npc.GetDisplayName() + " tags=" + W3T_TalkTagsStr(npc) + " canTalk=" + npc.CanStartTalk()
            + " dist=" + FloatToStringPrec(dist, 1));
        if(part != "" && W3T_TalkHasTag(npc, part))
        {
            return npc;
        }
        if(part == "" && npc.CanStartTalk() && (!best || dist < bestDist))
        {
            best = npc;
            bestDist = dist;
        }
    }
    return best;
}

// takes choice `index` the way a click does: selected, then accepted
function W3T_TalkPick(index : int)
{
    W3T_DialogModule().OnDialogOptionSelected(index);
    W3T_DialogModule().OnDialogOptionAccepted(index);
}

// talk_probe with W3T_TALK_SCENE="path|input;path|input": plays each scene for up to 15 s and logs, step by step, what
// the game says about it (scenarioStep: the scene, scenarioTime: when it was started, scenarioFlag: it has begun)
function W3T_SceneProbe(bot : W3T_Bot, coop : r_CoopEnemies) : bool
{
    var scenes, one : array<string>;
    var scene : CStoryScene;
    var now : float;

    now = bot.ElapsedS();
    if(now < 8.0)
    {
        return false;
    }
    scenes = W3T_Split(W3T_GetEnv("W3T_TALK_SCENE"), ";");
    if(bot.scenarioStep >= scenes.Size())
    {
        return true;
    }
    if(bot.scenarioTime == 0)
    {
        one = W3T_Split(scenes[bot.scenarioStep], "|");
        scene = (CStoryScene)LoadResource(one[0], true);
        W3T_Log("SCENE plays " + scenes[bot.scenarioStep] + " loaded=" + (bool)scene + " cinematics=" + coop.cinematicsSeen);
        bot.scenarioTime = now;
        bot.scenarioFlag = false;
        if(scene)
        {
            theGame.GetStorySceneSystem().PlayScene(scene, one[1]);
        }
        return false;
    }
    W3T_Log("SCENE at " + FloatToStringPrec(now - bot.scenarioTime, 1) + " s: scene=" + coop.SceneNow() + " playing="
        + theGame.IsDialogOrCutscenePlaying() + " nonGameplay=" + theGame.IsCurrentlyPlayingNonGameplayScene()
        + " inCutscene=" + thePlayer.IsInNonGameplayCutscene() + " cinematics=" + coop.cinematicsSeen + " film=" + coop.InCinematicHere());
    if(coop.SceneNow() != "")
    {
        bot.scenarioFlag = true;
        if(now - bot.scenarioTime > 15.0)
        {
            theGame.GetStorySceneSystem().SendSignal(SSST_Skip, 1);
        }
    }
    if((coop.SceneNow() == "" && (bot.scenarioFlag || now - bot.scenarioTime > 6.0)) || now - bot.scenarioTime > 40.0)
    {
        bot.scenarioStep += 1;
        bot.scenarioTime = 0;
    }
    return false;
}

function W3T_TalkProbe(bot : W3T_Bot, client : r_MultiplayerClient) : bool
{
    var coop : r_CoopEnemies;
    var npc : CNewNPC;
    var picks : array<string>;
    var spot : Vector;
    var choices : string;
    var index : int;
    var now : float;

    coop = client.getCoopEnemies();
    if(W3T_GetEnv("W3T_TALK_SCENE") != "")
    {
        return W3T_SceneProbe(bot, coop);
    }
    now = bot.ElapsedS();
    if(bot.scenarioCount == 3)
    {
        return true;
    }
    if(bot.scenarioCount == 0)
    {
        if(now < 8.0)
        {
            return false;
        }
        W3T_ProbeSnapshot(bot);
        spot = W3T_TalkPins(W3T_GetEnv("W3T_TALK_PIN"));
        if(spot.W == 0)
        {
            W3T_Log("TALK no pin holds '" + W3T_GetEnv("W3T_TALK_PIN") + "'");
            bot.scenarioCount = 3;
            return true;
        }
        bot.scenarioVec = spot;
        thePlayer.Teleport(spot);
        W3T_Log("TALK went to " + W3T_VecStr(spot));
        bot.scenarioCount = 1;
        bot.scenarioTime = now;
        return false;
    }
    if(bot.scenarioCount == 1)
    {
        W3T_HoldAt(bot.scenarioVec);
        if(now - bot.scenarioTime < 12.0)
        {
            return false;
        }
        npc = W3T_TalkTarget(W3T_GetEnv("W3T_TALK_NPC"));
        if(!npc)
        {
            W3T_Log("TALK nobody here to talk to");
            bot.scenarioCount = 3;
            return true;
        }
        spot = npc.GetWorldPosition() + VecFromHeading(npc.GetHeading()) * 1.6;
        thePlayer.TeleportWithRotation(spot, VecToRotation(npc.GetWorldPosition() - spot));
        W3T_Log("TALK talking to " + npc.GetDisplayName() + " tags=" + W3T_TalkTagsStr(npc) + ": PlayDialog="
            + npc.PlayDialog());
        bot.scenarioCount = 2;
        bot.scenarioTime = now;
        bot.scenarioSeenAt = now;
        bot.scenarioStep = 0;
        bot.scenarioText = "";
        return false;
    }

    // 2: in the conversation
    if(now - bot.scenarioActAt >= 1.0)
    {
        bot.scenarioActAt = now;
        W3T_Log("TALK scene=" + coop.SceneNow() + " playing=" + theGame.IsDialogOrCutscenePlaying()
            + " nonGameplay=" + theGame.IsCurrentlyPlayingNonGameplayScene() + " cinematics=" + coop.cinematicsSeen + " choicesActive="
            + client.hasActiveDialogChoices() + " money=" + thePlayer.GetMoney() + " xp="
            + GetWitcherPlayer().levelManager.GetPointsTotal(EExperiencePoint));
    }
    if(client.hasActiveDialogChoices())
    {
        choices = W3T_TalkChoicesStr(client);
        if(choices != bot.scenarioText)
        {
            bot.scenarioText = choices;
            bot.scenarioValue = now;
            W3T_Log("TALK choices:" + choices);
        }
        else if(now - bot.scenarioValue >= 2.5)
        {
            picks = W3T_Split(W3T_GetEnv("W3T_TALK_PICK"), ",");
            index = 0;
            if(bot.scenarioStep < picks.Size())
            {
                index = StringToInt(picks[bot.scenarioStep], 0);
            }
            bot.scenarioStep += 1;
            bot.scenarioText = "";
            W3T_Log("TALK picks [" + index + "]");
            W3T_TalkPick(index);
        }
        bot.scenarioSeenAt = now;
        return false;
    }
    if(coop.SceneNow() != "" || theGame.IsDialogOrCutscenePlaying())
    {
        bot.scenarioSeenAt = now;
        return false;
    }
    if(now - bot.scenarioSeenAt > 12.0 || now - bot.scenarioTime > 150.0)
    {
        W3T_ProbeDiff(bot, "the conversation");
        W3T_Log("TALK done, " + bot.scenarioStep + " choices taken");
        bot.scenarioCount = 3;
        return true;
    }
    return false;
}

// said from the hook itself: the bot's loop stands still while a video plays
@wrapMethod(r_CoopEnemies)
function OnCinematic(on : bool)
{
    if(W3T_Active() && W3T_CurrentScenario() == "talk_probe")
    {
        W3T_Log("SCENE turns into a film: " + on);
    }
    wrappedMethod(on);
}
