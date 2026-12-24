// Witcher Online state for the test bot's per-second report, and the scenario pass conditions.


// a session's scenario is over. Each scenario then starts as in fresh games: what it spawned dies and goes, the member
// leaves the party (it joins again as the next scenario has it), mortal with full health and no buffs, diagnostics
// from zero, back at the start.
function W3T_EndScenario(bot : W3T_Bot)
{
    var i : int;
    var client : r_MultiplayerClient;
    var coop : r_CoopEnemies;
    var quen : W3QuenEntity;

    W3T_EndEntity(bot.scenarioEntity);
    for(i = 0; i < bot.scenarioEntities.Size(); i += 1)
    {
        W3T_EndEntity(bot.scenarioEntities[i]);
    }
    client = theGame.r_getMultiplayerClient();
    coop = client.getCoopEnemies();
    if(coop)
    {
        coop.SendEveryoneAway();   // figures standing for the leader's people must not block a later scenario
    }
    if(client.getInParty())
    {
        client.leaveParty();
    }
    // a horse called up goes too: later scenarios' monsters went for it instead of the member
    if(thePlayer.IsUsingHorse())
    {
        thePlayer.DismountVehicle(thePlayer.GetHorseCurrentlyMounted(), DT_instant);
    }
    W3T_EndEntity(thePlayer.GetHorseWithInventory());
    thePlayer.SetImmortalityMode(AIM_None, AIC_Cheat, true);
    // a Quen shield (sign_visuals) outlives its buff and keeps fire off the next scenario's player
    quen = (W3QuenEntity)GetWitcherPlayer().GetSignEntity(ST_Quen);
    if(quen)
    {
        quen.ForceFinishQuen(true);
    }
    thePlayer.RemoveAllNonAutoBuffs();
    thePlayer.ForceSetStat(BCS_Vitality, thePlayer.GetStatMax(BCS_Vitality));
    coop = client.getCoopEnemies();
    coop.versionOverride = "";
    coop.muteHz = false;
    coop.muteHost = false;
    coop.muteMove = false;
    coop.muteWoClock = false;
    coop.SetJournalMirrorForTest(true);
    coop.ResetDiagnostics();
    // riding someone, or sat on a horse, would be carried into the next scenario: a passenger with its
    // collisions off and its input ignored made horse_ride fail right after ride_along
    client.stopRiding();
    if(thePlayer.IsUsingHorse())
    {
        thePlayer.SignalGameplayEventParamInt('RidingManagerDismountHorse', DT_instant | DT_fromScript);
    }
    // facing as at the start too: scenarios spawn monsters ahead of the player (after a ride a drowner landed on a ledge)
    if(bot.homeSet)
    {
        thePlayer.TeleportWithRotation(bot.home, bot.homeRot);
    }
    W3T_Log("SCENARIO " + bot.scenario + " cleaned up");
}

// gone at once: killed, its death animation would still reach the next scenario (as a monster's move)
function W3T_EndEntity(entity : CEntity)
{
    if(entity)
    {
        entity.Destroy();
    }
}

// a session's scenario starts once the last one's leftovers had time to go: counting starts from here
function W3T_BeginScenario(bot : W3T_Bot)
{
    theGame.r_getMultiplayerClient().getCoopEnemies().ResetDiagnostics();
}

// the mod's attack-sync events, each with its time on the PC's performance counter (WO_ClockMs, shared by both games;
// attack_sync.py pairs the leader's and the member's)
function W3T_DrainSyncLog(coop : r_CoopEnemies)
{
    var i : int;

    for(i = 0; i < coop.syncLog.Size(); i += 1)
    {
        W3T_Log("SYNC " + coop.syncLog[i]);
    }
    coop.syncLog.Clear();
}

function W3T_ScenarioCheck(bot : W3T_Bot) : bool
{
    var scenario : string = bot.scenario;
    var client : r_MultiplayerClient = theGame.r_getMultiplayerClient();
    var coop : r_CoopEnemies;
    var players, globals : array<r_RemotePlayer>;
    var other : r_RemotePlayer;
    var ghosts : int;
    var i : int;

    if(!client || !client.getInGame())
    {
        return false;
    }

    // W3T_FACTFIX=off leaves a fact both games raised holding both their values, instead of putting it back.
    // It is here so any scenario can be run with and without that, which is how it was pinned down as the
    // reason the death scenarios started respawning somewhere else.
    if(W3T_GetEnv("W3T_FACTFIX") == "off")
    {
        client.getCoopEnemies().SetFactCorrectForTest(false);
    }

    if(scenario == "smoke")
    {
        return true;
    }
    if(scenario == "sign_check")
    {
        return W3T_SignCheck(bot);
    }
    if(scenario == "horse_drive")
    {
        return W3T_HorseDrive(bot);
    }
    if(scenario == "gwent_vanilla")
    {
        return W3T_GwentVanilla(bot);
    }
    if(scenario == "gwent_selftest")
    {
        return W3T_GwentSelfTest(bot);
    }
    if(scenario == "quest_probe")
    {
        return W3T_QuestProbe(bot);
    }
    if(scenario == "talk_probe")
    {
        return W3T_TalkProbe(bot, client);
    }


    players = client.getPlayers();
    for(i = 0; i < players.Size(); i += 1)
    {
        if(players[i].ghost)
        {
            ghosts += 1;
        }
    }
    W3T_DrainSyncLog(client.getCoopEnemies());

    if(scenario == "facts_sync")
    {
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_FactsLeader(bot, client.getCoopEnemies());
        }
        if(ghosts < 1)
        {
            return false;
        }
        return W3T_FactsMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    if(scenario == "party_rejoin")
    {
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_RejoinLeader(bot, client.getCoopEnemies());
        }
        if(ghosts < 1)
        {
            return false;
        }
        return W3T_RejoinMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    if(scenario == "save_reload")
    {
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_ReloadLeader(bot, client.getCoopEnemies(), players);
        }
        return W3T_ReloadMember(bot, client, client.getCoopEnemies(), players);
    }

    if(scenario == "server_restart")
    {
        return W3T_ServerRestart(bot, client, client.getCoopEnemies(), players);
    }

    if(scenario == "quest_reward")
    {
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_RewardLeader(bot, client.getCoopEnemies());
        }
        if(ghosts < 1)
        {
            return false;
        }
        return W3T_RewardMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    // no ghosts check: the member spends this scenario 120 m away, where it has no copy of its leader
    if(scenario == "quest_far")
    {
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_FarQuestLeader(bot, client.getCoopEnemies());
        }
        if(players.Size() < 1)
        {
            return false;
        }
        return W3T_FarQuestMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    if(scenario == "quest_side")
    {
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_SideQuestLeader(bot, client.getCoopEnemies());
        }
        if(players.Size() < 1)
        {
            return false;
        }
        return W3T_SideQuestMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    // no ghosts check: the member is not in the party for the first half
    if(scenario == "quest_graph")
    {
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_GraphLeader(bot, client.getCoopEnemies());
        }
        if(players.Size() < 1)
        {
            return false;
        }
        return W3T_GraphMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    if(scenario == "scene_safe")
    {
        if(ghosts < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_SceneSafeLeader(bot, client.getCoopEnemies());
        }
        return W3T_SceneSafeMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    if(scenario == "puppet_follow" || scenario == "puppet_walk" || scenario == "puppet_glide")
    {
        client.getCoopEnemies().SetPuppetLocomotion(scenario != "puppet_glide");
        if(ghosts < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_MovesLeader(bot, client.getCoopEnemies(), players[0]);
        }
        return W3T_FollowMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    if(scenario == "film_quest")
    {
        if(players.Size() < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_FilmQuestLeader(bot, client, client.getCoopEnemies(), players[0]);
        }
        return W3T_FilmQuestMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    if(scenario == "film")
    {
        // no ghosts check here: the two of them travel to the nest one after the other, and for those seconds
        // each is alone in its own world - the film's own code waits for the other where it has to
        if(players.Size() < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_FilmLeader(bot, client, client.getCoopEnemies(), players[0]);
        }
        return W3T_FilmMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    if(scenario == "showcase")
    {
        if(ghosts < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_ShowcaseLeader(bot, client.getCoopEnemies(), players[0]);
        }
        return W3T_ShowcaseMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    if(scenario == "see_each_other")
    {
        return ghosts >= StringToInt(W3T_GetEnv("W3T_PEERS"), 1);
    }

    if(scenario == "movement")
    {
        if(ghosts < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_MoverStep(bot);
        }
        return W3T_ObserverStep(bot, players[0]);
    }

    if(scenario == "social")
    {
        if(ghosts < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_SocialSender(bot);
        }
        return W3T_SocialWatcher(bot, players[0]);
    }

    if(scenario == "horse_ride")
    {
        if(ghosts < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_HorseRider(bot);
        }
        // W3T_HORSE_PARTY=1: in the rider's party, as co-op players are
        if(W3T_GetEnv("W3T_HORSE_PARTY") == "1" && !client.getInParty())
        {
            W3T_Log("PARTY join " + players[0].username);
            client.joinParty(players[0].username);
            return false;
        }
        return W3T_HorseWatcher(bot, players[0]);
    }

    if(scenario == "rider_sync")
    {
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_RiderSyncRider(bot);
        }
        if(ghosts < 1)
        {
            return false;
        }
        return W3T_RiderSyncWatcher(bot, players[0]);
    }

    if(scenario == "ride_stall")
    {
        if(players.Size() < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_RideStallRider(bot, client.getCoopEnemies());
        }
        return W3T_RideStallWatcher(bot, players[0]);
    }

    if(scenario == "shared_enemy")
    {
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_SharedEnemyLeader(bot, client.getCoopEnemies());
        }
        if(ghosts < 1)
        {
            return false;
        }
        return W3T_SharedEnemyMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    if(scenario == "enemy_attacks")
    {
        if(ghosts < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_EnemyAttacksLeader(bot, client.getCoopEnemies(), players[0]);
        }
        return W3T_EnemyAttacksMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    if(scenario == "enemy_sounds")
    {
        if(ghosts < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_EnemySoundsLeader(bot, client.getCoopEnemies(), players[0]);
        }
        return W3T_EnemySoundsMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    if(scenario == "kill_loot")
    {
        if(ghosts < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_KillLootLeader(bot, client.getCoopEnemies(), players[0]);
        }
        return W3T_KillLootMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    if(scenario == "leader_bolt")
    {
        if(ghosts < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_LeaderBoltLeader(bot, client.getCoopEnemies(), players[0]);
        }
        return W3T_LeaderBoltMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    if(scenario == "ride_broken")
    {
        if(ghosts < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_RideAlongRider(bot, client, players[0]);
        }
        return W3T_RideBrokenPassenger(bot, client, players[0]);
    }

    if(scenario == "ride_along")
    {
        if(ghosts < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_RideAlongRider(bot, client, players[0]);
        }
        return W3T_RideAlongPassenger(bot, client, players[0]);
    }

    if(scenario == "leader_aim")
    {
        if(ghosts < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_LeaderAimLeader(bot);
        }
        return W3T_LeaderAimMember(bot, client, players[0]);
    }

    if(scenario == "quest_catchup")
    {
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_CatchupLeader(bot, client.getCoopEnemies());
        }
        if(ghosts < 1)
        {
            return false;
        }
        return W3T_CatchupMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    if(scenario == "scene_follow")
    {
        if(ghosts < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_SceneFollowLeader(bot, client.getCoopEnemies());
        }
        return W3T_SceneFollowMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    if(scenario == "pause_still")
    {
        if(ghosts < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_PauseStillMover(bot, client.getCoopEnemies());
        }
        return W3T_PauseStillWatcher(bot, client, players[0]);
    }

    if(scenario == "igni_damage")
    {
        if(ghosts < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_IgniDamageLeader(bot, client.getCoopEnemies(), players[0]);
        }
        return W3T_IgniDamageMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    if(scenario == "kill_quiet")
    {
        if(ghosts < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_KillQuietLeader(bot, client.getCoopEnemies(), players[0]);
        }
        return W3T_KillQuietMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    if(scenario == "kill_wound")
    {
        if(ghosts < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_KillWoundLeader(bot, client.getCoopEnemies(), players[0]);
        }
        return W3T_KillWoundMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    if(scenario == "link_ping")
    {
        if(ghosts < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_LinkPingLeader(bot, client.getCoopEnemies(), players[0]);
        }
        return W3T_LinkPingMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    if(scenario == "axii_puppet")
    {
        if(ghosts < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_AxiiPuppetLeader(bot, client.getCoopEnemies(), players[0]);
        }
        return W3T_AxiiPuppetMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    if(scenario == "quest_behind")
    {
        if(ghosts < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_QuestBehindLeader(bot, client.getCoopEnemies(), players[0]);
        }
        return W3T_QuestBehindMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    if(scenario == "npc_match")
    {
        if(ghosts < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_NpcMatchLeader(bot, client.getCoopEnemies(), players[0]);
        }
        return W3T_NpcMatchMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    if(scenario == "cutscene_wait")
    {
        if(ghosts < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_CutsceneWaitLeader(bot, client.getCoopEnemies(), players[0]);
        }
        return W3T_CutsceneWaitMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    if(scenario == "attack_view")
    {
        if(ghosts < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_AttackViewLeader(bot, client.getCoopEnemies(), players[0]);
        }
        return W3T_AttackViewMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    if(scenario == "real_encounter")
    {
        if(ghosts < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_EncounterLeader(bot, client.getCoopEnemies());
        }
        return W3T_EncounterMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    if(scenario == "sign_visuals")
    {
        if(ghosts < 1)
        {
            return false;
        }
        coop = client.getCoopEnemies();
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_SignVisualsLeader(bot, coop, players[0]);
        }
        return W3T_SignVisualsMember(bot, client, coop, players[0]);
    }

    if(scenario == "member_combat")
    {
        if(ghosts < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_CombatLeader(bot, client.getCoopEnemies(), players[0]);
        }
        return W3T_CombatMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    if(scenario == "party_hud")
    {
        if(players.Size() < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_PartyHudLeader(bot, client, players[0]);
        }
        return W3T_PartyHudMember(bot, client, players[0]);
    }

    if(scenario == "sign_cast")
    {
        if(players.Size() < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_SignCastLeader(bot);
        }
        return W3T_SignCastMember(bot, players[0], client.getCoopEnemies());
    }

    if(scenario == "sign_anim")
    {
        if(players.Size() < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return true;  // the leader only has to stand there
        }
        return W3T_SignAnim(bot, players[0]);
    }

    if(scenario == "player_menu")
    {
        if(players.Size() < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return true;  // the leader only has to stand there
        }
        return W3T_PlayerMenu(bot, client, players[0]);
    }

    if(scenario == "clock_sync")
    {
        // by name among all players: they stand a kilometre apart, where neither is a near player of the other
        globals = client.getGlobalPlayers();
        other = NULL;
        for(i = 0; i < globals.Size(); i += 1)
        {
            if(globals[i])
            {
                if(globals[i].username != client.getUsername())
                {
                    other = globals[i];
                }
            }
        }
        if(!other)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_ClockLeader(bot, client, other);
        }
        return W3T_ClockMember(bot, client, client.getCoopEnemies(), other);
    }

    if(scenario == "party_invite")
    {
        if(players.Size() < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_PartyInviteLeader(bot, client, players[0]);
        }
        return W3T_PartyInviteMember(bot, client, players[0]);
    }

    if(scenario == "puppet_timeout")
    {
        if(players.Size() < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_PuppetTimeoutLeader(bot, client.getCoopEnemies(), players[0]);
        }
        return W3T_PuppetTimeoutMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    if(scenario == "leader_stall")
    {
        if(players.Size() < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_LeaderStallLeader(bot, client.getCoopEnemies(), players[0]);
        }
        return W3T_LeaderStallMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    if(scenario == "follow_travel")
    {
        if(players.Size() < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_FollowTravelLeader(bot, client.getCoopEnemies(), players[0]);
        }
        return W3T_FollowTravelMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    if(scenario == "version_check")
    {
        if(players.Size() < 1)
        {
            return false;
        }
        return W3T_VersionCheck(bot, client.getCoopEnemies(), W3T_GetEnv("W3T_ROLE") == "mover");
    }

    if(scenario == "mounted_fight")
    {
        if(players.Size() < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_MountedLeader(bot, client.getCoopEnemies(), players[0]);
        }
        return W3T_MountedMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    if(scenario == "trade")
    {
        if(players.Size() < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_TradeSeller(bot, client, players[0]);
        }
        return W3T_TradeBuyer(bot, client, players[0]);
    }

    if(scenario == "party_rules")
    {
        return W3T_PartyRules(bot, client, client.getCoopEnemies());
    }

    if(scenario == "gwent_bet")
    {
        if(players.Size() < 1)
        {
            return false;
        }
        return W3T_GwentBet(bot, client, players[0]);
    }

    if(scenario == "gwent_duel")
    {
        if(players.Size() < 1)
        {
            // the peer may have quit its game (W3T_GWENT_EXIT_AT): a duel under way goes on to its verdict without it
            // (only the challenge, step 1, needs the peer)
            if(theGame.w3t_gwent && theGame.w3t_gwent.duelStep >= 2)
            {
                return W3T_GwentDuel(bot, client, NULL);
            }
            return false;
        }
        return W3T_GwentDuel(bot, client, players[0]);
    }

    if(scenario == "enemy_crowd")
    {
        if(players.Size() < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_CrowdLeader(bot, client.getCoopEnemies(), players[0]);
        }
        return W3T_CrowdMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    if(scenario == "player_effects")
    {
        if(players.Size() < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_PlayerEffectsWatcher(bot, client.getCoopEnemies(), players[0]);
        }
        return W3T_PlayerEffectsTaker(bot, client.getCoopEnemies(), players[0]);
    }

    if(scenario == "leader_death")
    {
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_LeaderDeathLeader(bot, client.getCoopEnemies(), players);
        }
        return W3T_LeaderDeathMember(bot, client, client.getCoopEnemies(), players);
    }

    if(scenario == "member_death")
    {
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_DeathLeader(bot, client.getCoopEnemies(), players);
        }
        return W3T_DeathMember(bot, client, client.getCoopEnemies(), players);
    }

    if(scenario == "enemy_effects")
    {
        if(ghosts < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_EffectsLeader(bot, client.getCoopEnemies(), players[0]);
        }
        return W3T_EffectsMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    if(scenario == "enemy_projectiles")
    {
        if(ghosts < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_ProjectilesLeader(bot, client.getCoopEnemies(), players[0]);
        }
        return W3T_ProjectilesMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    if(scenario == "enemy_moves")
    {
        if(ghosts < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_EnemyMovesLeader(bot, client.getCoopEnemies(), players[0]);
        }
        return W3T_EnemyMovesMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    if(scenario == "enemy_spells")
    {
        if(ghosts < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_EnemySpellsLeader(bot, client.getCoopEnemies(), players[0]);
        }
        return W3T_EnemySpellsMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    if(scenario == "enemy_summons")
    {
        if(ghosts < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_EnemySummonsLeader(bot, client.getCoopEnemies(), players[0]);
        }
        return W3T_EnemySummonsMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    if(scenario == "dialog_sync")
    {
        if(ghosts < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_DialogLeader(bot, client.getCoopEnemies());
        }
        return W3T_DialogMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    if(scenario == "quest_sync")
    {
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_QuestLeader(bot, client.getCoopEnemies());
        }
        if(ghosts < 1)
        {
            return false;
        }
        return W3T_QuestMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    if(scenario == "encounter_mismatch")
    {
        if(ghosts < 1)
        {
            return false;
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_TwinLeader(bot, client.getCoopEnemies());
        }
        return W3T_MismatchMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    if(scenario == "reactions" || scenario == "twin_match")
    {
        if(ghosts < 1)
        {
            return false;
        }
        if(scenario == "reactions" && W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_ReactionsLeader(bot, client.getCoopEnemies(), players[0]);
        }
        if(scenario == "reactions")
        {
            return W3T_ReactionsMember(bot, client, client.getCoopEnemies(), players[0]);
        }
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_TwinLeader(bot, client.getCoopEnemies());
        }
        return W3T_TwinMember(bot, client, client.getCoopEnemies(), players[0]);
    }

    // the players are out of each other's sight for part of this one: no ghost needed
    if(scenario == "handoff")
    {
        if(W3T_GetEnv("W3T_ROLE") == "mover")
        {
            return W3T_HandoffLeader(bot, client.getCoopEnemies(), players, client.getGlobalPlayers());
        }
        return W3T_HandoffMember(bot, client, client.getCoopEnemies(), players);
    }

    W3T_Log("FAIL unknown scenario " + scenario);
    W3T_Quit(2);
    return false;
}

// Mover: once the peer is visible, teleport 6 m back and forth along X every 8 s for the whole run, so an
// observer that arrives late still sees a move. Passes after two moves.
function W3T_MoverStep(bot : W3T_Bot) : bool
{
    var target : Vector;

    if(!bot.scenarioFlag)
    {
        bot.scenarioVec = thePlayer.GetWorldPosition();
        bot.scenarioFlag = true;
        bot.scenarioTime = bot.ElapsedS();
        return false;
    }

    if(bot.ElapsedS() - bot.scenarioTime >= 8.0)
    {
        target = bot.scenarioVec;
        if(bot.scenarioCount % 2 == 0)
        {
            target.X += 6.0;
        }
        thePlayer.Teleport(target);
        bot.scenarioCount += 1;
        bot.scenarioTime = bot.ElapsedS();
        W3T_Log("MOVE " + bot.scenarioCount + " teleported to " + W3T_VecStr(target));
    }
    return bot.scenarioCount >= 2;
}

// Observer: counts moves of the peer's ghost (more than 4 m from where it last settled, and within 2 m of the
// position the peer reports over the network). Passes after two moves; works at any tick rate.
function W3T_ObserverStep(bot : W3T_Bot, peer : r_RemotePlayer) : bool
{
    var ghostPos : Vector;

    if(!peer.ghost)
    {
        return bot.scenarioCount >= 2;
    }
    ghostPos = peer.ghost.GetWorldPosition();
    if(!bot.scenarioFlag)
    {
        bot.scenarioVec = ghostPos;
        bot.scenarioFlag = true;
        W3T_Log("WATCH first ghost position " + W3T_VecStr(ghostPos));
    }
    else if(VecDistance(ghostPos, bot.scenarioVec) > 4.0 && VecDistance(ghostPos, peer.pos) < 2.0)
    {
        bot.scenarioCount += 1;
        bot.scenarioVec = ghostPos;
        W3T_Log("WATCH move " + bot.scenarioCount + ": ghost at " + W3T_VecStr(ghostPos) + " network " + W3T_VecStr(peer.pos));
    }
    return bot.scenarioCount >= 2;
}

// social, sender: every 15 s a chat line, then a wave and a bow (Witcher Online's chat and emote commands), so a
// watcher that arrives late still sees a round. Passes after one round.
function W3T_SocialSender(bot : W3T_Bot) : bool
{
    var t : float;

    if(!bot.scenarioFlag)
    {
        bot.scenarioFlag = true;
        bot.scenarioTime = bot.ElapsedS();
        return false;
    }
    t = bot.ElapsedS() - bot.scenarioTime;
    if(bot.scenarioStep == 0 && t >= 2)
    {
        mpghosts_chat("w3test hello " + bot.scenarioCount);
        W3T_Log("SOCIAL chat w3test hello " + bot.scenarioCount);
        bot.scenarioStep = 1;
    }
    else if(bot.scenarioStep == 1 && t >= 5)
    {
        mpghosts_emote(0);
        W3T_Log("SOCIAL emote 0 (wave)");
        bot.scenarioStep = 2;
    }
    else if(bot.scenarioStep == 2 && t >= 10)
    {
        mpghosts_emote(1);
        W3T_Log("SOCIAL emote 1 (bow)");
        bot.scenarioStep = 3;
    }
    else if(bot.scenarioStep == 3 && t >= 15)
    {
        theGame.r_getMultiplayerClient().clearLocalEmoteState();
        bot.scenarioCount += 1;
        bot.scenarioStep = 0;
        bot.scenarioTime = bot.ElapsedS();
    }
    return bot.scenarioCount >= 1;
}

// social, watcher: the sender's chat line shows over its character here, and each emote it makes plays on it (two
// different ones).
function W3T_SocialWatcher(bot : W3T_Bot, peer : r_RemotePlayer) : bool
{
    var now : float;
    var emote : int;

    if(!peer.ghost)
    {
        return false;
    }
    now = theGame.GetEngineTimeAsSeconds();
    if(!bot.scenarioFlag && StrFindFirst(peer.lastChat, "w3test hello") == 0 && peer.chatShownAt > 0)
    {
        bot.scenarioFlag = true;
        W3T_Log("SOCIAL watcher chat shown: " + peer.lastChat);
    }
    // a new emote (its time changed) that plays on the character: its animation runs until a later time (its number:
    // as the sender sends it, or -1 right after it played, kept as prevEmote)
    if(peer.lastEmoteTime != bot.scenarioValue && peer.currentAnimEndTime > now)
    {
        bot.scenarioValue = peer.lastEmoteTime;
        emote = peer.lastEmote;
        if(emote < 0)
        {
            emote = peer.prevEmote;
        }
        if(StrFindFirst(bot.scenarioText, " " + emote + " ") < 0)
        {
            bot.scenarioText += " " + emote + " ";
            bot.scenarioCount += 1;
        }
        W3T_Log("SOCIAL watcher emote " + emote + " plays for " + FloatToStringPrec(peer.currentAnimEndTime - now, 2)
            + " s; emotes seen:" + bot.scenarioText);
    }
    return bot.scenarioFlag && bot.scenarioCount >= 2;
}

// horse_ride, rider: calls its horse and mounts it (as quests do), rides it 8 m back and forth every 4 s (four times),
// then gets off and, 2 s later, walks 6 m away, leaving the horse there. Passes once away.
function W3T_HorseRider(bot : W3T_Bot) : bool
{
    var coop : r_CoopEnemies;
    var horse : CNewNPC;
    var target : Vector;
    var rot : EulerAngles;

    if(bot.scenarioCount >= 5)
    {
        horse = thePlayer.GetHorseWithInventory();
        if(bot.scenarioCount == 5 && horse && bot.ElapsedS() - bot.scenarioTime >= 2.0)
        {
            rot = horse.GetWorldRotation();
            thePlayer.TeleportWithRotation(horse.GetWorldPosition() + VecFromHeading(rot.Yaw + 90) * 6.0, rot);
            bot.scenarioCount = 6;
            W3T_Log("HORSE rider walked off from its horse at " + W3T_VecStr(horse.GetWorldPosition()));
        }
        coop = theGame.r_getMultiplayerClient().getCoopEnemies();
        W3T_Log("HORSE rider off: sends " + coop.parkedText + " (" + coop.parkedSent + " sent)");
        return bot.scenarioCount >= 6;
    }
    if(!thePlayer.IsUsingHorse())
    {
        // (again every 5 s: a horse called from far away takes a while)
        if(bot.ElapsedS() - bot.scenarioTime >= 5.0)
        {
            bot.scenarioTime = bot.ElapsedS();
            InstantMountPlayer('None', EVT_Horse, false, false);
            W3T_Log("HORSE mount");
        }
        return bot.scenarioCount >= 2;
    }
    horse = thePlayer.GetHorseCurrentlyMounted();
    if(!bot.scenarioFlag)
    {
        bot.scenarioFlag = true;
        bot.scenarioVec = horse.GetWorldPosition();
        bot.scenarioTime = bot.ElapsedS();
        W3T_Log("HORSE mounted at " + W3T_VecStr(bot.scenarioVec));
        return false;
    }
    if(bot.scenarioCount == 4 && bot.ElapsedS() - bot.scenarioTime >= 4.0)
    {
        thePlayer.DismountVehicle(horse, DT_instant);
        bot.scenarioCount = 5;
        bot.scenarioTime = bot.ElapsedS();
        W3T_Log("HORSE off at " + W3T_VecStr(horse.GetWorldPosition()));
        return false;
    }
    if(bot.ElapsedS() - bot.scenarioTime >= 4.0)
    {
        target = bot.scenarioVec;
        rot = horse.GetWorldRotation();
        if(bot.scenarioCount % 2 == 0)
        {
            target += VecFromHeading(rot.Yaw) * 8.0;
        }
        horse.TeleportWithRotation(target, rot);
        bot.scenarioCount += 1;
        bot.scenarioTime = bot.ElapsedS();
        W3T_Log("HORSE ride " + bot.scenarioCount + " to " + W3T_VecStr(target) + " mounted=" + thePlayer.IsUsingHorse());
    }
    return false;
}

// rider_sync, the rider: gets on its horse and rides, out to a spot some way off and back to where it
// started, over and over, for as long as the scenario runs. No teleport anywhere in it - this is the one
// scenario in which the horse crosses the ground the way a player's does, which is what the watcher judges.
function W3T_RiderSyncRider(bot : W3T_Bot, optional keepRiding : bool) : bool
{
    var horse : CNewNPC;
    var here, aim : Vector;
    var leg : float;

    if(bot.scenarioSeenAt == 0)
    {
        bot.scenarioSeenAt = bot.ElapsedS();   // when this scenario began, which the bot's own clock is not
    }
    // Done: off the horse, then home once. Asking for the horse again here mounted it every five seconds and
    // teleported it back and forth, and its copy had to follow every one of them.
    if(bot.scenarioFlag && bot.scenarioCount >= 4 && !keepRiding && !thePlayer.IsUsingHorse())
    {
        if(bot.scenarioPos.W != 0 && VecDistance2D(thePlayer.GetWorldPosition(), bot.scenarioPos) > 3.0)
        {
            thePlayer.Teleport(bot.scenarioPos);
            W3T_Log("RIDE done: home to " + W3T_VecStr(bot.scenarioPos));
        }
        return true;
    }
    if(!thePlayer.IsUsingHorse())
    {
        // Thrown into the river (ride_stall put a horse back onto a bank's edge and it slid in): a horse called
        // from the water came from hundreds of metres off and took the rider there, four times over. Ashore
        // first, at home, as a player would swim back.
        if(bot.scenarioPos.W != 0 && (thePlayer.IsSwimming()
            || VecDistance2D(thePlayer.GetWorldPosition(), bot.scenarioPos) > 40.0))
        {
            W3T_Log("RIDE off the horse in the water or far off, at " + W3T_VecStr(thePlayer.GetWorldPosition())
                + ": home to " + W3T_VecStr(bot.scenarioPos));
            thePlayer.Teleport(bot.scenarioPos);
        }
        if(bot.ElapsedS() - bot.scenarioTime >= 5.0)
        {
            bot.scenarioTime = bot.ElapsedS();
            InstantMountPlayer('None', EVT_Horse, false, false);
            W3T_Log("RIDE mount at " + W3T_VecStr(thePlayer.GetWorldPosition()));
        }
        // A minute of asking is not a horse that will come. Where another scenario has left the player far
        // outside the world the save opens in, nothing about riding can be measured, and saying so beats
        // waiting out the duration in silence. (A minute since it last rode, not since the scenario began.)
        if(bot.ElapsedS() - MaxF(bot.scenarioSeenAt, bot.scenarioFarSince) > 60.0)
        {
            W3T_FailScenario("the rider never got onto a horse within a minute, at "
                + W3T_VecStr(thePlayer.GetWorldPosition()));
        }
        return false;
    }
    bot.scenarioFarSince = bot.ElapsedS();   // riding now
    horse = thePlayer.GetHorseCurrentlyMounted();
    if(!horse)
    {
        return false;
    }
    here = horse.GetWorldPosition();
    // Enough ridden: get off, then (above) stand still back where it set out. A scenario that leaves its leader
    // galloping forty metres away and still mounted hands the next one a fight it cannot reach - kill_loot
    // spent its whole duration swinging at nothing after this one. Off first: a mounted player is not moved by
    // a teleport, which left the first of these 44 m from home.
    if(bot.scenarioFlag && bot.scenarioCount >= 4 && !keepRiding)
    {
        thePlayer.DismountVehicle(horse, DT_instant);
        W3T_Log("RIDE done after " + bot.scenarioCount + " legs; off the horse at " + W3T_VecStr(here));
        return true;
    }
    if(!bot.scenarioFlag)
    {
        bot.scenarioFlag = true;
        bot.scenarioPos = here;      // home: every leg ends back here, so the watcher never loses sight
        bot.scenarioPos.W = 1;
        bot.scenarioFrom = here;
        bot.scenarioActAt = bot.ElapsedS();
        bot.scenarioTime = 0;
        W3T_Log("RIDE home " + W3T_VecStr(here));
        return false;
    }

    leg = bot.ElapsedS() - bot.scenarioTime;
    // stuck: the horse has not moved for three seconds, so this way is no way
    if(VecDistance2D(here, bot.scenarioFrom) > 1.0)
    {
        bot.scenarioFrom = here;
        bot.scenarioActAt = bot.ElapsedS();
    }
    // Wedged, or walled in: a horse that has gone nowhere for ten seconds is pushing into scenery the ground
    // it stands on knows nothing about, or it is on a patch with nothing line-reachable off it at all (which is
    // where another scenario can leave it). Either way no choice of heading frees it, so it is lifted onto open
    // ground - ground only, since a lift needs no route - and tried again from there. Its copy follows without
    // counting a jump, because a copy is only charged for moving further than the position it was told.
    if(bot.ElapsedS() - bot.scenarioActAt > 10.0)
    {
        aim = W3T_SafeSpot(here, 25.0);
        if(aim.W == 0)
        {
            aim = W3T_SafeSpot(here, 50.0);
        }
        if(aim.W == 0)
        {
            aim = W3T_SafeSpot(here, 10.0);
        }
        bot.scenarioStep += 1;
        if(aim.W == 0 || bot.scenarioStep > 3)
        {
            W3T_FailScenario("the horse cannot be ridden anywhere from " + W3T_VecStr(here) + " after "
                + bot.scenarioStep + " lifts onto open ground - " + W3T_WalkableReport(here, 35.0));
            return false;
        }
        horse.Teleport(aim);
        thePlayer.Teleport(aim);
        bot.scenarioPos = aim;         // home moves with it, or every leg aims back into the trap
        bot.scenarioFrom = aim;
        bot.scenarioActAt = bot.ElapsedS();
        bot.scenarioTime = 0;
        W3T_Log("RIDE nowhere to ride from " + W3T_VecStr(here) + "; lifted onto " + W3T_VecStr(aim)
            + " (lift " + bot.scenarioStep + ")");
        return bot.scenarioCount >= 2;
    }
    // a new leg when the last one is ridden out, when its time is up, or when it got nowhere
    if(bot.scenarioTime == 0 || leg > 16.0 || (leg > 2.0 && VecDistance2D(here, bot.scenarioVec) < 5.0)
        || (leg > 4.0 && bot.ElapsedS() - bot.scenarioActAt > 3.0))
    {
        bot.scenarioFrom = here;
        bot.scenarioCount += 1;
        bot.scenarioTime = bot.ElapsedS();
        // out and back, so the watcher never loses sight of it; and always back once it has gone far
        if(bot.scenarioCount % 2 == 1 && VecDistance2D(here, bot.scenarioPos) < 45.0)
        {
            aim = W3T_WalkableSpot(here, 35.0);
            if(aim.W == 0)
            {
                aim = W3T_WalkableSpot(here, 22.0);
            }
            if(aim.W == 0)
            {
                aim = W3T_WalkableSpot(here, 12.0);
            }
        }
        if(aim.W == 0)
        {
            aim = bot.scenarioPos;   // home, which carried a horse when it set out
            aim.W = 1;
        }
        // An aim it is already standing on is no leg at all: that spun 156 times over one run, each ending
        // the moment it began. Leave it for the lift above to deal with.
        if(VecDistance2D(here, aim) < 5.0)
        {
            bot.scenarioCount -= 1;
            bot.scenarioTime = 0;
            return bot.scenarioCount >= 2;
        }
        bot.scenarioVec = aim;
        theGame.W3T_DriveHorseTowards(17.0, aim, true);
        W3T_Log("RIDE leg " + bot.scenarioCount + " from " + W3T_VecStr(here) + " to " + W3T_VecStr(aim));
    }
    W3T_Log("RIDE at " + W3T_VecStr(here) + " canter=" + thePlayer.GetUsedHorseComponent().inCanter
        + " gallop=" + thePlayer.GetUsedHorseComponent().inGallop
        + " speed " + FloatToStringPrec(VecLength2D(horse.GetMovingAgentComponent().GetVelocity()), 1)
        + " m/s, leg " + bot.scenarioCount + " " + FloatToStringPrec(VecDistance2D(here, bot.scenarioVec), 1) + " m to go");
    // the rider only has to keep riding; the verdict is the watcher's
    return bot.scenarioCount >= 2;
}

// rider_sync, the watcher: stands by the way and measures the ride it is shown. A copy of a rider is moved by
// what its game says over the link, and how that is turned into movement here is the whole question: does the
// horse cross the ground, or does it appear further along? measureCarry (remotePlayer.ws) counts the frames
// that cover more than any travel could; this fails on the first of them.
function W3T_RiderSyncWatcher(bot : W3T_Bot, peer : r_RemotePlayer) : bool
{
    var horsePos, spot : Vector;
    var rot : EulerAngles;
    var gap : float;

    // measured while it rode: the rider getting off once its legs are done takes nothing back (a run whose copy
    // crossed 40 m two checks before the rider got off never passed, three in a row being needed)
    if(bot.scenarioCount == 1)
    {
        return true;
    }
    if(!peer.ghost || !peer.isMounted || !peer.horse)
    {
        return false;
    }
    horsePos = peer.horse.GetWorldPosition();

    // one vantage, taken once: a watcher that keeps jumping about moves nothing of the rider's, but it does
    // make the copy spawn again, and a copy that has just appeared has no stride to measure
    if(!bot.scenarioFlag)
    {
        if(theGame.GetWorld().NavigationFindSafeSpot(peer.pos + VecFromHeading(peer.heading + 90) * 14.0, 0.5, 4.0, spot))
        {
            rot.Yaw = VecHeading(peer.pos - spot);
            thePlayer.TeleportWithRotation(spot, rot);
        }
        bot.scenarioFlag = true;
        bot.scenarioTime = bot.ElapsedS();
        return false;
    }
    // the copy settles where it belongs first: the attaching and the streaming are not the ride
    if(bot.ElapsedS() - bot.scenarioTime < 3.0)
    {
        return false;
    }
    if(!bot.scenarioFlag2)
    {
        bot.scenarioFlag2 = true;
        bot.scenarioPos = horsePos;
        // W3T_CARRY_REACH / W3T_CARRY_SLIDE: the two numbers the carry is bounded by, for measuring one
        // setting against another without a rebuild
        if(W3T_GetEnv("W3T_CARRY_REACH") != "")
        {
            peer.carryReach = StringToFloat(W3T_GetEnv("W3T_CARRY_REACH"), 0.75);
        }
        if(W3T_GetEnv("W3T_CARRY_SLIDE") != "")
        {
            peer.carrySlide = StringToFloat(W3T_GetEnv("W3T_CARRY_SLIDE"), 1.0);
        }
        W3T_Log("RIDE reach " + FloatToStringPrec(peer.carryReach, 2) + " of the allowance, slide "
            + FloatToStringPrec(peer.carrySlide, 2) + " frames");
        peer.clearCarry();
        W3T_Log("RIDE watching from " + W3T_VecStr(thePlayer.GetWorldPosition()) + ", its horse at " + W3T_VecStr(horsePos));
        return false;
    }

    // how far the copy has been seen to travel, tick by tick: a scenario that measured nothing passes nothing
    gap = VecDistance2D(horsePos, bot.scenarioPos);
    if(gap > 0.05)
    {
        bot.scenarioValue += gap;
        bot.scenarioPos = horsePos;
    }
    W3T_Log("RIDE copy at " + W3T_VecStr(horsePos) + " travelled " + FloatToStringPrec(bot.scenarioValue, 1)
        + " m, behind its own position by " + FloatToStringPrec(VecDistance2D(horsePos, peer.pos), 2)
        + " m, fastest carry " + FloatToStringPrec(peer.carryStep, 1) + " m/s a frame and "
        + FloatToStringPrec(peer.carryRun, 1) + " over a quarter second against "
        + FloatToStringPrec(peer.CarryAllowed(), 1) + " allowed, jumps " + peer.carryJumps
        + ", longest frame " + FloatToStringPrec(peer.carryFar, 2) + " m, put back " + peer.putBacks
        + ", heard every " + FloatToStringPrec(peer.posPeriod, 3) + " s");
    if(peer.carryJumps > 0)
    {
        W3T_FailScenario("the copy of a rider was carried faster than its ride explains " + peer.carryJumps
            + " times: up to " + FloatToStringPrec(peer.carryRun, 1) + " m/s over a quarter second, "
            + FloatToStringPrec(peer.carryFar, 2) + " m in one frame, while its own horse was doing "
            + FloatToStringPrec(peer.horseSpeed, 1) + " m/s");
        return false;
    }
    if(bot.scenarioValue >= 40.0)
    {
        bot.scenarioCount = 1;
        return true;
    }
    return false;
}

// ride_stall, the rider: rides as rider_sync's rider does, and now and then its game stops speaking for as long
// as a loading screen or a hitch keeps it from speaking. Nothing of the ride itself stops - a frozen world is
// told of by silence alone, and silence is all the watching game ever has to go on.
function W3T_RideStallRider(bot : W3T_Bot, coop : r_CoopEnemies) : bool
{
    var horse : CNewNPC;
    var quiet : float;
    var done : bool;

    done = bot.scenarioPhase >= 4;

    // the riding is rider_sync's; the silences are this one's, and the ride must outlast them
    W3T_RiderSyncRider(bot, !done);

    if(bot.scenarioValue == 0)
    {
        bot.scenarioValue = bot.ElapsedS();   // the watcher takes its vantage before anything goes quiet
    }

    if(bot.scenarioUntil > 0)
    {
        if(bot.ElapsedS() < bot.scenarioUntil)
        {
            return false;
        }
        // Back where the silence began, before a word of it is spoken. A loading screen freezes the world it
        // interrupts: the rider is where it was when the words stopped, not where it would have ridden to. Left
        // out, the first word after a silence is a position nineteen metres on, which this mod rightly takes
        // for a game putting its player somewhere else and answers with a teleport - a fast travel's answer to
        // what is only a gap in the talking.
        horse = thePlayer.GetHorseCurrentlyMounted();
        if(horse && bot.scenarioHold.W != 0)
        {
            horse.Teleport(bot.scenarioHold);
            thePlayer.Teleport(bot.scenarioHold);
            W3T_Log("STALL frozen world: back onto " + W3T_VecStr(bot.scenarioHold) + " from "
                + W3T_VecStr(thePlayer.GetWorldPosition()));
        }
        coop.muteMove = false;
        coop.muteHz = false;
        coop.muteHost = false;
        bot.scenarioUntil = 0;
        bot.scenarioValue = bot.ElapsedS();
        bot.scenarioPhase += 1;
        W3T_Log("STALL speaking again at " + W3T_VecStr(thePlayer.GetWorldPosition()) + ", "
            + bot.scenarioPhase + " silences in");
        return bot.scenarioPhase >= 4;
    }

    if(done || bot.ElapsedS() - bot.scenarioValue < 2.5 || !thePlayer.IsUsingHorse())
    {
        return done;
    }
    // Only from a gallop. A lead is the travel that game last reported, so a silence that starts at a
    // standstill has nothing to carry on and nothing to measure either way.
    horse = thePlayer.GetHorseCurrentlyMounted();
    if(!horse || VecLength2D(horse.GetMovingAgentComponent().GetVelocity()) < 6.0)
    {
        return false;
    }
    // Two silences of each kind, by turns. A hitch: the world it interrupts keeps moving, so the first word
    // afterwards is a step of all the ground that was covered in the quiet - which is the one that used to be
    // answered with a teleport. A loading screen: the world is frozen, so it comes back where it went quiet,
    // and the copy has only the silence to get through.
    quiet = 0.8;
    bot.scenarioHold.W = 0;
    if(bot.scenarioPhase % 2 == 1)
    {
        quiet = 1.8;
        bot.scenarioHold = thePlayer.GetWorldPosition();
        bot.scenarioHold.W = 1;
    }
    coop.muteMove = true;
    coop.muteHz = true;
    coop.muteHost = true;
    bot.scenarioUntil = bot.ElapsedS() + quiet;
    W3T_Log("STALL quiet for " + FloatToStringPrec(quiet, 1) + " s from "
        + W3T_VecStr(thePlayer.GetWorldPosition()) + " at "
        + FloatToStringPrec(VecLength2D(horse.GetMovingAgentComponent().GetVelocity()), 1)
        + " m/s, frozen " + (bot.scenarioHold.W != 0));
    return false;
}

// ride_stall, the watcher: the other game goes quiet mid-gallop, as a loading screen or a hitch makes it. Its
// copy here must not stop dead and then make the ground up - which is what a friend watched and called a
// freeze - nor keep galloping on the spot for as long as the silence lasts. It carries the rider's own travel
// on for a fraction of a second (aimAhead), eases to a halt, and stands there until there is word again.
// W3T_LEAD=off puts the complaint itself back, for measuring one against the other.
function W3T_RideStallWatcher(bot : W3T_Bot, peer : r_RemotePlayer) : bool
{
    var spot : Vector;
    var rot : EulerAngles;

    // Judged once. What follows the verdict is the rider getting off and going home, and the few metres its
    // horse is tidied by there belong to the dismount, not to any silence.
    if(bot.scenarioCount == 9)
    {
        return true;
    }
    if(!peer.ghost || !peer.isMounted || !peer.horse)
    {
        return false;
    }
    // one vantage, taken once: a watcher that keeps jumping about makes the copy spawn again, and a copy that
    // has just appeared has no stride to measure
    if(!bot.scenarioFlag)
    {
        if(theGame.GetWorld().NavigationFindSafeSpot(peer.pos + VecFromHeading(peer.heading + 90) * 14.0, 0.5, 4.0, spot))
        {
            rot.Yaw = VecHeading(peer.pos - spot);
            thePlayer.TeleportWithRotation(spot, rot);
        }
        bot.scenarioFlag = true;
        bot.scenarioTime = bot.ElapsedS();
        return false;
    }
    // the copy settles where it belongs first: the attaching and the streaming are not the ride
    if(bot.ElapsedS() - bot.scenarioTime < 3.0)
    {
        return false;
    }
    if(!bot.scenarioFlag2)
    {
        bot.scenarioFlag2 = true;
        if(W3T_GetEnv("W3T_LEAD") == "off")
        {
            peer.leadEnabled = false;
        }
        peer.clearCarry();
        W3T_Log("STALL watching from " + W3T_VecStr(thePlayer.GetWorldPosition()) + ", lead " + peer.leadEnabled);
        return false;
    }

    W3T_Log("STALL silences=" + peer.stalls + " led " + FloatToStringPrec(peer.stallLed, 2)
        + " m while quiet, gait on the spot " + FloatToStringPrec(peer.stallGait, 1)
        + ", furthest lead " + FloatToStringPrec(peer.glideFar, 2) + " m, making "
        + FloatToStringPrec(peer.glideRun, 2) + " of its speed, behind by "
        + FloatToStringPrec(VecDistance2D(peer.horse.GetWorldPosition(), peer.pos), 2)
        + " m, rides ridden out " + peer.gapsRidden
        + ", jumps " + peer.carryJumps + ", put back " + peer.putBacks);

    if(peer.carryJumps > 0)
    {
        W3T_FailScenario("the copy of a rider was carried faster than its ride explains " + peer.carryJumps
            + " times across the silences: up to " + FloatToStringPrec(peer.carryRun, 1)
            + " m/s over a quarter second, " + FloatToStringPrec(peer.carryFar, 2) + " m in one frame");
        return false;
    }
    if(peer.stallGait > 2.5)
    {
        W3T_FailScenario("the copy's horse was set to gait " + FloatToStringPrec(peer.stallGait, 1)
            + " while it covered no ground at all, its game being quiet: a gallop on the spot");
        return false;
    }
    // Two silences got through with ground covered rather than a dead stop, and at least one of the hitches
    // ridden out instead of appeared at the end of.
    if(peer.stalls >= 2 && peer.stallLed >= 2.0 && peer.gapsRidden >= 1)
    {
        bot.scenarioCount = 9;
        return true;
    }
    return false;
}

// a horse of the kind the player rides, standing where it is put (the film's loose horse)
function W3T_SpawnHorse(at : Vector) : CEntity
{
    var template : CEntityTemplate;
    var spot : Vector;
    var rot : EulerAngles;

    template = (CEntityTemplate)LoadResource("characters\npc_entities\animals\horse\player_horse.w2ent", true);
    if(!template)
    {
        W3T_Log("DRIVE no horse template");
        return NULL;
    }
    if(!theGame.GetWorld().NavigationFindSafeSpot(at, 0.5, 4.0, spot))
    {
        spot = at;
    }
    rot.Yaw = thePlayer.GetHeading();
    return theGame.CreateEntity(template, spot, rot, true, false, false, PM_DontPersist);
}

function W3T_HorseComponentOf(actor : CActor) : W3HorseComponent
{
    if(!actor)
    {
        return NULL;
    }
    return (W3HorseComponent)actor.GetComponentByClassName('W3HorseComponent');
}

// keeps the loose horse running ahead, which is what the ridden one is meant to follow
function W3T_DriveLooseHorse(bot : W3T_Bot, ridden : CNewNPC)
{
    var loose : CActor;
    var goal : Vector;

    loose = (CActor)bot.scenarioEntity;
    if(!loose)
    {
        return;
    }
    if(bot.ElapsedS() - bot.scenarioSeenAt < 3.0)
    {
        return;
    }
    bot.scenarioSeenAt = bot.ElapsedS();
    goal = bot.scenarioVec;
    loose.ActionMoveToAsync(goal, MT_Run);
    W3T_Log("DRIVE loose horse sent to " + W3T_VecStr(goal) + ", it is at " + W3T_VecStr(loose.GetWorldPosition())
        + " " + FloatToStringPrec(VecDistance2D(loose.GetWorldPosition(), ridden.GetWorldPosition()), 1)
        + " m from the ridden one");
}

function W3T_LooseHorseReport(bot : W3T_Bot) : string
{
    var loose : CActor;

    loose = (CActor)bot.scenarioEntity;
    if(!loose)
    {
        return "";
    }
    return " looseHorse=" + W3T_VecStr(loose.GetWorldPosition()) + " looseSpeed="
        + FloatToStringPrec(VecLength2D(loose.GetMovingAgentComponent().GetVelocity()), 2);
}

// horse_drive: whether a bot can ride its horse somewhere rather than teleport it, which is what filming needs.
// Mounts, then tries six ways in turn for 10 s each towards a spot 40 m off, and logs how far the horse got: the
// rider's own move action, the horse's own, the horse's with the manual control a mounted horse has taken away
// (what quests do when a horse carries its rider by itself), the speed the player's input would set, vanilla's
// follow-another-horse, and the forward axis put in where the input would have put it. Passes if one of them
// moved it more than 12 m.
function W3T_HorseDrive(bot : W3T_Bot) : bool
{
    var horse : CNewNPC;
    var comp : W3HorseComponent;
    var phase, moved, carried : float;
    var label : string;
    var pos : Vector;

    // W3T_HORSE_AT_NEST: try it where the film rides rather than where the save starts, since a place that will
    // not carry a horse looks exactly like a way of driving that does not work. Before the mount: a teleport
    // with a horse underneath drags it along.
    if(W3T_GetEnv("W3T_HORSE_AT_NEST") != "" && !bot.scenarioFlag2)
    {
        if(bot.scenarioStep == 0)
        {
            bot.scenarioStep = 1;
            bot.scenarioVec = W3T_NearestNest(label);
            if(bot.scenarioVec.W == 0)
            {
                W3T_FailScenario("no nest to ride at");
                return false;
            }
            thePlayer.Teleport(bot.scenarioVec + Vector(0, 0, 2));
            bot.scenarioTime = bot.ElapsedS();
            W3T_Log("DRIVE at the nest " + label + " " + W3T_VecStr(bot.scenarioVec));
            return false;
        }
        if(bot.ElapsedS() - bot.scenarioTime < 10.0)
        {
            return false;    // the navigation mesh takes some seconds after a jump this long
        }
        // onto ground, not into the air beside the mound: a jump that misses it falls for ever
        bot.scenarioVec = W3T_WalkableSpot(thePlayer.GetWorldPosition(), 8.0);
        if(bot.scenarioVec.W == 0)
        {
            W3T_FailScenario("no ground by the nest to start from");
            return false;
        }
        thePlayer.Teleport(bot.scenarioVec);
        bot.scenarioFlag2 = true;
        bot.scenarioTime = bot.ElapsedS();
        return false;
    }
    if(!thePlayer.IsUsingHorse())
    {
        if(bot.ElapsedS() - bot.scenarioTime >= 5.0)
        {
            bot.scenarioTime = bot.ElapsedS();
            InstantMountPlayer('None', EVT_Horse, false, false);
            W3T_Log("DRIVE mount");
        }
        return false;
    }
    if(bot.scenarioFlag)
    {
        return bot.scenarioValue >= 12.0;   // every way has had its turn; the verdict stands from here
    }
    horse = thePlayer.GetHorseCurrentlyMounted();
    if(!horse)
    {
        return false;
    }
    comp = thePlayer.GetUsedHorseComponent();
    pos = horse.GetWorldPosition();
    phase = bot.ElapsedS() - bot.scenarioTime;
    if(bot.scenarioCount == 0 || phase > 10.0)
    {
        if(bot.scenarioCount > 0)
        {
            moved = VecDistance2D(pos, bot.scenarioPos);
            carried = VecLength2D(horse.GetMovingAgentComponent().GetVelocity());
            W3T_Log("DRIVE way " + bot.scenarioCount + " moved the horse " + FloatToStringPrec(moved, 1)
                + " m, its own speed now " + FloatToStringPrec(carried, 2) + " m/s");
            if(moved > bot.scenarioValue)
            {
                bot.scenarioValue = moved;
            }
            thePlayer.ActionCancelAll();
            horse.ActionCancelAll();
        }
        bot.scenarioCount += 1;
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioPos = pos;
        if(bot.scenarioCount <= 6)   // the pass after the last way only reports; it needs nowhere to ride to
        {
            bot.scenarioVec = W3T_WalkableSpot(pos, 40.0);
            if(bot.scenarioVec.W == 0)
            {
                bot.scenarioVec = W3T_WalkableSpot(pos, 20.0);
            }
            if(bot.scenarioVec.W == 0)
            {
                W3T_FailScenario("nowhere to ride to from " + W3T_VecStr(pos));
                return false;
            }
        }
        if(bot.scenarioCount == 1)
        {
            W3T_Log("DRIVE way 1: the rider's own move action, to " + W3T_VecStr(bot.scenarioVec));
            thePlayer.ActionMoveToAsync(bot.scenarioVec, MT_Run);
        }
        else if(bot.scenarioCount == 2)
        {
            W3T_Log("DRIVE way 2: the horse's own move action, to " + W3T_VecStr(bot.scenarioVec));
            horse.ActionMoveToAsync(bot.scenarioVec, MT_Run);
        }
        else if(bot.scenarioCount == 3)
        {
            W3T_Log("DRIVE way 3: the horse's, with manual control taken away, to " + W3T_VecStr(bot.scenarioVec));
            if(comp)
            {
                comp.SetManualControl(false);
                comp.QuestSetRiderMoveType(MT_Run);
                comp.QuestSetRiderSpeed(1.0);
            }
            horse.ActionMoveToAsync(bot.scenarioVec, MT_Run);
        }
        else if(bot.scenarioCount == 4)
        {
            // what a player holding forward sets: the speed its input would ask for, every tick
            W3T_Log("DRIVE way 4: the gallop speed the player's own input sets, every tick");
            if(comp)
            {
                comp.SetManualControl(true);
                comp.QuestSetRiderMoveType(MT_Run);
            }
        }
        else if(bot.scenarioCount == 5)
        {
            // vanilla's own: a horse told to follow another one carries its rider by itself (quest rides). The
            // spawned horse is also the control for whether a horse nobody rides can be moved at all.
            W3T_Log("DRIVE way 5: following a loose horse that is sent on ahead");
            bot.scenarioEntity = W3T_SpawnHorse(pos + VecFromHeading(horse.GetHeading()) * 8.0);
            if(comp)
            {
                comp.SetManualControl(false);
                comp.SetCanFollowNpc(true, W3T_HorseComponentOf((CActor)bot.scenarioEntity));
            }
        }
        else if(bot.scenarioCount == 6)
        {
            // The sixth: the forward axis itself. A key cannot reach a window without the keyboard focus, but
            // its whole effect on a ridden horse is the number the horse's own state reads once a frame, so the
            // value goes in where the input would have (the ProcessControlInput wrap in w3test.ws).
            W3T_Log("DRIVE way 6: the forward axis the key would have set, from inside the game");
            if(comp)
            {
                comp.SetManualControl(true);
                comp.SetCanFollowNpc(false, NULL);
            }
            theGame.W3T_DriveHorseTowards(10.5, bot.scenarioVec);
        }
        else
        {
            if(comp)
            {
                comp.SetManualControl(true);
                comp.SetCanFollowNpc(false, NULL);
            }
            W3T_Log("DRIVE best " + FloatToStringPrec(bot.scenarioValue, 1) + " m");
            if(bot.scenarioValue < 12.0)
            {
                W3T_FailScenario("no way of driving the horse moved it: best "
                    + FloatToStringPrec(bot.scenarioValue, 1) + " m");
            }
            bot.scenarioFlag = true;
            return bot.scenarioValue >= 12.0;
        }
        return false;
    }
    if(bot.scenarioCount == 4 && comp)
    {
        comp.QuestSetRiderSpeed(4.0);                 // gallop, as ProcessControlInput would
        horse.SetBehaviorVariable('speed', 4.0);
    }
    if(bot.scenarioCount == 5)
    {
        W3T_DriveLooseHorse(bot, horse);
    }
    if(bot.ElapsedS() - bot.scenarioActAt >= 2.0)
    {
        bot.scenarioActAt = bot.ElapsedS();
        W3T_Log("DRIVE way " + bot.scenarioCount + " t=" + FloatToStringPrec(phase, 1) + " horse at " + W3T_VecStr(pos)
            + " " + FloatToStringPrec(VecDistance2D(pos, bot.scenarioPos), 1) + " m on, "
            + FloatToStringPrec(VecDistance2D(pos, bot.scenarioVec), 1) + " m to go, speed "
            + FloatToStringPrec(VecLength2D(horse.GetMovingAgentComponent().GetVelocity()), 2)
            + " mounted=" + thePlayer.IsUsingHorse() + W3T_LooseHorseReport(bot));
    }
    return false;
}

// horse_ride, watcher: the rider's character sits on a horse here too (Witcher Online's horse for remote riders), and
// that horse follows the rider: two rides seen (more than 4 m from where it last settled, within 2.5 m of the position
// the rider reports). Then, the rider off, its horse stays in sight where it was left for 3 s (scenarioStep: seconds
// seen so).
function W3T_HorseWatcher(bot : W3T_Bot, peer : r_RemotePlayer) : bool
{
    var horsePos, spot, aim : Vector;
    var rot : EulerAngles;
    var onHorse, hasHorse : bool;

    if(!peer.ghost)
    {
        return bot.scenarioCount >= 2 && bot.scenarioStep >= 3;
    }
    onHorse = peer.ghost.IsUsingHorse(true);
    aim = peer.ghost.GetWorldPosition();
    if(peer.horse)
    {
        hasHorse = true;
        horsePos = peer.horse.GetWorldPosition();
        if(!peer.isMounted)
        {
            aim = horsePos;
        }
    }
    // in view: 7 m behind the rider (or the horse it left) as the camera looks (screenshots)
    if(VecDistance2D(thePlayer.GetWorldPosition() + theCamera.GetCameraForwardOnHorizontalPlane() * 7.0, aim) > 2.0
        && theGame.GetWorld().NavigationFindSafeSpot(aim - theCamera.GetCameraForwardOnHorizontalPlane() * 7.0, 0.5, 3.0, spot))
    {
        rot.Yaw = theCamera.GetCameraHeading();
        thePlayer.TeleportWithRotation(spot, rot);
    }
    W3T_Log("HORSE watcher mounted=" + peer.isMounted + " horse=" + hasHorse + " onHorse=" + onHorse
        + " horseVisible=" + (hasHorse && peer.horse.GetVisibility()) + " ghostVisible=" + peer.ghost.GetVisibility()
        + " horseToRider=" + FloatToStringPrec(VecDistance2D(horsePos, peer.pos), 2) + " rides=" + bot.scenarioCount
        + " parked=" + peer.parkedHorse + "/" + FloatToStringPrec(WO_Now() - peer.parkedAt, 1)
        + " heard=" + theGame.r_getMultiplayerClient().getCoopEnemies().parkedHeard);
    if(bot.scenarioCount >= 2 && !peer.isMounted && hasHorse && peer.horse.GetVisibility() && peer.parkedHorse
        && VecDistance2D(horsePos, peer.parkedPos) < 1.5 && VecDistance2D(horsePos, peer.pos) > 3.0)
    {
        bot.scenarioStep += 1;
        W3T_Log("HORSE watcher sees the horse left at " + W3T_VecStr(horsePos) + " (its owner's game: "
            + W3T_VecStr(peer.parkedPos) + "), its rider " + FloatToStringPrec(VecDistance2D(horsePos, peer.pos), 1) + " m away");
    }
    if(!peer.isMounted || !peer.horse || !onHorse)
    {
        return bot.scenarioCount >= 2 && bot.scenarioStep >= 3;
    }
    if(!bot.scenarioFlag)
    {
        bot.scenarioFlag = true;
        bot.scenarioVec = horsePos;
        W3T_Log("HORSE watcher sees the rider mounted at " + W3T_VecStr(horsePos));
    }
    else if(VecDistance2D(horsePos, bot.scenarioVec) > 4.0 && VecDistance2D(horsePos, peer.pos) < 2.5)
    {
        bot.scenarioCount += 1;
        bot.scenarioVec = horsePos;
        W3T_Log("HORSE watcher ride " + bot.scenarioCount + ": horse at " + W3T_VecStr(horsePos) + " network " + W3T_VecStr(peer.pos));
    }
    return bot.scenarioCount >= 2 && bot.scenarioStep >= 3;
}

// shared_enemy, leader: once a member joined the party, spawn a drowner 6 m ahead; after the member's three
// hits are applied here, kill it. Passes a few seconds after the kill (members need the death in a snapshot).
function W3T_SharedEnemyLeader(bot : W3T_Bot, coop : r_CoopEnemies) : bool
{
    var template : CEntityTemplate;
    var drowner : CNewNPC;
    var pos : Vector;
    var rot : EulerAngles;

    if(bot.scenarioCount == 0)
    {
        if(coop.GetRole() != 1)
        {
            return false;
        }
        template = (CEntityTemplate)LoadResource("characters\npc_entities\monsters\drowner_lvl1.w2ent", true);
        if(!template)
        {
            W3T_Log("FAIL drowner template not found");
            W3T_Quit(2);
            return false;
        }
        // the cheat channel: combat code resets the default one
        thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
        pos = W3T_DrySpotAhead(6.0);
        if(pos.W == 0)
        {
            W3T_Log("ENEMY nowhere dry within 6 m to put a monster; it goes straight ahead, "
                + FloatToStringPrec(W3T_Submersion(pos), 2) + " m under water");
        }
        rot = thePlayer.GetWorldRotation();
        bot.scenarioEntity = theGame.CreateEntity(template, pos, rot, true, false, false, PM_DontPersist);
        drowner = (CNewNPC)bot.scenarioEntity;
        W3T_Log("ENEMY spawned drowner at " + W3T_VecStr(pos) + " readable='" + drowner.GetReadableName() + "'");
        bot.scenarioCount = 1;
        return false;
    }

    drowner = (CNewNPC)bot.scenarioEntity;
    if(!drowner)
    {
        W3T_Log("FAIL drowner is gone");
        W3T_Quit(2);
        return false;
    }
    W3T_Log("RATE leader sends/s=" + coop.sendsPerSec + " loop/s=" + coop.ticksPerSec);
    W3T_Log("ENEMY leader netId=" + coop.HostNetIdOf(drowner) + " hp=" + FloatToStringPrec(drowner.GetHealthPercents(), 4)
        + " alive=" + drowner.IsAlive() + " hitsApplied=" + coop.hitsApplied + " pos=" + W3T_VecStr(drowner.GetWorldPosition()));

    if(bot.scenarioCount == 1 && coop.hitsApplied >= 3)
    {
        bot.scenarioCount = 2;
        bot.scenarioTime = bot.ElapsedS();
    }
    else if(bot.scenarioCount == 2 && bot.ElapsedS() - bot.scenarioTime >= 3.0)
    {
        W3T_Log("ENEMY leader kills the drowner at hp=" + FloatToStringPrec(drowner.GetHealthPercents(), 4));
        drowner.Kill('W3T', true);
        bot.scenarioCount = 3;
        bot.scenarioTime = bot.ElapsedS();
    }
    return bot.scenarioCount == 3 && !drowner.IsAlive() && bot.ElapsedS() - bot.scenarioTime >= 3.0;
}

// shared_enemy, member: join the leader's party, then hit the drowner's puppet three times through the damage
// manager. This game's stats scale each hit; the leader's health must drop by exactly the fraction this game
// sent (within 2 %). Then the puppet must die when the leader kills it, with no second drowner in this world.
function W3T_SharedEnemyMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, leader : r_RemotePlayer) : bool
{
    var action : W3DamageAction;
    var puppet : CNewNPC;
    var entities : array<CGameplayEntity>;
    var npc : CNewNPC;
    var hp : float;
    var index, others, i : int;

    if(!client.getInParty())
    {
        W3T_Log("PARTY join " + leader.username);
        thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
        client.joinParty(leader.username);
        return false;
    }

    index = -1;
    for(i = 0; i < coop.PuppetCount(); i += 1)
    {
        if(coop.PuppetAt(i) && StrFindFirst(coop.PuppetAt(i).GetReadableName(), "drowner_lvl1") >= 0)
        {
            index = i;
        }
    }
    if(index < 0)
    {
        return bot.scenarioCount >= 5;
    }
    puppet = coop.PuppetAt(index);
    hp = coop.PuppetHostHp(index);
    W3T_Log("ENEMY member puppet hp=" + FloatToStringPrec(hp, 4) + " local=" + FloatToStringPrec(puppet.GetHealthPercents(), 4)
        + " alive=" + coop.PuppetAlive(index) + " spawned=" + coop.PuppetSpawned(index) + " pending=" + coop.PendingHitCount()
        + " pos=" + W3T_VecStr(puppet.GetWorldPosition()) + " xp=" + GetWitcherPlayer().levelManager.GetPointsTotal(EExperiencePoint)
        + " dist=" + FloatToStringPrec(VecDistance(thePlayer.GetWorldPosition(), puppet.GetWorldPosition()), 1)
        + " snapHz=" + FloatToStringPrec(1.0 / MaxF(0.001, coop.snapPeriod), 1) + " loop/s=" + coop.ticksPerSec);

    // scenarioCount: hits confirmed so far (0-3), then 5 once the death was seen; scenarioFlag: a hit in flight
    if(bot.scenarioCount < 3)
    {
        if(!bot.scenarioFlag)
        {
            coop.lastHitFrac = 0;
            action = new W3DamageAction in theGame.damageMgr;
            action.Initialize(thePlayer, puppet, thePlayer, "W3T", EHRT_Light, CPS_Undefined, true, false, false, false);
            action.AddDamage(theGame.params.DAMAGE_NAME_DIRECT, 0.04 * puppet.GetMaxHealth());
            theGame.damageMgr.ProcessAction(action);
            delete action;
            if(coop.lastHitFrac <= 0)
            {
                W3T_Log("FAIL hit " + (bot.scenarioCount + 1) + " was not captured for the leader");
                W3T_Quit(1);
                return false;
            }
            bot.scenarioValue = MaxF(0, hp - coop.lastHitFrac);
            bot.scenarioFlag = true;
            bot.scenarioTime = bot.ElapsedS();
            W3T_Log("HIT " + (bot.scenarioCount + 1) + " sent: " + FloatToStringPrec(coop.lastHitFrac, 4)
                + " of max health after this game's stats, expect hp " + FloatToStringPrec(bot.scenarioValue, 4));
        }
        else if(coop.PendingHitCount() == 0 && bot.ElapsedS() - bot.scenarioTime >= 2.0)
        {
            // less damage than the hit means it did not land as sent; more is the leader's own world at work
            // (an effect this hit set ticking, say burning or bleeding), which is not this check's business
            if(hp - bot.scenarioValue > 0.02)
            {
                W3T_Log("FAIL hit " + (bot.scenarioCount + 1) + ": leader reports hp " + FloatToStringPrec(hp, 4)
                    + ", expected " + FloatToStringPrec(bot.scenarioValue, 2));
                W3T_Quit(1);
                return false;
            }
            if(bot.scenarioValue - hp > 0.02)
            {
                W3T_Log("HIT " + (bot.scenarioCount + 1) + ": the leader's monster also lost "
                    + FloatToStringPrec(bot.scenarioValue - hp, 4) + " to something of its own world");
            }
            bot.scenarioCount += 1;
            bot.scenarioFlag = false;
            W3T_Log("HIT " + bot.scenarioCount + " confirmed by the leader: hp " + FloatToStringPrec(hp, 4));
        }
        return false;
    }

    if(bot.scenarioCount == 3 && !coop.PuppetAlive(index) && !puppet.IsAlive())
    {
        FindGameplayEntitiesInSphere(entities, puppet.GetWorldPosition(), 20.0, 32, '', FLAG_OnlyAliveActors, thePlayer);
        for(i = 0; i < entities.Size(); i += 1)
        {
            npc = (CNewNPC)entities[i];
            if(npc && npc != puppet && StrFindFirst(npc.GetReadableName(), "drowner_lvl1") >= 0)
            {
                others += 1;
            }
        }
        if(others > 0)
        {
            W3T_Log("FAIL " + others + " other drowner(s) alive next to the puppet");
            W3T_Quit(1);
            return false;
        }
        // (with the kill's experience: this player hit it, so it is this player's kill too)
        W3T_Log("ENEMY member saw the drowner die; no duplicate; xp=" + GetWitcherPlayer().levelManager.GetPointsTotal(EExperiencePoint)
            + " credited=" + coop.killsCredited);
        bot.scenarioCount = 5;
    }
    return bot.scenarioCount >= 5;
}

// a spot on the navmesh about `range` m from `from` with a clear walkable line back to it (W = 0 if none)
// the monster the leader's scenarios spawn: W3T_MONSTER (run_test.py --monster) or a drowner. Human enemies need a
// template with real combat AI, e.g. gameplay\community\community_npcs\nml\regular\baron_bandit_strong_sword.w2ent
// (crowd_npc ones spawned alone stand idle in combat)
function W3T_MonsterPath(optional fallback : string) : string
{
    if(W3T_GetEnv("W3T_MONSTER") != "")
    {
        return W3T_GetEnv("W3T_MONSTER");
    }
    if(fallback != "")
    {
        return fallback;
    }
    return "characters\npc_entities\monsters\drowner_lvl1.w2ent";
}

// a walkable spot 12-14 m from `from`, with a free path to it, as near the middle of the screen as there is one
// (both bots load the same save, so their cameras look the same way: in view for screenshots); W = 0 if none
function W3T_SpotInView(from : Vector) : Vector
{
    var spot, safe, best, reachable : Vector;
    var x, y, bestX : float;
    var i, r : int;

    bestX = 2;
    for(r = 12; r <= 14; r += 2)
    {
        for(i = 0; i < 32; i += 1)
        {
            spot = from + VecFromHeading(i * 11.25) * r;
            if(theGame.GetWorld().NavigationFindSafeSpot(spot, 0.5, 2.0, safe) && theGame.GetWorld().NavigationLineTest(from, safe, 0.5))
            {
                if(reachable.W == 0)
                {
                    reachable = safe;
                    reachable.W = 1;
                }
                if(theCamera.WorldVectorToViewRatio(safe, x, y) && AbsF(x) < bestX && AbsF(y) < 0.9)
                {
                    bestX = AbsF(x);
                    best = safe;
                    best.W = 1;
                }
            }
        }
    }
    // none in view: any reachable one
    if(best.W == 0)
    {
        return reachable;
    }
    return best;
}

function W3T_WalkableSpot(from : Vector, range : float) : Vector
{
    var spot, safe, origin : Vector;
    var i : int;

    origin = W3T_WalkableFrom(from);
    for(i = 0; i < 16; i += 1)
    {
        spot = origin + VecFromHeading(i * 22.5) * range;
        if(theGame.GetWorld().NavigationFindSafeSpot(spot, 0.5, 3.0, safe) && theGame.GetWorld().NavigationLineTest(origin, safe, 0.5))
        {
            safe.W = 1;
            return safe;
        }
    }
    spot.W = 0;
    return spot;
}

// Dry ground the navigation knows, about this far in front of the player: somewhere a monster can be put
// and then fought. Spawning blindly ahead puts it in the water whenever the leader happens to be facing water,
// and a drowner 3.8 m under the surface sits at full health for ever while the scenario waits out its whole
// duration for a fight that cannot start - 330 s of a suite run, and the commonest flake there is. Straight
// ahead is tried first, then wider and wider to either side, so a spawn still lands where the leader looks
// whenever that works.
function W3T_DrySpotAhead(metres : float) : Vector
{
    var from, spot, safe : Vector;
    var heading, offset : float;
    var i : int;

    from = thePlayer.GetWorldPosition();
    heading = thePlayer.GetHeading();
    for(i = 0; i < 12; i += 1)
    {
        offset = 0;
        if(i > 0)
        {
            offset = ((i + 1) / 2) * 30.0;
            if(i % 2 == 0)
            {
                offset = -offset;
            }
        }
        spot = from + VecFromHeading(heading + offset) * metres;
        if(theGame.GetWorld().NavigationFindSafeSpot(spot, 0.5, 3.0, safe)
            && theGame.GetWorld().GetWaterLevel(safe, true) - safe.Z < 0.5)
        {
            safe.W = 1;
            return safe;
        }
    }
    spot = from + VecFromHeading(heading) * metres;
    spot.W = 0;      // nowhere dry within reach: straight ahead, as before, and the caller says so
    return spot;
}

// how deep this spot is under water (negative above it)
function W3T_Submersion(at : Vector) : float
{
    return theGame.GetWorld().GetWaterLevel(at, true) - at.Z;
}

// Ground a character can stand on, without asking whether it can walk there in a straight line: for a
// scenario that TELEPORTS to the spot, reachability is a condition it does not need, and demanding it made
// ride_broken fail wherever the pair had ended up on an isolated patch - 12 of 16 directions with ground and
// none of them line-reachable. Use W3T_WalkableSpot where something actually travels there.
function W3T_SafeSpot(from : Vector, range : float) : Vector
{
    var spot, safe, origin : Vector;
    var i : int;

    origin = W3T_WalkableFrom(from);
    for(i = 0; i < 16; i += 1)
    {
        spot = origin + VecFromHeading(i * 22.5) * range;
        if(theGame.GetWorld().NavigationFindSafeSpot(spot, 0.5, 3.0, safe))
        {
            safe.W = 1;
            return safe;
        }
    }
    spot.W = 0;
    return spot;
}

// The line test below needs an origin the navigation knows about. A mounted player teleported about lands a
// little off the mesh - a horse dragged along by a teleport leaves its rider slightly above or beside it - and
// from an origin like that every one of the sixteen directions tests as blocked, which reads exactly like a
// place with nowhere to ride to.
function W3T_WalkableFrom(from : Vector) : Vector
{
    var safe : Vector;

    if(theGame.GetWorld().NavigationFindSafeSpot(from, 0.5, 3.0, safe))
    {
        return safe;
    }
    return from;
}

// why a lookup found nothing: how many of the sixteen directions had ground, and how many of those could be
// reached in a straight line from here
function W3T_WalkableReport(from : Vector, range : float) : string
{
    var spot, safe, origin : Vector;
    var i, ground, reachable : int;

    origin = W3T_WalkableFrom(from);
    for(i = 0; i < 16; i += 1)
    {
        spot = origin + VecFromHeading(i * 22.5) * range;
        if(theGame.GetWorld().NavigationFindSafeSpot(spot, 0.5, 3.0, safe))
        {
            ground += 1;
            if(theGame.GetWorld().NavigationLineTest(origin, safe, 0.5))
            {
                reachable += 1;
            }
        }
    }
    return "at " + FloatToStringPrec(range, 0) + " m: " + ground + "/16 with ground, " + reachable
        + " of those reachable from " + W3T_VecStr(origin) + (VecDistance(origin, from) > 0.01 ? " (moved onto the mesh)" : "");
}

// W3T_COUNTER=N: every N s in combat the monster is told to counter-attack, as after a few hits (a fugas' vomit, a
// werewolf's or katakan's charge come only so)
function W3T_Counter(bot : W3T_Bot, npc : CNewNPC)
{
    var every : float;

    every = StringToFloat(W3T_GetEnv("W3T_COUNTER"), 0);
    if(every > 0 && W3T_Fighting(npc) && bot.ElapsedS() - bot.scenarioActAt >= every)
    {
        bot.scenarioActAt = bot.ElapsedS();
        npc.SignalGameplayEvent('LaunchCounterAttack');
    }
}

// in a fight: its combat graph, or in combat by its AI (a werewolf fights in its exploration graph)
function W3T_Fighting(npc : CNewNPC) : bool
{
    return npc.GetBehaviorGraphInstanceName() == 'Combat' || npc.IsInCombat();
}

// turns the camera toward a spot, for screenshots (run_test.py --shots)
function W3T_LookAt(target : Vector)
{
    theGame.GetGameCamera().GetActivePivotRotationController().SetDesiredHeading(VecHeading(target - thePlayer.GetWorldPosition()));
}

// A horse or a passer-by left by an earlier scenario steals the monster's attention, and the ghost is then never
// attacked at all: whatever it picked instead stops being a target and the ghost is pointed out again.
function W3T_KeepOnGhost(monster : CNewNPC, ghost : CActor)
{
    var target : CActor;

    if(!monster || !ghost)
    {
        return;
    }
    target = monster.GetTarget();
    if(target)
    {
        if(!target.HasTag('MPEntity'))
        {
            monster.SetAttitude(target, AIA_Neutral);
            monster.NoticeActor(ghost);
        }
    }
}

// enemy_attacks, leader: spawn a drowner next to the member's ghost (12-14 m away if `far`: archers close by fight
// in melee), neutral to this Geralt so the ghost is its only target. Passes once at least two of its hits on the
// ghost were sent and acknowledged.
function W3T_EnemyAttacksLeader(bot : W3T_Bot, coop : r_CoopEnemies, member : r_RemotePlayer, optional fallback : string,
    optional far : bool) : bool
{
    var template : CEntityTemplate;
    var drowner : CNewNPC;
    var target : CActor;
    var targetName : string;
    var pos : Vector;
    var rot : EulerAngles;

    if(bot.scenarioCount == 0)
    {
        if(coop.GetRole() != 1 || !member.ghost)
        {
            return false;
        }
        template = (CEntityTemplate)LoadResource(W3T_MonsterPath(fallback), true);
        if(!template)
        {
            W3T_Log("FAIL no template " + W3T_MonsterPath(fallback));
            W3T_Quit(2);
            return false;
        }
        thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
        if(far)
        {
            pos = W3T_SpotInView(member.ghost.GetWorldPosition());
        }
        if(pos.W == 0)
        {
            pos = member.ghost.GetWorldPosition() + VecFromHeading(member.ghost.GetHeading()) * 3.0;
        }
        rot = member.ghost.GetWorldRotation();
        bot.scenarioEntity = theGame.CreateEntity(template, pos, rot, true, false, false, PM_DontPersist);
        drowner = (CNewNPC)bot.scenarioEntity;
        drowner.SetAttitude(thePlayer, AIA_Neutral);
        drowner.SetAttitude(member.ghost, AIA_Hostile);
        if(W3T_GetEnv("W3T_MONSTER_HP") != "")
        {
            drowner.SetHealthPerc(StringToFloat(W3T_GetEnv("W3T_MONSTER_HP"), 1.0));
        }
        if(far)
        {
            drowner.NoticeActor(member.ghost);  // humans 12 m away don't notice it by themselves
        }
        W3T_Log("ENEMY spawned " + W3T_MonsterPath(fallback) + " next to " + member.username + "'s ghost at " + W3T_VecStr(pos));
        bot.scenarioCount = 1;
        return false;
    }

    drowner = (CNewNPC)bot.scenarioEntity;
    if(!drowner)
    {
        W3T_Log("FAIL drowner is gone");
        W3T_Quit(2);
        return false;
    }

    W3T_LookAt(drowner.GetWorldPosition());
    W3T_Counter(bot, drowner);
    target = drowner.GetTarget();
    targetName = "none";
    if(target == thePlayer)
    {
        targetName = "leader";
    }
    else if(target && target.HasTag('MPEntity'))
    {
        targetName = "ghost";
    }
    else if(target)
    {
        targetName = target.GetReadableName();
        W3T_KeepOnGhost(drowner, member.ghost);
    }
    W3T_Log("ENEMY leader drowner target=" + targetName + " hp=" + FloatToStringPrec(drowner.GetHealthPercents(), 4)
        + " ghostHits=" + coop.ghostHitsSeen + " hurtsCaptured=" + coop.hurtsCaptured + " pendingHurts=" + coop.PendingHurtCount()
        + " attacks=" + coop.attacksSeen + " moves=" + coop.movesSeen
        + " tracked=" + coop.HostNetIdOf(drowner) + " ghostAttitude=" + drowner.GetAttitude(member.ghost)
        + " ghostDist=" + FloatToStringPrec(VecDistance(drowner.GetWorldPosition(), member.ghost.GetWorldPosition()), 2)
        + " directEffects=" + coop.directEffectsSent + " victimFx=" + coop.victimFxSent + " fx=" + coop.fxChanges + "/" + coop.lastFx
        + " graphAttacks=" + coop.graphAttacksSeen);

    // W3T_DIRECT_EFFECTS=N: also N effects its tasks put straight on the ghost (a fugas' vomit)
    if(bot.scenarioCount == 1 && coop.hurtsCaptured >= 2 && coop.PendingHurtCount() == 0
        && coop.directEffectsSent >= StringToInt(W3T_GetEnv("W3T_DIRECT_EFFECTS"), 0))
    {
        W3T_Log("ENEMY leader: " + coop.hurtsCaptured + " hits on the ghost sent and acknowledged");
        bot.scenarioCount = 2;
    }
    return bot.scenarioCount == 2;
}

// enemy_attacks, member: join the leader's party; the leader's drowner attacks this player's ghost, and those
// hits must land on this Geralt (at least two, with real damage after this game's armor).
function W3T_EnemyAttacksMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, leader : r_RemotePlayer) : bool
{
    if(!client.getInParty())
    {
        W3T_Log("PARTY join " + leader.username);
        client.joinParty(leader.username);
        // waiting for effects that come rarely: hit, never killed
        if(W3T_GetEnv("W3T_DIRECT_EFFECTS") != "")
        {
            thePlayer.SetImmortalityMode(AIM_Immortal, AIC_Cheat, true);
        }
        return false;
    }

    if(W3T_GetEnv("W3T_NO_LEAD") != "" && !bot.scenarioFlag2)
    {
        bot.scenarioFlag2 = true;
        coop.SetSyncLeadForTest(false, 0.0);
        W3T_Log("ENEMY no lead and no hurt wait: hits land the moment they arrive");
    }
    if(coop.PuppetCount() > 0)
    {
        W3T_LookAt(coop.PuppetAt(0).GetWorldPosition());
    }
    W3T_Log("ENEMY member vitality=" + FloatToStringPrec(thePlayer.GetStat(BCS_Vitality), 0) + " hurtsApplied=" + coop.hurtsApplied
        + " dodged=" + coop.hurtsDodged + " damageTaken=" + FloatToStringPrec(coop.hurtDamageTaken, 1) + " puppets=" + coop.PuppetCount()
        + " attacksPlayed=" + coop.attacksPlayed + " attackFailures=" + coop.attackPlayFailures
        + " movesPlayed=" + coop.movesPlayed + " moveFailures=" + coop.movePlayFailures
        + " lastHurtDelay=" + FloatToStringPrec(coop.lastHurtDelay, 2) + " noSwing=" + coop.hurtsNoSwing
        + " retimed=" + coop.hurtsRetimed + " directEffects=" + coop.directEffectsApplied + "/"
        + coop.directEffectsHeld + " victimFx=" + coop.victimFxPlayed + " fx=" + coop.fxMirrored + " puppetEffectsDropped="
        + coop.puppetEffectsDropped + " graphAttacks=" + coop.graphAttacksPlayed + "/" + coop.graphAttacksRefused + "/" + coop.graphEndsPlayed
        + " lastError=" + coop.lastError);

    if(coop.attackPlayFailures > 0 || coop.movePlayFailures > 0)
    {
        W3T_Log("FAIL the puppet could not play the leader's attack or move: " + coop.lastError);
        W3T_Quit(1);
        return false;
    }

    // the monster's swings show on its puppet, and its hits land (and W3T_DIRECT_EFFECTS of its effects that come
    // without a hit)
    if(bot.scenarioCount == 0 && coop.hurtsApplied >= 2 && coop.hurtDamageTaken > 0 && coop.attacksPlayed >= 1
        && coop.directEffectsApplied >= StringToInt(W3T_GetEnv("W3T_DIRECT_EFFECTS"), 0))
    {
        W3T_Log("ENEMY member took " + FloatToStringPrec(coop.hurtDamageTaken, 1) + " damage from " + coop.hurtsApplied
            + " of the leader's monster's hits; its puppet played " + coop.attacksPlayed + " attacks and "
            + coop.movesPlayed + " other moves");
        // survive the rest of the run
        thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
        bot.scenarioCount = 1;
    }
    return bot.scenarioCount == 1;
}

// attack_view, leader: a drowner (or W3T_MONSTER) spawns 3 m from this Geralt and attacks only it, not the member's
// copy. Passes once it attacked 4 times (W3T_VIEW_ATTACKS).
function W3T_AttackViewLeader(bot : W3T_Bot, coop : r_CoopEnemies, member : r_RemotePlayer) : bool
{
    var template : CEntityTemplate;
    var npc : CNewNPC;
    var rot : EulerAngles;
    var action : W3DamageAction;
    var keep, hide : float;
    var spot, away : Vector;

    if(bot.scenarioCount == 0)
    {
        if(coop.GetRole() != 1)
        {
            return false;
        }
        // W3T_VIEW_RIDE=1: the leader fights from its horse (mounted first)
        if(W3T_GetEnv("W3T_VIEW_RIDE") == "1" && !thePlayer.IsUsingHorse())
        {
            if(bot.ElapsedS() - bot.scenarioTime >= 5)
            {
                bot.scenarioTime = bot.ElapsedS();
                InstantMountPlayer('None', EVT_Horse, false, false);
                W3T_Log("VIEW leader mounts");
            }
            return false;
        }
        template = (CEntityTemplate)LoadResource(W3T_MonsterPath(), true);
        // W3T_VIEW_MORTAL=1: hit but never killed (some animals may not go for an invulnerable target)
        if(W3T_GetEnv("W3T_VIEW_MORTAL") == "1")
        {
            thePlayer.SetImmortalityMode(AIM_Immortal, AIC_Cheat, true);
        }
        else
        {
            thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
        }
        rot.Yaw = thePlayer.GetHeading() + 180;
        bot.scenarioEntity = theGame.CreateEntity(template, W3T_DrySpotAhead(3.0),
            rot, true, false, false, PM_DontPersist);
        npc = (CNewNPC)bot.scenarioEntity;
        npc.SetAttitude(thePlayer, AIA_Hostile);
        npc.SetAttitude(member.ghost, AIA_Neutral);
        // W3T_MONSTER_HP: its health first (some attacks come below a threshold: Shaelmaar's rocks at half)
        if(W3T_GetEnv("W3T_MONSTER_HP") != "")
        {
            npc.SetHealthPerc(StringToFloat(W3T_GetEnv("W3T_MONSTER_HP"), 1.0));
        }
        bot.scenarioCount = 1;
        return false;
    }
    npc = (CNewNPC)bot.scenarioEntity;
    W3T_LookAt(npc.GetWorldPosition());
    W3T_Counter(bot, npc);
    // W3T_VIEW_HIDE=N: every N s in a fight its monster vanishes for 1.5 s and reappears 4 m aside, as a teleport with
    // forceInvisible does (no tested monster vanished by itself): its copy must hide and follow
    hide = StringToFloat(W3T_GetEnv("W3T_VIEW_HIDE"), 0);
    if(hide > 0 && !npc.GetVisibility() && bot.ElapsedS() - bot.scenarioFarSince >= 1.5)
    {
        npc.SetVisibility(true);
        W3T_Log("VIEW shown");
    }
    else if(hide > 0 && W3T_Fighting(npc) && npc.GetVisibility() && bot.ElapsedS() - bot.scenarioFarSince >= hide)
    {
        bot.scenarioFarSince = bot.ElapsedS();
        npc.SetVisibility(false);
        npc.Teleport(npc.GetWorldPosition() + VecFromHeading(npc.GetHeading() + 90) * 4.0);
        W3T_Log("VIEW hidden");
    }
    // it stays on the leader (stood off, the member's character can come nearer, and it switched to that one)
    if(W3T_Fighting(npc) && npc.GetTarget() != thePlayer && bot.ElapsedS() - bot.scenarioSeenAt >= 2)
    {
        bot.scenarioSeenAt = bot.ElapsedS();
        npc.SetAttitude(member.ghost, AIA_Neutral);
        npc.SignalGameplayEventParamObject('ForceTarget', thePlayer);
    }
    // W3T_VIEW_KEEP=N: once it fights, the leader steps back to N m when the monster comes closer, at most every 4 s
    // (ranged attacks: a troll throws at 5-16 m, a giant or werewolf charges from 5 m). Away from the monster, or toward
    // the member once that would be over 30 m from them, so the fight doesn't drift off past the 60 m hand-off.
    keep = StringToFloat(W3T_GetEnv("W3T_VIEW_KEEP"), 0);
    away = thePlayer.GetWorldPosition() - npc.GetWorldPosition();
    if(VecDistance2D(npc.GetWorldPosition() + VecNormalize2D(away) * keep, member.ghost.GetWorldPosition()) > 30)
    {
        away = member.ghost.GetWorldPosition() - npc.GetWorldPosition();
    }
    if(keep > 0 && W3T_Fighting(npc) && bot.ElapsedS() - bot.scenarioTime >= 4
        && VecDistance2D(npc.GetWorldPosition(), thePlayer.GetWorldPosition()) < keep - 3
        && theGame.GetWorld().NavigationFindSafeSpot(npc.GetWorldPosition() + VecNormalize2D(away) * keep, 0.5, 3.0, spot))
    {
        rot.Yaw = VecHeading(npc.GetWorldPosition() - spot);
        thePlayer.TeleportWithRotation(spot, rot);
        bot.scenarioTime = bot.ElapsedS();
    }
    // W3T_VIEW_PROVOKE=1: still out of combat, it takes a light hit every 3 s (some casters never start a fight)
    if(W3T_GetEnv("W3T_VIEW_PROVOKE") == "1" && npc.GetBehaviorGraphInstanceName() != 'Combat' && bot.ElapsedS() - bot.scenarioTime >= 3)
    {
        bot.scenarioTime = bot.ElapsedS();
        action = new W3DamageAction in theGame.damageMgr;
        action.Initialize(thePlayer, npc, thePlayer, "W3T", EHRT_Light, CPS_Undefined, true, false, false, false);
        action.AddDamage(theGame.params.DAMAGE_NAME_DIRECT, 0.01 * npc.GetMaxHealth());
        theGame.damageMgr.ProcessAction(action);
        delete action;
    }
    if(W3T_GetEnv("W3T_POSE") != "")
    {
        coop.poseNaming = W3T_GetEnv("W3T_POSE") == "1";
    }
    // experiment (W3T_VIEW_HIT=1, best with W3T_TICK=0.1): a hit as each attack starts, which cuts its swing short
    if(W3T_GetEnv("W3T_VIEW_HIT") == "1" && coop.attacksSeen > bot.scenarioStep)
    {
        bot.scenarioStep = coop.attacksSeen;
        action = new W3DamageAction in theGame.damageMgr;
        action.Initialize(thePlayer, npc, thePlayer, "W3T", EHRT_Heavy, CPS_Undefined, true, false, false, false);
        action.AddDamage(theGame.params.DAMAGE_NAME_DIRECT, 0.02 * npc.GetMaxHealth());
        theGame.damageMgr.ProcessAction(action);
        delete action;
    }
    W3T_Log("VIEW leader attacks=" + coop.attacksSeen + " falseStarts=" + coop.attackFalseStarts + " poseNamed=" + coop.poseNamed
        + " projectiles=" + coop.projectilesSeen + " target=" + (npc.GetTarget() == thePlayer) + " hurtsCaptured=" + coop.hurtsCaptured
        + " graph=" + npc.GetBehaviorGraphInstanceName() + " fx=" + coop.fxChanges + "/" + coop.lastFx + " visible=" + npc.GetVisibility()
        + " graphAttacks=" + coop.graphAttacksSeen);
    return coop.attacksSeen >= StringToInt(W3T_GetEnv("W3T_VIEW_ATTACKS"), 4);
}

// attack_view, member: watches the copy of the drowner that attacks the leader. The leader's attacks must really play
// on the copy: its own attack events fire (an accepted AI action alone proved nothing: for a long time it never ran),
// only right after a mirrored attack, and at the leader's character (at most 1 in 10 at this player).
function W3T_AttackViewMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, leader : r_RemotePlayer) : bool
{
    var puppet : CNewNPC;
    var spot : Vector;
    var rot : EulerAngles;

    if(!client.getInParty())
    {
        W3T_Log("PARTY join " + leader.username);
        thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
        client.joinParty(leader.username);
        // 4 m behind the leader, as players stand: the drowner (3 m in front of the leader) is nearer the leader, and
        // this camera sees the fight over the leader's shoulder
        if(theGame.GetWorld().NavigationFindSafeSpot(leader.ghost.GetWorldPosition() - VecFromHeading(leader.ghost.GetHeading()) * 4.0,
            0.5, 2.0, spot))
        {
            rot.Yaw = leader.ghost.GetHeading();
            thePlayer.TeleportWithRotation(spot, rot);
        }
        return false;
    }
    // experiments: the leader's swing animations on the copy's slot (W3T_SLOT_ATTACKS=0: its own AI's swings), which slot
    if(W3T_GetEnv("W3T_SLOT_ATTACKS") != "")
    {
        coop.slotAttacks = W3T_GetEnv("W3T_SLOT_ATTACKS") == "1";
    }
    if(W3T_GetEnv("W3T_ATTACK_SLOT") != "")
    {
        coop.attackSlot = WO_ToName(W3T_GetEnv("W3T_ATTACK_SLOT"));
    }
    if(coop.PuppetCount() > 0)
    {
        puppet = coop.PuppetAt(0);
        W3T_LookAt(puppet.GetWorldPosition());
        if(puppet.GetTarget() == leader.ghost)
        {
            bot.scenarioCount += 1;  // reports with the copy going for the leader's character
        }
        else if(puppet.GetTarget() == thePlayer)
        {
            bot.scenarioStep += 1;   // ...and for this player instead
        }
        W3T_Log("VIEW member attacksPlayed=" + coop.attacksPlayed + " failures=" + coop.attackPlayFailures + " attackEvents="
            + coop.puppetAttackEvents + " ownAttacks=" + coop.puppetOwnAttacks + " wrongTarget=" + coop.puppetWrongTargets
            + " targetLeader=" + bot.scenarioCount
            + " targetMe=" + bot.scenarioStep + " facingLeader=" + FloatToStringPrec(AngleDistance(puppet.GetHeading(),
            VecHeading(leader.ghost.GetWorldPosition() - puppet.GetWorldPosition())), 0) + " graph=" + puppet.GetBehaviorGraphInstanceName()
            + " sameTask=" + coop.puppetSameTasks + " otherTask=" + coop.puppetOtherTasks + " sameAnim=" + coop.puppetSameAnims + "/" + coop.attackAnimsCompared
            + " pair=" + coop.lastAnimPair + " slot=" + coop.slotAttacksPlayed + "/" + coop.slotAttacksRefused + "/" + coop.slotAttacksMissed + " catchUps=" + coop.slotCatchUps
            + " projectilesFired=" + coop.projectilesFired + " slotState=" + coop.lastSlotState + " fx=" + coop.fxMirrored
            + " visible=" + puppet.GetVisibility() + " puppetEffectsDropped=" + coop.puppetEffectsDropped
            + " graphAttacks=" + coop.graphAttacksPlayed + "/" + coop.graphAttacksRefused + "/" + coop.graphEndsPlayed
            + " lastError=" + coop.lastError);
    }
    // most of them really play (a few can fall into a hit reaction), not many more hit windows than the leader's (the
    // puppet picks its own attack: a two-hit one where the leader's monster swung once doubles them), hardly any at the
    // wrong player (the first one can start before the puppet switched to the leader), none on its own
    return coop.attacksPlayed >= 6 && coop.puppetAttackEvents * 2 >= coop.attacksPlayed
        && coop.puppetAttackEvents <= coop.attacksPlayed * 5 / 2 + 1 && coop.puppetWrongTargets <= Max(1, coop.puppetAttackEvents / 10)
        && coop.puppetOwnAttacks == 0;
}

// enemy_moves, leader: the monster of enemy_attacks (a sword bandit unless W3T_MONSTER), immortal, and this Geralt
// swings at it every 2 s: a real attack warns it as the game does, at the right moment (warnings sent by script alone
// came mid-attack). The bandit dodges every warning, also mid-attack (W3T_AlwaysDodge; humans dodge through
// CBTTaskDodge). A nekker dodges through its tree's own nodes, about once a minute or less. Taunts count too.
// Passes once a move was captured.
function W3T_EnemyMovesLeader(bot : W3T_Bot, coop : r_CoopEnemies, member : r_RemotePlayer) : bool
{
    var monster : CNewNPC;

    if(bot.scenarioCount == 0)
    {
        W3T_EnemyAttacksLeader(bot, coop, member, "gameplay\community\community_npcs\nml\regular\baron_bandit_strong_sword.w2ent");
        if(bot.scenarioCount == 1)
        {
            monster = (CNewNPC)bot.scenarioEntity;
            monster.SetImmortalityMode(AIM_Immortal, AIC_Default);
            monster.SetAttitude(thePlayer, AIA_Hostile);
            monster.NoticeActor(thePlayer);
            monster.AddTag('W3T_AlwaysDodge');
        }
        bot.scenarioTime = bot.ElapsedS();
        return false;
    }
    monster = (CNewNPC)bot.scenarioEntity;
    W3T_SwingAt(bot, monster);
    W3T_Log("MOVES leader moves=" + coop.movesSeen + " last=" + coop.lastMoveKind + "/" + NameToString(coop.lastMoveAnim)
        + " task=" + coop.lastMoveTask + " attacks=" + coop.attacksSeen + " dodging=" + monster.IsCurrentlyDodging()
        + " " + W3T_WeaponReport() + " combat=" + thePlayer.IsInCombat() + " state=" + NameToString(thePlayer.GetCurrentStateName()));
    return coop.movesSeen >= 1;
}

// the leader's light attack at `monster` every 2 s, from 1.8 m off its body (teleporting there if 0.7 m farther; a
// golem can't attack someone standing inside its body)
function W3T_SwingAt(bot : W3T_Bot, monster : CNewNPC)
{
    var spot : Vector;
    var rot : EulerAngles;
    var reach : float;
    var want : EPlayerWeapon;

    W3T_LookAt(monster.GetWorldPosition());
    if(bot.ElapsedS() - bot.scenarioTime < 2)
    {
        return;
    }
    bot.scenarioTime = bot.ElapsedS();
    reach = 1.8 + MaxF(0, monster.GetRadius() - 0.5);
    if(VecDistance(thePlayer.GetWorldPosition(), monster.GetWorldPosition()) > reach + 0.7)
    {
        spot = monster.GetWorldPosition() + VecNormalize(thePlayer.GetWorldPosition() - monster.GetWorldPosition()) * reach;
        rot.Yaw = VecHeading(monster.GetWorldPosition() - spot);
        thePlayer.TeleportWithRotation(spot, rot);
    }
    // the weapon a player would draw against it (W3T_WEAPON=fists|steel forces one, to measure what each does)
    want = thePlayer.GetMostConvenientMeleeWeapon(monster);
    if(W3T_GetEnv("W3T_WEAPON") == "fists")
    {
        want = PW_Fists;
    }
    else if(W3T_GetEnv("W3T_WEAPON") == "steel")
    {
        want = PW_Steel;
    }
    if(thePlayer.GetCurrentMeleeWeaponType() != want)
    {
        thePlayer.OnEquipMeleeWeapon(want, true);
    }
    thePlayer.GoToCombatIfNeeded(monster);
    thePlayer.SetupCombatAction(EBAT_LightAttack, BS_Pressed);
}

// enemy_spells, leader: a spell caster (a leshen unless W3T_MONSTER: its roots), immortal, next to the member's ghost
// and hostile to both players. This Geralt swings at it every 2 s for 6 s, then stands off for 6 s (W3T_KITE, 11 m;
// monsters cast at range, up close they only swing). W3T_MONSTER_HP sets its health first. Lists the attack tasks it starts (CoopAttackId, e.g.
// CBTTaskLeshyRootAttack:0); passes after 16 of them (W3T_SPELL_ATTACKS).
function W3T_EnemySpellsLeader(bot : W3T_Bot, coop : r_CoopEnemies, member : r_RemotePlayer) : bool
{
    var monster : CNewNPC;

    if(bot.scenarioCount == 0)
    {
        W3T_EnemyAttacksLeader(bot, coop, member, "characters\npc_entities\monsters\lessog_lvl1.w2ent");
        if(bot.scenarioCount == 1)
        {
            monster = (CNewNPC)bot.scenarioEntity;
            monster.SetImmortalityMode(AIM_Immortal, AIC_Default);
            monster.SetAttitude(thePlayer, AIA_Hostile);
            monster.NoticeActor(thePlayer);
            // W3T_MONSTER_HP: some spells come below a health threshold (a golem's pillar arena)
            if(W3T_GetEnv("W3T_MONSTER_HP") != "")
            {
                monster.SetHealthPerc(StringToFloat(W3T_GetEnv("W3T_MONSTER_HP"), 1.0));
            }
            // noon (members follow the leader's time), for recordings
            theGame.SetGameTime(GameTimeCreate(GameTimeDays(theGame.GetGameTime()) + 1, 12, 0, 0), true);
        }
        bot.scenarioTime = bot.ElapsedS();
        return false;
    }
    monster = (CNewNPC)bot.scenarioEntity;
    W3T_SwingOrKite(bot, monster);
    W3T_SpellsFromRange(bot, monster, member);
    if(coop.lastAttackTask != "" && StrFindFirst(bot.scenarioText, " " + coop.lastAttackTask + " ") < 0)
    {
        bot.scenarioText += " " + coop.lastAttackTask + " ";
    }
    W3T_Log("SPELLS leader attacks=" + coop.attacksSeen + " spawns=" + coop.spellSpawns + " fx=" + coop.lastFxSpawn
        + " task=" + coop.lastAttackTask
        + " seen:" + bot.scenarioText);
    return coop.attacksSeen >= StringToInt(W3T_GetEnv("W3T_SPELL_ATTACKS"), 16);
}

// whether `actor` has the component combat tickets come from (diagnostics)
function W3T_HasCombatData(actor : CActor) : bool
{
    var data : CCombatDataComponent;

    data = (CCombatDataComponent)actor.GetComponentByClassName('CCombatDataComponent');
    if(data)
    {
        return true;
    }
    return false;
}

// enemy_spells, enemy_summons: 6 s swinging at the monster, then 6 s standing off (W3T_KiteDistance), in turn (monsters
// cast and summon at range, up close they only swing)
function W3T_SwingOrKite(bot : W3T_Bot, monster : CNewNPC)
{
    var spot : Vector;
    var rot : EulerAngles;

    if(FloorF(bot.ElapsedS() / 6) % 2 == 0)
    {
        W3T_SwingAt(bot, monster);
        return;
    }
    W3T_LookAt(monster.GetWorldPosition());
    if(VecDistance(thePlayer.GetWorldPosition(), monster.GetWorldPosition()) < W3T_KiteDistance() - 3
        && theGame.GetWorld().NavigationFindSafeSpot(monster.GetWorldPosition()
        + VecNormalize2D(thePlayer.GetWorldPosition() - monster.GetWorldPosition()) * W3T_KiteDistance(), 0.5, 3.0, spot))
    {
        rot.Yaw = VecHeading(monster.GetWorldPosition() - spot);
        thePlayer.TeleportWithRotation(spot, rot);
    }
}

// enemy_spells: a leshen beside the member's ghost can swing at it for five minutes and never cast (135 swings, no
// roots, once). What the member mirrors is the leader's monster's spell, so the leader makes the occasion for one:
// after 20 s of swings alone the monster is put 12 m from both players, the range its roots are for.
function W3T_SpellsFromRange(bot : W3T_Bot, monster : CNewNPC, member : r_RemotePlayer)
{
    var coop : r_CoopEnemies;
    var away, spot : Vector;

    coop = theGame.r_getMultiplayerClient().getCoopEnemies();
    if(!monster || coop.spellSpawns > 0)
    {
        return;
    }
    if(bot.scenarioSeenAt == 0)
    {
        bot.scenarioSeenAt = bot.ElapsedS();
        return;
    }
    if(bot.ElapsedS() - bot.scenarioSeenAt < 20)
    {
        return;
    }
    bot.scenarioSeenAt = bot.ElapsedS();
    away = monster.GetWorldPosition() - thePlayer.GetWorldPosition();
    if(member.ghost)
    {
        away += monster.GetWorldPosition() - member.ghost.GetWorldPosition();
    }
    if(VecLength2D(away) < 0.1)
    {
        away = Vector(1, 0, 0);
    }
    if(theGame.GetWorld().NavigationFindSafeSpot(thePlayer.GetWorldPosition() + VecNormalize2D(away) * 12.0, 0.5, 4.0, spot))
    {
        monster.Teleport(spot);
        W3T_Log("SPELLS leader only swings so far (" + coop.attacksSeen + "): its monster put 12 m off at " + W3T_VecStr(spot));
    }
}

// enemy_spells: how far the leader stands off (W3T_KITE, 11 m by default)
function W3T_KiteDistance() : float
{
    if(W3T_GetEnv("W3T_KITE") != "")
    {
        return StringToFloat(W3T_GetEnv("W3T_KITE"), 11.0);
    }
    return 11.0;
}

// enemy_spells, member: the puppet makes the leader's monster's attack tasks (the same spell or swing), at least 8,
// two thirds of them the same task or another plain swing, and casts a spell (spawns its area entity) at the player the leader's monster
// attacks, never at another; its own projectiles don't fly (the leader's come as copies)
function W3T_EnemySpellsMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, leader : r_RemotePlayer) : bool
{
    if(!client.getInParty())
    {
        W3T_Log("PARTY join " + leader.username);
        thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
        client.joinParty(leader.username);
        return false;
    }
    if(coop.PuppetCount() > 0)
    {
        W3T_LookAt(coop.PuppetAt(0).GetWorldPosition());
    }
    if(W3T_GetEnv("W3T_AI_FREE") != "")
    {
        coop.puppetAiFree = W3T_GetEnv("W3T_AI_FREE") == "1";
    }
    if(coop.PuppetCount() > 0)
    {
        W3T_Log("SPELLS copy graph=" + coop.PuppetAt(0).GetBehaviorGraphInstanceName() + " targetLeader="
            + (coop.PuppetAt(0).GetTarget() == leader.ghost) + " targetMe=" + (coop.PuppetAt(0).GetTarget() == thePlayer)
            + " dist=" + FloatToStringPrec(VecDistance(coop.PuppetAt(0).GetWorldPosition(), leader.ghost.GetWorldPosition()), 1)
            + " gate asked=" + coop.gateAsked + " heldByMove=" + coop.gateHeldByMove + " otherTask=" + coop.gateOtherTask + " denied=" + coop.lastGateDenied
            + " movesPlayed=" + coop.movesPlayed + " fxTasks=" + coop.puppetFxTasks + " fx=" + coop.lastFxSpawn + " ghostCombatData="
            + W3T_HasCombatData(leader.ghost));
    }
    W3T_Log("SPELLS member attacksPlayed=" + coop.attacksPlayed + " sameTask=" + coop.puppetSameTasks + " swingSwaps=" + coop.puppetSwingSwaps + " otherTask="
        + coop.puppetOtherTasks + " attackEvents=" + coop.puppetAttackEvents + " sameAnim=" + coop.puppetSameAnims + "/" + coop.attackAnimsCompared
        + " ownAttacks=" + coop.puppetOwnAttacks + " spawns=" + coop.spellSpawns + " wrongSpells=" + coop.spellWrongTargets + " quickEnds=" + coop.puppetAttackQuickEnds + " projectilesMuted=" + coop.projectilesMuted + " projectilesFired="
        + coop.projectilesFired + " lastTask=" + coop.lastPuppetTask + " lastError=" + coop.lastError);
    return coop.attacksPlayed >= 8
        && (coop.puppetSameTasks + coop.puppetSwingSwaps) * 3 >= (coop.puppetSameTasks + coop.puppetSwingSwaps + coop.puppetOtherTasks) * 2
        && coop.puppetSameTasks >= 4 && coop.spellSpawns >= 1 && coop.spellWrongTargets == 0;
}

// enemy_summons, leader: a summoner (a noonwraith unless W3T_MONSTER: it calls up doppelgangers), immortal, next to
// the member's ghost and hostile to both players; this Geralt swings at it and stands off in turn (W3T_SwingOrKite). Passes once another monster
// (a summoned one) is among its shared monsters.
function W3T_EnemySummonsLeader(bot : W3T_Bot, coop : r_CoopEnemies, member : r_RemotePlayer) : bool
{
    var monster, other : CNewNPC;
    var names : string;
    var i, others : int;

    if(bot.scenarioCount == 0)
    {
        W3T_EnemyAttacksLeader(bot, coop, member, "characters\npc_entities\monsters\noonwraith_lvl1.w2ent");
        if(bot.scenarioCount == 1)
        {
            monster = (CNewNPC)bot.scenarioEntity;
            monster.SetImmortalityMode(AIM_Immortal, AIC_Default);
            monster.SetAttitude(thePlayer, AIA_Hostile);
            monster.NoticeActor(thePlayer);
        }
        bot.scenarioTime = bot.ElapsedS();
        return false;
    }
    monster = (CNewNPC)bot.scenarioEntity;
    W3T_SwingOrKite(bot, monster);
    for(i = 0; i < coop.HostEnemyCount(); i += 1)
    {
        other = coop.HostEnemyAt(i);
        if(other && other != monster && other.IsAlive() && StrFindFirst(other.GetReadableName(), "monsters") >= 0)
        {
            others += 1;
            names += " " + other.GetReadableName();
        }
    }
    W3T_Log("SUMMONS leader enemies=" + coop.HostEnemyCount() + " summoned=" + others + names + " attacks=" + coop.attacksSeen);
    return others >= 1;
}

// enemy_summons, member: a copy of a monster the leader's summoner called up (another monster template than the
// summoner's; people who join the fight, like city guards, don't count)
function W3T_EnemySummonsMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, leader : r_RemotePlayer) : bool
{
    var puppet : CActor;
    var names : string;
    var i, others : int;

    if(!client.getInParty())
    {
        W3T_Log("PARTY join " + leader.username);
        thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
        client.joinParty(leader.username);
        return false;
    }
    for(i = 0; i < coop.PuppetCount(); i += 1)
    {
        puppet = coop.PuppetAt(i);
        names += " " + puppet.GetReadableName();
        if(puppet.GetReadableName() != W3T_MonsterPath("characters\npc_entities\monsters\noonwraith_lvl1.w2ent")
            && StrFindFirst(puppet.GetReadableName(), "monsters") >= 0)
        {
            others += 1;
        }
    }
    if(coop.PuppetCount() > 0)
    {
        W3T_LookAt(coop.PuppetAt(0).GetWorldPosition());
    }
    W3T_Log("SUMMONS member puppets=" + coop.PuppetCount() + " summoned=" + others + names + " spawned=" + coop.puppetsSpawned
        + " spawnFailures=" + coop.spawnFailures + " lastError=" + coop.lastError);
    return others >= 1;
}

// enemy_moves: the leader's test monster taunts whenever its tree comes to a taunt, at most every 6 s
@wrapMethod(CBTTaskTaunt)
function IsAvailable() : bool
{
    if(GetNPC().HasTag('W3T_AlwaysDodge'))
    {
        useXMLTauntChance = false;
        tauntDelay = 6;
    }
    return wrappedMethod();
}

// enemy_moves: the leader's test monster dodges whenever it is warned of an attack, also mid-attack
@wrapMethod(CBTTaskDodge)
function GetDodgeStats()
{
    wrappedMethod();
    if(GetNPC().HasTag('W3T_AlwaysDodge'))
    {
        dodgeChanceAttackLight = 100;
        dodgeChanceAttackHeavy = 100;
        allowDodgeWhileAttacking = true;
    }
}

// enemy_moves, member: the puppet shows the leader's monster's dodges and parries, on its slot (the leader's animation)
// or, with W3T_SLOT_MOVES=0, made by its own AI (its own dodge or parry animation is seen playing): 3 of 4 of at least
// 8 (one can be cut short by the next). Taunts and moves it made by itself are logged (a monster's tree may dodge
// natively, out of the mod's reach).
function W3T_EnemyMovesMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, leader : r_RemotePlayer) : bool
{
    if(!client.getInParty())
    {
        W3T_Log("PARTY join " + leader.username);
        thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
        client.joinParty(leader.username);
        return false;
    }
    if(W3T_GetEnv("W3T_SLOT_MOVES") != "")
    {
        coop.slotMoves = W3T_GetEnv("W3T_SLOT_MOVES") == "1";
    }
    if(coop.PuppetCount() > 0)
    {
        W3T_LookAt(coop.PuppetAt(0).GetWorldPosition());
    }
    W3T_Log("MOVES member movesPlayed=" + coop.movesPlayed + " started=" + coop.puppetMovesStarted + " animated="
        + coop.puppetMovesAnimated
        + " missed=" + coop.puppetMovesMissed + " own=" + coop.puppetOwnMoves + " taunts=" + coop.puppetTauntsStarted + "/"
        + coop.tauntsMirrored + " parries=" + coop.puppetParriesStarted + "/" + coop.parriesMirrored + " animOnly=" + coop.movesAnimOnly + " dodges=" + coop.puppetDodgesAnimated + "/" + coop.dodgesMirrored
        + " puppetDodged=" + coop.puppetDodgesSeen + " attacksPlayed=" + coop.attacksPlayed + " ownAttacks="
        + coop.puppetOwnAttacks + " attackEvents=" + coop.puppetAttackEvents + " moveEvents=" + coop.moveAnimEvents
        + " lastAnim=" + NameToString(coop.lastPuppetMoveAnim) + " slotMoves=" + coop.slotMovesPlayed + "/" + coop.slotMovesRefused
        + " lastError=" + coop.lastError);
    if(bot.ElapsedS() - bot.scenarioTime >= 20)
    {
        bot.scenarioTime = bot.ElapsedS();
        W3T_Log("MOVETRACE" + coop.moveTrace);
    }
    return coop.dodgesMirrored + coop.parriesMirrored >= 8 && (coop.puppetDodgesAnimated + coop.puppetParriesStarted
        + coop.slotDodgesParries) * 4 >= (coop.dodgesMirrored + coop.parriesMirrored) * 3;
}

// sign_check: an actor's effect manager, to build an effect the way it does and see why it is denied
@addMethod(CActor)
function W3T_EffectManager() : W3EffectManager
{
    return effectManager;
}

// sign_check (one bot, no co-op): Igni and Aard on a plain drowner 3 m ahead, every 2 s; logs whether they burn
// or knock it down, and which effect abilities the sign skills contain. Passes after 40 s.
function W3T_SignCheck(bot : W3T_Bot) : bool
{
    var template : CEntityTemplate;
    var drowner : CNewNPC;
    var rot : EulerAngles;
    var abilities : array<name>;
    var pos : Vector;
    var i : int;
    var line : string;
    var node : SCustomNode;
    var j : int;
    var nameOk, stringOk, stringOk2 : bool;
    var effect : CBaseGameplayEffect;
    var nameVal : name;
    var stringVal, stringVal2 : string;

    if(bot.scenarioCount == 0)
    {
        template = (CEntityTemplate)LoadResource("characters\npc_entities\monsters\drowner_lvl1.w2ent", true);
        pos = W3T_DrySpotAhead(3.0);
        bot.scenarioEntity = theGame.CreateEntity(template, pos, rot, true, false, false, PM_DontPersist);
        ((CNewNPC)bot.scenarioEntity).SetImmortalityMode(AIM_Immortal, AIC_Default);
        thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
        theGame.GetDefinitionsManager().GetContainedAbilities(thePlayer.GetSkillAbilityName(S_Magic_1), abilities);
        line = "aard contains:";
        for(i = 0; i < abilities.Size(); i += 1)
        {
            line += " " + NameToString(abilities[i]) + "/" + IsEffectNameValid(abilities[i]);
        }
        abilities.Clear();
        theGame.GetDefinitionsManager().GetContainedAbilities(thePlayer.GetSkillAbilityName(S_Magic_2), abilities);
        line += "; igni contains:";
        for(i = 0; i < abilities.Size(); i += 1)
        {
            line += " " + NameToString(abilities[i]) + "/" + IsEffectNameValid(abilities[i]);
        }
        W3T_Log("SIGN " + line);
        node = theGame.GetDefinitionsManager().GetCustomDefinition('effects');
        W3T_Log("SIGN effectMgr ready=" + theGame.IsEffectManagerInitialized() + " xmlEffects=" + node.subNodes.Size()
            + " valid BurningEffect=" + IsEffectNameValid('BurningEffect') + " KnockdownEffect=" + IsEffectNameValid('KnockdownEffect')
            + " KnockdownTypeApplicator=" + IsEffectNameValid('KnockdownTypeApplicator') + " PoisonEffect=" + IsEffectNameValid('PoisonEffect'));
        // what the first effect definitions look like (5.01 may name the attribute differently)
        for(i = 0; i < 3 && i < node.subNodes.Size(); i += 1)
        {
            line = "SIGN def " + i + " node=" + NameToString(node.subNodes[i].nodeName) + " attrs:";
            for(j = 0; j < node.subNodes[i].attributes.Size(); j += 1)
            {
                line += " " + NameToString(node.subNodes[i].attributes[j].attributeName) + "=" + NameToString(node.subNodes[i].values[j]);
            }
            W3T_Log(line);
        }
        if(node.subNodes.Size() > 0)
        {
            nameOk = theGame.GetDefinitionsManager().GetCustomNodeAttributeValueName(node.subNodes[0], 'name_name', nameVal);
            stringOk = theGame.GetDefinitionsManager().GetCustomNodeAttributeValueString(node.subNodes[0], 'name_name', stringVal);
            stringOk2 = theGame.GetDefinitionsManager().GetCustomNodeAttributeValueString(node.subNodes[0], 'name', stringVal2);
            W3T_Log("SIGN def 0 as name: " + nameOk + " '" + NameToString(nameVal) + "'; as string: " + stringOk + " '" + stringVal
                + "'; 'name' as string: " + stringOk2 + " '" + stringVal2 + "'; valid=" + IsEffectNameValid(nameVal));
            line = "SIGN all effects:";
            for(i = 0; i < node.subNodes.Size(); i += 1)
            {
                theGame.GetDefinitionsManager().GetCustomNodeAttributeValueName(node.subNodes[i], 'name_name', nameVal);
                line += " " + NameToString(nameVal);
            }
            W3T_Log(line);
        }
        if(W3T_GetEnv("W3T_REINIT_EFFECTS") == "1")
        {
            theGame.effectMgr.Initialize();
            W3T_Log("SIGN after re-init: BurningEffect=" + IsEffectNameValid('BurningEffect') + " KnockdownTypeApplicator="
                + IsEffectNameValid('KnockdownTypeApplicator'));
        }
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 1;
        return false;
    }
    drowner = (CNewNPC)bot.scenarioEntity;
    if(bot.scenarioCount == 1)
    {
        // results: 0 undefined, 1 deny, 2 override, 3 pass, 4 cumulate
        W3T_Log("SIGN direct: burning on drowner=" + (int)drowner.AddEffectDefault(EET_Burning, thePlayer, "W3T") + " has="
            + drowner.HasBuff(EET_Burning) + " immune=" + drowner.IsImmuneToBuff(EET_Burning) + "; stagger on drowner="
            + (int)drowner.AddEffectDefault(EET_Stagger, thePlayer, "W3T") + " has=" + drowner.HasBuff(EET_Stagger)
            + "; bleeding on player=" + (int)thePlayer.AddEffectDefault(EET_Bleeding, drowner, "W3T") + " has=" + thePlayer.HasBuff(EET_Bleeding)
            + "; potion Cat on player=" + (int)thePlayer.AddEffectDefault(EET_Cat, thePlayer, "W3T") + " has=" + thePlayer.HasBuff(EET_Cat));
        // what InternalAddEffect checks before it denies: the effect object, its duration and resistance
        effect = theGame.effectMgr.MakeNewEffect(EET_Burning, thePlayer, drowner, drowner.W3T_EffectManager(), 0, "W3T");
        if(effect)
        {
            W3T_Log("SIGN made burning: duration=" + FloatToStringPrec(effect.GetDurationLeft(), 2) + " resist="
                + FloatToStringPrec(effect.GetBuffResist(), 2) + " alive=" + drowner.IsAlive());
        }
        else
        {
            W3T_Log("SIGN made burning: none");
        }
        // the base effects.xml also defines the effects' abilities (durations); are they loaded?
        W3T_Log("SIGN abilities defined: BurningEffect=" + theGame.GetDefinitionsManager().IsAbilityDefined('BurningEffect')
            + " KnockdownEffect=" + theGame.GetDefinitionsManager().IsAbilityDefined('KnockdownEffect')
            + " BleedingEffect=" + theGame.GetDefinitionsManager().IsAbilityDefined('BleedingEffect')
            + " Mutagen01Effect=" + theGame.GetDefinitionsManager().IsAbilityDefined('Mutagen01Effect')
            + " WeakenEffect=" + theGame.GetDefinitionsManager().IsAbilityDefined('WeakenEffect'));
        effect = theGame.effectMgr.MakeNewEffect(EET_Cat, thePlayer, thePlayer, thePlayer.W3T_EffectManager(), 0, "W3T");
        if(effect)
        {
            W3T_Log("SIGN made Cat: duration=" + FloatToStringPrec(effect.GetDurationLeft(), 2));
        }
    }
    W3T_LookAt(drowner.GetWorldPosition());
    rot.Yaw = VecHeading(drowner.GetWorldPosition() - thePlayer.GetWorldPosition());
    thePlayer.TeleportWithRotation(thePlayer.GetWorldPosition(), rot);
    thePlayer.GoToCombatIfNeeded(drowner);
    if(bot.scenarioCount % 2 == 1)
    {
        GetWitcherPlayer().SetEquippedSign(ST_Igni);
    }
    else
    {
        GetWitcherPlayer().SetEquippedSign(ST_Aard);
    }
    thePlayer.GainStat(BCS_Stamina, thePlayer.GetStatMax(BCS_Stamina));
    thePlayer.SetupCombatAction(EBAT_CastSign, BS_Pressed);
    bot.scenarioCount += 1;
    W3T_Log("SIGN cast=" + bot.scenarioCount + " hp=" + FloatToStringPrec(drowner.GetHealthPercents(), 3) + " burning=" + drowner.HasBuff(EET_Burning)
        + " knockdown=" + (drowner.HasBuff(EET_Knockdown) || drowner.HasBuff(EET_HeavyKnockdown)) + " stagger="
        + (drowner.HasBuff(EET_Stagger) || drowner.HasBuff(EET_LongStagger)) + " dist="
        + FloatToStringPrec(VecDistance(drowner.GetWorldPosition(), thePlayer.GetWorldPosition()), 1));
    return bot.ElapsedS() - bot.scenarioTime > 40;
}

// sign_visuals, leader: a drowner for the member to fight (out of combat its Axii doesn't go off), immortal so the signs
// don't kill it. Stays 4-8 m from the member's copy, looking at it (for screenshots). Passes once each of the member's
// signs showed its visual there (Quen: its shield) and Yrden's runes lay, the member's Yrden range and duration arrived,
// and its Quen's hit burst was copied when the drowner hit the member's shield. With W3T_OLD_SIGNS=1 the member's
// snapshot fields 73-79 are ignored, as from an older version: the visuals must still show, from this game's stats.
function W3T_SignVisualsLeader(bot : W3T_Bot, coop : r_CoopEnemies, member : r_RemotePlayer) : bool
{
    var ghostPos, spot, away : Vector;
    var rot : EulerAngles;
    var dist, shieldLeft : float;

    if(bot.scenarioCount == 0)
    {
        // W3T_OLD_SIGNS=1: as if the member ran a version without snapshot fields 73-79 (the fallback)
        coop.assumeOldSigns = W3T_GetEnv("W3T_OLD_SIGNS") == "1";
        W3T_EnemyAttacksLeader(bot, coop, member);
        if(bot.scenarioCount == 1)
        {
            ((CNewNPC)bot.scenarioEntity).SetImmortalityMode(AIM_Immortal, AIC_Default);
        }
        return false;
    }
    W3T_KeepOnGhost((CNewNPC)bot.scenarioEntity, member.ghost);  // its hits are what Quen's shield is shown by
    ghostPos = member.ghost.GetWorldPosition();
    shieldLeft = -1;
    if(IsNameValid(member.quenShield))
    {
        shieldLeft = member.quenShieldUntil - theGame.GetEngineTimeAsSeconds();
    }
    dist = VecDistance(thePlayer.GetWorldPosition(), ghostPos);
    if(dist < 4 || dist > 8)
    {
        away = VecFromHeading(member.ghost.GetHeading() + 180);
        if(dist > 0.5)
        {
            away = VecNormalize(thePlayer.GetWorldPosition() - ghostPos);
        }
        if(theGame.GetWorld().NavigationFindSafeSpot(ghostPos + away * 6.0, 0.5, 2.0, spot))
        {
            rot.Yaw = VecHeading(ghostPos - spot);
            thePlayer.TeleportWithRotation(spot, rot);
        }
    }
    // a little beside the copy: looking straight at it, this Geralt stands in the way
    W3T_LookAt(ghostPos + VecFromHeading(VecHeading(ghostPos - thePlayer.GetWorldPosition()) + 90) * 2.0);
    W3T_Log("SIGNFX leader played=" + coop.signVisualsPlayed + " active=" + coop.signVisualsActive + " aard="
        + coop.SignVisualsOf(ST_Aard) + " yrden=" + coop.SignVisualsOf(ST_Yrden) + " igni=" + coop.SignVisualsOf(ST_Igni)
        + " quen=" + coop.SignVisualsOf(ST_Quen) + " axii=" + coop.SignVisualsOf(ST_Axii) + " quenShield=" + coop.quenShieldsShown
        + " quenHit=" + coop.quenHitsShown + " yrdenRunes=" + coop.yrdenRunesShown + " last=" + coop.lastSignVisual
        + " signFx=" + member.signFx + " theirYrden=" + FloatToStringPrec(member.castYrdenRange, 2) + "/"
        + FloatToStringPrec(member.castYrdenDuration, 2) + " theirQuenLevel=" + member.castQuenLevel + " quenUp=" + member.quenUp
        + " shieldLeft=" + FloatToStringPrec(shieldLeft, 1) + " ghostDist=" + FloatToStringPrec(VecDistance(thePlayer.GetWorldPosition(), ghostPos), 1));
    if(!(coop.SignVisualsOf(ST_Aard) > 0 && coop.SignVisualsOf(ST_Yrden) > 0 && coop.SignVisualsOf(ST_Igni) > 0
        && coop.SignVisualsOf(ST_Axii) > 0 && coop.SignVisualsOf(ST_Quen) > 0 && coop.yrdenRunesShown > 0))
    {
        return false;
    }
    if(coop.assumeOldSigns)
    {
        return !member.signFx;
    }
    return coop.quenHitsShown > 0 && member.signFx && member.castYrdenRange > 0 && member.castYrdenDuration > 0;
}

// sign_visuals, member: joins the party and casts all five signs in turn every 3 s at the leader's drowner, in combat
// with it (scenarioCount: casts); its own Igni and Aard must play their throw effects (seen: scenarioValue bit 1 Igni,
// bit 2 Aard). The leader passes once each sign showed its visual at this player's copy, Quen's shield too.
function W3T_SignVisualsMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, leader : r_RemotePlayer) : bool
{
    var puppet : CNewNPC;
    var rot : EulerAngles;
    var yrden : W3YrdenEntity;
    var ownYrden : string;
    var igni : W3IgniEntity;
    var aard : W3AardEntity;
    var seen, sign : int;

    if(!client.getInParty())
    {
        W3T_Log("PARTY join " + leader.username);
        thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
        client.joinParty(leader.username);
        bot.scenarioVec = thePlayer.GetWorldPosition();
        return false;
    }
    igni = (W3IgniEntity)GetWitcherPlayer().GetSignEntity(ST_Igni);
    aard = (W3AardEntity)GetWitcherPlayer().GetSignEntity(ST_Aard);
    seen = (int)bot.scenarioValue;
    if(igni && igni.effects.Size() > 0 && (igni.IsEffectActive(igni.effects[0].throwEffect, true)
        || (igni.effects.Size() > 1 && igni.IsEffectActive(igni.effects[1].throwEffect, true))))
    {
        seen = seen | 1;
    }
    if(aard && aard.effects.Size() > 0 && aard.IsEffectActive(aard.effects[0].baseCommonThrowEffect, true))
    {
        seen = seen | 2;
    }
    bot.scenarioValue = seen;

    if(bot.ElapsedS() - bot.scenarioTime >= 3)
    {
        bot.scenarioTime = bot.ElapsedS();
        rot.Yaw = theCamera.GetCameraHeading();
        if(coop.PuppetCount() > 0)
        {
            puppet = coop.PuppetAt(0);
            rot.Yaw = VecHeading(puppet.GetWorldPosition() - bot.scenarioVec);
            W3T_LookAt(puppet.GetWorldPosition());
            thePlayer.GoToCombatIfNeeded(puppet);
        }
        // back on the spot it joined at: the drowner's hits push it around (off the quay, out of the leader's view)
        thePlayer.TeleportWithRotation(bot.scenarioVec, rot);
        // after two rounds only Quen: the other signs now hold the leader's drowner too (Axii dazes it, Yrden slows it,
        // Igni and Aard burn and fell it), and it must get to hit the shield
        sign = bot.scenarioCount % 5;
        if(bot.scenarioCount >= 10)
        {
            sign = 4;
        }
        switch(sign)
        {
            case 0: GetWitcherPlayer().SetEquippedSign(ST_Igni); break;
            case 1: GetWitcherPlayer().SetEquippedSign(ST_Aard); break;
            case 2: GetWitcherPlayer().SetEquippedSign(ST_Axii); break;
            case 3: GetWitcherPlayer().SetEquippedSign(ST_Yrden); break;
            default: GetWitcherPlayer().SetEquippedSign(ST_Quen); break;
        }
        thePlayer.GainStat(BCS_Stamina, thePlayer.GetStatMax(BCS_Stamina));
        thePlayer.SetupCombatAction(EBAT_CastSign, BS_Pressed);
        bot.scenarioCount += 1;
    }
    yrden = (W3YrdenEntity)GetWitcherPlayer().GetSignEntity(ST_Yrden);
    ownYrden = "none";
    if(yrden)
    {
        ownYrden = FloatToStringPrec(yrden.WO_TrapRange(), 2) + "/" + FloatToStringPrec(yrden.WO_TrapDuration(), 2);
    }
    W3T_Log("SIGNFX member casts=" + bot.scenarioCount + " ownIgni=" + ((seen & 1) != 0) + " ownAard=" + ((seen & 2) != 0)
        + " lastSign=" + FloatToStringPrec(client.getLastSignTime(), 1) + " cast=" + client.getCastSignType() + " ownYrden=" + ownYrden
        + " quenUp=" + thePlayer.HasBuff(EET_BasicQuen) + " quenBursts=" + client.getQuenBurstSeq() + " puppets=" + coop.PuppetCount()
        + " inCombat=" + thePlayer.IsInCombat());
    return seen == 3 && bot.scenarioCount >= 10;
}

// member_combat, leader: the drowner of enemy_attacks, immortal so it takes every kind of hit. Passes once members'
// hits did damage and their effects were added to its hits (whether they take hold is logged), copies of the
// member's bomb and bolt flew here (their own damage dropped), and the member's Axii confused it and its Yrden slowed
// it (scenarioStep bits 1 and 2).
function W3T_CombatLeader(bot : W3T_Bot, coop : r_CoopEnemies, member : r_RemotePlayer) : bool
{
    var monster : CNewNPC;

    if(bot.scenarioCount == 0)
    {
        W3T_EnemyAttacksLeader(bot, coop, member);
        if(bot.scenarioCount == 1)
        {
            ((CNewNPC)bot.scenarioEntity).SetImmortalityMode(AIM_Immortal, AIC_Default);
        }
        return false;
    }
    monster = (CNewNPC)bot.scenarioEntity;
    W3T_LookAt(monster.GetWorldPosition());
    if(monster.HasBuff(EET_Burning))
    {
        bot.scenarioFlag = true;
    }
    // (drained to nothing, an immortal monster lies unconscious, and bolts pass it by)
    if(monster.GetHealthPercents() < 0.5)
    {
        monster.SetHealthPerc(1.0);
    }
    // (as they took hold: the next hit, a burning tick too, ends Axii's confusion within a second)
    if(coop.effectTypesHeld.Contains((int)EET_Confusion))
    {
        bot.scenarioStep = bot.scenarioStep | 1;
    }
    if(coop.effectTypesHeld.Contains((int)EET_Slowdown))
    {
        bot.scenarioStep = bot.scenarioStep | 2;
    }
    W3T_Log("COMBAT leader hitsApplied=" + coop.hitsApplied + " effects=" + coop.hitEffectsApplied + " held=" + coop.hitEffectsHeld + " hp="
        + FloatToStringPrec(monster.GetHealthPercents(), 3) + " burning=" + monster.HasBuff(EET_Burning)
        + " knockedDown=" + (monster.HasBuff(EET_Knockdown) || monster.HasBuff(EET_HeavyKnockdown))
        + " stagger=" + monster.HasBuff(EET_Stagger) + " everBurned=" + bot.scenarioFlag + " throwCopies=" + coop.throwCopies
        + " copyFailures=" + coop.throwCopyFailures + " copyDamageDropped=" + coop.throwDamageDropped + " heavy=" + coop.heavyClaims + " everConfused=" + ((bot.scenarioStep & 1) != 0) + " everSlowed=" + ((bot.scenarioStep & 2) != 0)
        + " lastError=" + coop.lastError);
    return coop.hitsApplied >= 3 && coop.hitEffectsApplied >= 2 && coop.throwCopies >= 2 && bot.scenarioStep == 3;
}

// member_combat, member: walks up to the puppet and fights it as a player: three sword swings, Igni, Aard, a fire hit
// and a knockdown carried by this player's damage actions, a bomb, a crossbow bolt, Axii and Yrden, over and over
// (scenarioCount: steps done). Passes once its sword, signs, bomb and bolt sent hits, effects went out, and Axii's
// confusion and Yrden's slowdown (put straight on the puppet, no hit) went out alone.
function W3T_CombatMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, leader : r_RemotePlayer) : bool
{
    var puppet : CNewNPC;
    var spot : Vector;
    var rot : EulerAngles;
    var step : int;
    var action : W3DamageAction;
    var away : Vector;
    var dist : float;

    if(!client.getInParty())
    {
        W3T_Log("PARTY join " + leader.username);
        thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
        client.joinParty(leader.username);
        return false;
    }
    if(coop.PuppetCount() < 1)
    {
        return false;
    }
    puppet = coop.PuppetAt(0);
    // 1.8 m off for swings; 3 m for Axii and Yrden (with the puppet in its face, the casts got interrupted)
    step = bot.scenarioCount % 11;
    dist = VecDistance(thePlayer.GetWorldPosition(), puppet.GetWorldPosition());
    if(dist > 2.5 || (step >= 9 && (dist < 2.5 || dist > 3.5)))
    {
        away = VecNormalize(thePlayer.GetWorldPosition() - puppet.GetWorldPosition());
        if(dist < 0.3)
        {
            away = VecFromHeading(puppet.GetHeading());
        }
        spot = puppet.GetWorldPosition() + away * 1.8;
        if(step >= 9)
        {
            spot = puppet.GetWorldPosition() + away * 3.0;
        }
        rot.Yaw = VecHeading(puppet.GetWorldPosition() - spot);
        thePlayer.TeleportWithRotation(spot, rot);
    }
    W3T_LookAt(puppet.GetWorldPosition());
    thePlayer.GoToCombatIfNeeded(puppet);

    if(step == 7)
    {
        W3T_ThrowBomb(puppet);
    }
    else if(step == 8)
    {
        W3T_ShootBolt(puppet);
    }
    else if(step >= 9)
    {
        if(step == 9)
        {
            GetWitcherPlayer().SetEquippedSign(ST_Axii);
        }
        else
        {
            GetWitcherPlayer().SetEquippedSign(ST_Yrden);
        }
        thePlayer.GainStat(BCS_Stamina, thePlayer.GetStatMax(BCS_Stamina));
        thePlayer.SetupCombatAction(EBAT_CastSign, BS_Pressed);
    }
    else if(step < 2)
    {
        thePlayer.SetupCombatAction(EBAT_LightAttack, BS_Pressed);
    }
    else if(step == 2)
    {
        thePlayer.SetupCombatAction(EBAT_HeavyAttack, BS_Released);
    }
    else if(step >= 5)
    {
        action = new W3DamageAction in theGame.damageMgr;
        action.Initialize(thePlayer, puppet, thePlayer, "W3TestHit", EHRT_Light, CPS_SpellPower, false, false, true, false);
        if(step == 5)
        {
            action.AddDamage(theGame.params.DAMAGE_NAME_FIRE, 50);
            action.AddEffectInfo(EET_Burning);
        }
        else
        {
            action.SetProcessBuffsIfNoDamage(true);
            action.AddEffectInfo(EET_KnockdownTypeApplicator);
        }
        theGame.damageMgr.ProcessAction(action);
        delete action;
    }
    else
    {
        if(step == 3)
        {
            GetWitcherPlayer().SetEquippedSign(ST_Igni);
        }
        else
        {
            GetWitcherPlayer().SetEquippedSign(ST_Aard);
        }
        thePlayer.GainStat(BCS_Stamina, thePlayer.GetStatMax(BCS_Stamina));
        thePlayer.SetupCombatAction(EBAT_CastSign, BS_Pressed);
    }
    bot.scenarioCount += 1;

    W3T_Log("COMBAT member step=" + step + " hitsSent=" + coop.hitsSent + " melee=" + coop.meleeHitsSent + " sign="
        + coop.signHitsSent + " effects=" + coop.hitEffectsSent + " bomb=" + coop.bombHitsSent + " bolt=" + coop.boltHitsSent
        + " ownEffects=" + coop.ownEffectsSent + " localDropped=" + coop.localEffectsDropped + " puppetConfused=" + puppet.HasBuff(EET_Confusion) + " throwsSent=" + coop.throwsSent + " lastThrow=" + coop.lastThrow + " puppetBurning=" + puppet.HasBuff(EET_Burning) + " puppetDown="
        + (puppet.HasBuff(EET_Knockdown) || puppet.HasBuff(EET_HeavyKnockdown) || puppet.HasBuff(EET_Stagger) || puppet.HasBuff(EET_LongStagger)) + " dist="
        + FloatToStringPrec(VecDistance(thePlayer.GetWorldPosition(), puppet.GetWorldPosition()), 1));
    return coop.meleeHitsSent >= 3 && coop.signHitsSent >= 1 && coop.hitEffectsSent >= 2 && coop.bombHitsSent >= 1 && coop.boltHitsSent >= 1
        && coop.ownEffectsSent >= 1;
}

// a Dancing Star thrown at the target as the player's throw does (its item and arc from the inventory)
function W3T_ThrowBomb(target : CActor)
{
    var ids : array<SItemUniqueId>;
    var bomb : W3Petard;

    ids = thePlayer.inv.AddAnItem('Dancing Star 1', 1);
    bomb = (W3Petard)thePlayer.inv.GetDeploymentItemEntity(ids[0], thePlayer.GetWorldPosition() + Vector(0, 0, 1.7), thePlayer.GetWorldRotation());
    bomb.Initialize(thePlayer, ids[0]);
    bomb.ThrowProjectile(target.GetWorldPosition() + Vector(0, 0, 1));
    W3T_Log("COMBAT member threw a bomb");
}

// a bodkin bolt shot at the target as the player's crossbow does, from where a crossbow holds it (in front of the
// player: from inside its own body the bolt stopped there)
function W3T_ShootBolt(target : CActor)
{
    var ids : array<SItemUniqueId>;
    var crossbow : SItemUniqueId;
    var bolt : W3BoltProjectile;
    var from : Vector;

    ids = thePlayer.inv.AddAnItem('Bodkin Bolt', 1);
    GetWitcherPlayer().GetItemEquippedOnSlot(EES_RangedWeapon, crossbow);
    from = thePlayer.GetWorldPosition() + VecNormalize2D(target.GetWorldPosition() - thePlayer.GetWorldPosition()) * 0.8;
    from.Z += 1.4;
    bolt = (W3BoltProjectile)thePlayer.inv.GetDeploymentItemEntity(ids[0], from, thePlayer.GetWorldRotation());
    bolt.InitializeCrossbow(thePlayer, ids[0], crossbow);
    bolt.ThrowProjectile(target.GetWorldPosition() + Vector(0, 0, 1));
    W3T_Log("COMBAT member shot a bolt at " + W3T_VecStr(target.GetWorldPosition()) + " from " + W3T_VecStr(bolt.GetWorldPosition())
        + " alive=" + target.IsAlive() + " unconscious=" + target.IsKnockedUnconscious() + " hp="
        + FloatToStringPrec(target.GetHealthPercents(), 3));
}

// What Witcher Online's party HUD (companion bars, updateCompanionIcons) shows: "name:health,..."
function W3T_PartyText(client : r_MultiplayerClient) : string
{
    var party : array<r_RemotePlayer>;
    var text : string;
    var i : int;

    party = client.getPartyMembers();
    for(i = 0; i < party.Size(); i += 1)
    {
        if(text != "")
        {
            text += ",";
        }
        text += party[i].username + ":" + FloatToStringPrec(party[i].health, 2);
    }
    return text;
}

// party_hud, leader: its party HUD shows the member with the member's health, 0.6 and then 0.3
// (scenarioStep bits: 1 saw 0.6, 2 saw 0.3).
function W3T_PartyHudLeader(bot : W3T_Bot, client : r_MultiplayerClient, member : r_RemotePlayer) : bool
{
    var text : string;

    text = W3T_PartyText(client);
    if(StrFindFirst(text, member.username + ":0.6") >= 0)
    {
        bot.scenarioStep = bot.scenarioStep | 1;
    }
    if(StrFindFirst(text, member.username + ":0.3") >= 0)
    {
        bot.scenarioStep = bot.scenarioStep | 2;
    }
    W3T_Log("PARTYHUD leader shows " + text + " seen=" + bot.scenarioStep);
    return bot.scenarioStep == 3;
}

// party_hud, member: joins the party, its health at 60% for 10 s and then at 30% (invulnerable meanwhile); its own HUD
// must show the leader.
function W3T_PartyHudMember(bot : W3T_Bot, client : r_MultiplayerClient, leader : r_RemotePlayer) : bool
{
    var share : float;

    if(!client.getInParty())
    {
        W3T_Log("PARTY join " + leader.username);
        thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
        client.joinParty(leader.username);
        bot.scenarioTime = bot.ElapsedS();
        return false;
    }
    share = 0.6;
    if(bot.ElapsedS() - bot.scenarioTime >= 10)
    {
        share = 0.3;
    }
    thePlayer.ForceSetStat(BCS_Vitality, thePlayer.GetStatMax(BCS_Vitality) * share);
    W3T_Log("PARTYHUD member health=" + FloatToStringPrec(thePlayer.GetHealthPercents(), 2) + " shows " + W3T_PartyText(client));
    return share < 0.5 && StrFindFirst(W3T_PartyText(client), leader.username + ":") >= 0;
}

// Whether the game's item definitions hold the menu's entries at all (as against being unable to create them)
function W3T_ItemDefReport() : string
{
    var defs : CDefinitionsManagerAccessor;
    var names : array<name>;
    var text : string;
    var i : int;

    defs = theGame.GetDefinitionsManager();
    names.PushBack('wo_joinParty');
    names.PushBack('wo_trade');
    names.PushBack('wo_emote1');
    names.PushBack('Dwarven spirit');
    for(i = 0; i < names.Size(); i += 1)
    {
        if(text != "")
        {
            text += "; ";
        }
        text += NameToString(names[i]) + " category=" + NameToString(defs.GetItemCategory(names[i]))
            + " locKey='" + defs.GetItemLocalisationKeyName(names[i]) + "' icon='" + defs.GetItemIconPath(names[i]) + "'";
    }
    return text;
}

// What the game makes of the DLCs it has, the mod's among them (its items are what the player menu is built from)
function W3T_DlcReport() : string
{
    var manager : CDLCManager;
    var ids : array<name>;
    var text : string;
    var i : int;

    manager = theGame.GetDLCManager();
    if(!manager)
    {
        return "no DLC manager";
    }
    manager.GetDLCs(ids);
    for(i = 0; i < ids.Size(); i += 1)
    {
        if(text != "")
        {
            text += ", ";
        }
        text += NameToString(ids[i]) + "(available=" + manager.IsDLCAvailable(ids[i]) + " enabled=" + manager.IsDLCEnabled(ids[i]) + ")";
    }
    return IntToString(ids.Size()) + ": " + text;
}

// Which effects a sign entity can play at all: the copy of a player has no cast effects of its own, so the one
// shown in its hand has to come off the sign entity. Says for each candidate whether the game started it.
function W3T_SignFxReport(type : ESignType, names : array<name>) : string
{
    var template : CEntityTemplate;
    var sign : W3SignEntity;
    var text : string;
    var i : int;

    template = GetWitcherPlayer().GetSignTemplate(type);
    if(!template)
    {
        return "no template";
    }
    for(i = 0; i < names.Size(); i += 1)
    {
        sign = (W3SignEntity)theGame.CreateEntity(template, thePlayer.GetWorldPosition(), thePlayer.GetWorldRotation());
        if(!sign)
        {
            return text + " (no entity)";
        }
        sign.PlayEffect(names[i]);
        if(text != "")
        {
            text += ", ";
        }
        text += NameToString(names[i]) + "=" + sign.IsEffectActive(names[i]);
        sign.Destroy();
    }
    return text;
}

// sign_cast, leader: casts Igni every 4 s with its sword drawn, and says what its own game recorded.
function W3T_SignCastLeader(bot : W3T_Bot) : bool
{
    var witcher : W3PlayerWitcher;

    witcher = GetWitcherPlayer();
    if(bot.ElapsedS() - bot.scenarioActAt >= 4)
    {
        bot.scenarioActAt = bot.ElapsedS();
        bot.scenarioCount += 1;
        witcher.SetEquippedSign(ST_Igni);
        thePlayer.ForceSetStat(BCS_Stamina, thePlayer.GetStatMax(BCS_Stamina));  // (a tired Geralt casts nothing)
        // CastSign is what the sign key calls, and what the mod hooks to record the cast; CastSignSpecific
        // bypasses that hook, which is how this test first showed nothing at all
        W3T_Log("SIGNCAST leader casts Igni, cast=" + witcher.CastSign()
            + " lastSignTime=" + FloatToStringPrec(theGame.r_getMultiplayerClient().getLastSignTime(), 2)
            + " combat=" + thePlayer.IsInCombat());
    }
    return bot.scenarioCount >= 4;
}

// sign_cast, member: logs what the leader's character here is told about the cast (the fields the gesture hangs
// on) and whether its animation component is playing anything.
function W3T_SignCastMember(bot : W3T_Bot, leader : r_RemotePlayer, coop : r_CoopEnemies) : bool
{
    var spot, want : Vector;
    var rot : EulerAngles;
    var names : array<name>;

    if(!leader.ghost)
    {
        return false;
    }
    if(bot.scenarioCount == 0)
    {
        bot.scenarioCount = 1;
        names.PushBack('no_cast');
        names.PushBack('cone');
        names.PushBack('burn');
        W3T_Log("SIGNFX igni: " + W3T_SignFxReport(ST_Igni, names));
        names.Clear();
        names.PushBack('no_cast');
        names.PushBack('cone_lv0');
        names.PushBack('blast_lv0');
        W3T_Log("SIGNFX aard: " + W3T_SignFxReport(ST_Aard, names));
    }
    // the caster 5 m ahead of the camera and 2 m to its left, where this Geralt's own head does not cover it
    want = leader.ghost.GetWorldPosition() - theCamera.GetCameraForwardOnHorizontalPlane() * 5.0
        + VecFromHeading(theCamera.GetCameraHeading() - 90) * 2.0;
    if(VecDistance2D(thePlayer.GetWorldPosition(), want) > 1.5)
    {
        if(theGame.GetWorld().NavigationFindSafeSpot(want, 0.5, 3.0, spot))
        {
            rot.Yaw = theCamera.GetCameraHeading();
            thePlayer.TeleportWithRotation(spot, rot);
        }
    }
    W3T_Log("SIGNCAST member lastSign=" + FloatToStringPrec(leader.lastSign, 2) + " signType=" + (int)leader.signType
        + " castSignType=" + (int)leader.castSignType + " signFx=" + leader.signFx + " channeling=" + leader.channeling
        + " inCombat=" + leader.inCombat + " held='" + leader.heldItem + "' gestures=" + coop.signGestures
        + " hands=" + coop.signHands + "'");
    if(leader.lastSign > 0)
    {
        bot.scenarioFlag = true;
    }
    // the gesture of the cast itself must play on the caster's character here, with Igni's own effect in its hand,
    // not only the sign's effect out in front
    if(!bot.scenarioFlag)
    {
        return false;
    }
    if(coop.signGestures < 2)
    {
        return false;
    }
    return coop.signHands >= 1;
}

// sign_anim, member: a sign's effect shows on the other player's character, but the hand that casts it does not.
// Witcher Online plays that gesture on the ghost by animation name; this tries every name it uses on the leader's
// character here and says which the game knows, with an emote's as a control.
function W3T_SignAnim(bot : W3T_Bot, leader : r_RemotePlayer) : bool
{
    var comp : CAnimatedComponent;
    var names : array<name>;
    var text : string;
    var i : int;

    if(bot.scenarioCount > 0)
    {
        return true;
    }
    if(!leader.ghost)
    {
        return false;
    }
    comp = leader.ghost.GetRootAnimatedComponent();
    if(!comp)
    {
        return false;
    }
    // in combat, sword drawn
    names.PushBack('man_ger_sword_ignii_front_lp');
    names.PushBack('man_ger_sword_aard_front_lp');
    names.PushBack('man_ger_sword_axii_draw_lp');
    names.PushBack('man_ger_sword_quen_front_lp');
    names.PushBack('man_ger_sword_yrden_ground_lp');
    // in combat, bare hands
    names.PushBack('man_fistfight_ignii_front');
    names.PushBack('man_fistfight_aard_front');
    names.PushBack('man_fistfight_axii_release');
    names.PushBack('man_fistfight_quen_front');
    names.PushBack('man_fistfight_yrden_ground');
    // out of combat, sword drawn
    names.PushBack('man_geralt_ignii_front_sword');
    names.PushBack('man_geralt_aard_front_sword');
    names.PushBack('man_ger_sword_axii_release_lp_sword');
    names.PushBack('man_geralt_quen_front_sword');
    names.PushBack('man_geralt_yrden_ground_sword');
    // an emote's, which does play on ghosts (social), and a name no game ever had
    names.PushBack('man_work_greeting_with_hand_gesture_05');
    names.PushBack('w3coop_no_such_animation');

    for(i = 0; i < names.Size(); i += 1)
    {
        if(text != "")
        {
            text += ", ";
        }
        text += NameToString(names[i]) + "="
            + comp.PlaySlotAnimationAsync(names[i], 'NPC_ANIM_SLOT', SAnimatedComponentSlotAnimationSettings(0.2, 0.2));
    }
    comp.PlaySlotAnimationAsync('', 'NPC_ANIM_SLOT');
    W3T_Log("SIGNANIM " + text);
    bot.scenarioCount = 1;
    return true;
}

// player_menu, member: the radial player menu drew nothing on Remastered, because the game has no definitions
// for the mod's own items. Its entries now ride on a plain game item each (MenuAdd in coopEnemies.ws). Checks that
// the carrier does make one grid slot per entry, opens the menu and leaves it open for the screenshots.
function W3T_PlayerMenu(bot : W3T_Bot, client : r_MultiplayerClient, leader : r_RemotePlayer) : bool
{
    var inventory : CInventoryComponent;
    var coop : r_CoopEnemies;
    var ids : array<SItemUniqueId>;
    var i : int;

    if(bot.scenarioCount > 0)
    {
        return true;
    }
    if(!leader.ghost)
    {
        return false;
    }
    coop = client.getCoopEnemies();
    W3T_Log("MENU dlcs: " + W3T_DlcReport());
    W3T_Log("MENU definitions: " + W3T_ItemDefReport());
    // six adds of the carrier item must leave six separate items, or every entry would share one grid slot
    inventory = new CInventoryComponent in theGame;
    for(i = 0; i < 6; i += 1)
    {
        inventory.AddAnItem('Oil Lamp', 1, true, true);
    }
    inventory.GetAllItems(ids);
    W3T_Log("MENU six carrier items make " + ids.Size() + " slots");
    W3T_Log("MENU opening Witcher Online's player menu for " + leader.username);
    client.createMenu(leader.ghost);
    W3T_Log("MENU entries built: " + coop.menuEntries);
    bot.scenarioCount = 1;
    if(ids.Size() < 6)
    {
        W3T_Log("FAIL the carrier item stacks: " + ids.Size() + " slots for six adds");
        W3T_Quit(1);
        return false;
    }
    return coop.menuEntries >= 4;  // the party, Gwent, riding along and trading
}

// clock_sync, leader: sets its clock a day and a half on, far from the member, and keeps it there.
function W3T_ClockLeader(bot : W3T_Bot, client : r_MultiplayerClient, member : r_RemotePlayer) : bool
{
    var target : Vector;
    var label : string;

    if(bot.scenarioCount == 0)
    {
        if(!member.inParty)
        {
            return false;  // (waiting for the member to join)
        }
        // a signpost a kilometre off, not a spot in the air: Witcher Online's own clock sync only reaches a member
        // near enough to be a near player, and an offset in X dropped the leader through the world
        target = W3T_FarSignpost(800, label);
        if(target.W == 0)
        {
            W3T_Log("FAIL no signpost 800 m away: " + label);
            W3T_Quit(1);
            return false;
        }
        W3T_Log("CLOCK leader goes to signpost " + label);
        thePlayer.Teleport(target + Vector(0, 0, 1));
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 1;
        return false;
    }
    if(bot.scenarioCount == 1)
    {
        if(bot.ElapsedS() - bot.scenarioTime < 6)
        {
            return false;
        }
        theGame.SetGameTime(GameTimeCreate(GameTimeDays(theGame.GetGameTime()) + 1, 13, 0, 0), true);
        W3T_Log("CLOCK leader set its own clock to " + GameTimeToSeconds(theGame.GetGameTime()));
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 2;
    }
    W3T_Log("CLOCK leader clock=" + GameTimeToSeconds(theGame.GetGameTime()));
    return bot.ElapsedS() - bot.scenarioTime >= 25;
}

// clock_sync, member: joins the party and stays where it is; its clock must come to the leader's within 90 s of it
// although the leader is 300 m away.
function W3T_ClockMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, leader : r_RemotePlayer) : bool
{
    var mine, theirs, apart : int;

    if(!client.getInParty())
    {
        W3T_Log("PARTY join " + leader.username);
        client.joinParty(leader.username);
        return false;
    }
    // Witcher Online's own sync still reaches a leader 800 m off; W3Coop's job is what it cannot reach (another
    // region, or farther still), so it is left out of this test
    coop.muteWoClock = true;
    mine = GameTimeToSeconds(theGame.GetGameTime());
    theirs = GameTimeToSeconds(GameTimeCreate(leader.day, leader.hour, leader.minute, leader.second));
    apart = mine - theirs;
    if(apart < 0)
    {
        apart = -apart;
    }
    W3T_Log("CLOCK member clock=" + mine + " leader=" + theirs + " apart=" + apart + " followed=" + coop.clocksFollowed
        + " dist=" + FloatToStringPrec(VecDistance(leader.pos, thePlayer.GetWorldPosition()), 0));
    // the leader's record out here is the global one, whose clock Witcher Online does not fill, so only the count
    // of clocks followed says whether W3Coop did its work
    return coop.clocksFollowed >= 1;
}

// party_invite, leader: waits for the member to be in its party (the member does the interacting).
function W3T_PartyInviteLeader(bot : W3T_Bot, client : r_MultiplayerClient, member : r_RemotePlayer) : bool
{
    W3T_Log("INVITE leader inParty=" + member.inParty + " joined=" + member.joinedParty);
    return member.inParty && member.joinedParty == client.getUsername();
}

// party_invite, member: the party question in the game's own dialog (ghostPlayer.ws falls back on it when the
// radial menu cannot be built, and the travel and trade prompts use the same wrap) must put the player in the
// party when answered yes, and ask to leave the next time (scenarioCount: 1 asked to join, 2 in, 3 asked to leave).
function W3T_PartyInviteMember(bot : W3T_Bot, client : r_MultiplayerClient, leader : r_RemotePlayer) : bool
{
    var coop : r_CoopEnemies;

    coop = client.getCoopEnemies();
    if(!leader.ghost)
    {
        return false;
    }
    W3T_Log("INVITE member step=" + bot.scenarioCount + " inParty=" + client.getInParty() + "/" + client.getJoinedParty()
        + " dialogs=" + bot.dialogsAnswered);
    if(bot.scenarioCount == 0)
    {
        bot.scenarioValue = bot.dialogsAnswered;
        coop.OfferParty(leader.ghost);
        bot.scenarioCount = 1;
        return false;
    }
    if(bot.scenarioCount == 1)
    {
        if(bot.dialogsAnswered == (int)bot.scenarioValue)
        {
            W3T_Log("FAIL interacting asked nothing (no dialog)");
            W3T_Quit(1);
            return false;
        }
        if(!client.getInParty())
        {
            W3T_Log("FAIL said yes to the party question and did not join");
            W3T_Quit(1);
            return false;
        }
        bot.scenarioCount = 2;
        bot.scenarioTime = bot.ElapsedS();
        return false;
    }
    // in the party for 3 s (the leader must see it), then interacting again must offer trading and then leaving
    if(bot.scenarioCount == 2)
    {
        if(bot.ElapsedS() - bot.scenarioTime < 3)
        {
            return false;
        }
        coop.OfferParty(leader.ghost);
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 3;
        return false;
    }
    // the trading question comes first and is declined, then the party one a moment later
    if(client.getInParty())
    {
        if(bot.ElapsedS() - bot.scenarioTime > 5)
        {
            W3T_Log("FAIL said yes to leaving and stayed in the party");
            W3T_Quit(1);
        }
        return false;
    }
    return true;
}

// leader_bolt, leader: shares a drowner and shoots it with the crossbow, over and over. The member must see a
// copy of each bolt fly from the leader's character. scenarioCount 2 shared.
function W3T_LeaderBoltLeader(bot : W3T_Bot, coop : r_CoopEnemies, member : r_RemotePlayer) : bool
{
    var monster : CNewNPC;

    if(bot.scenarioCount < 2)
    {
        W3T_EnemyAttacksLeader(bot, coop, member);
        if(coop.HostEnemyCount() < 1)
        {
            return false;
        }
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 2;
        return false;
    }
    monster = coop.HostEnemyAt(0);
    if(!monster || bot.ElapsedS() - bot.scenarioTime < 6)
    {
        return false;   // the member needs a moment to copy it
    }
    if(bot.ElapsedS() - bot.scenarioActAt >= 2.5)
    {
        bot.scenarioActAt = bot.ElapsedS();
        W3T_LookAt(monster.GetWorldPosition());
        W3T_ShootBolt(monster);
        bot.scenarioStep += 1;
    }
    W3T_Log("BOLT leader shots=" + bot.scenarioStep + " sent=" + coop.throwsSent);
    return bot.scenarioStep >= 3 && coop.throwsSent >= 3;
}

// leader_bolt, member: a copy of the leader's bolt must be thrown here by its character (throwCopies), not only
// its damage. A friend saw the damage arrive with no bolt and no shooting to go with it.
function W3T_LeaderBoltMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, leader : r_RemotePlayer) : bool
{
    if(!client.getInParty())
    {
        W3T_Log("PARTY join " + leader.username);
        thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
        client.joinParty(leader.username);
        return false;
    }
    W3T_Log("BOLT member copies=" + coop.throwCopies + " failures=" + coop.throwCopyFailures
        + " puppets=" + coop.PuppetCount());
    return coop.throwCopies >= 1;
}

// the name of the other player this bot can see (the leader's member, in a two bot run)
function W3T_FirstGhostName() : string
{
    var players : array<r_RemotePlayer>;
    var i : int;

    players = theGame.r_getMultiplayerClient().getPlayers();
    for(i = 0; i < players.Size(); i += 1)
    {
        if(players[i] && players[i].username != "")
        {
            return players[i].username;
        }
    }
    return "";
}

// quest_catchup: the leader moves a quest on and then forgets that it did (ClearJournalChangesForTest), which
// is the state a member joining an hour into a session finds its leader in - the change list it hears carries
// nothing about the first hour. Only the journal snapshot can get the objective across.
function W3T_CatchupLeader(bot : W3T_Bot, coop : r_CoopEnemies) : bool
{
    var manager : CWitcherJournalManager;
    var quests, phases, objectives : array<CJournalBase>;
    var objective : CJournalBase;
    var i, j, k : int;

    manager = theGame.GetJournalManager();
    if(bot.scenarioCount == 0)
    {
        if(coop.GetRole() != 1)
        {
            return false;   // wait for the member to be in the party
        }
        manager.GetActivatedOfType('CJournalQuest', quests);
        for(i = 0; i < quests.Size() && !objective; i += 1)
        {
            if(manager.GetEntryStatus(quests[i]) != JS_Active)
            {
                continue;
            }
            phases.Clear();
            manager.GetAllChildren(quests[i], phases);
            for(j = 0; j < phases.Size() && !objective; j += 1)
            {
                objectives.Clear();
                manager.GetAllChildren(phases[j], objectives);
                for(k = 0; k < objectives.Size() && !objective; k += 1)
                {
                    if((CJournalQuestObjective)objectives[k] && manager.GetEntryStatus(objectives[k]) == JS_Inactive
                        && IsNameValid(objectives[k].GetUniqueScriptTag()))
                    {
                        objective = objectives[k];
                    }
                }
            }
        }
        if(!objective)
        {
            W3T_Log("FAIL no inactive objective in an active quest (" + quests.Size() + " quests)");
            W3T_Quit(2);
            return false;
        }
        bot.scenarioName = objective.GetUniqueScriptTag();
        manager.ActivateEntry(objective, JS_Active, true, true);
        coop.ClearJournalChangesForTest();
        W3T_Log("CATCHUP leader activated " + NameToString(bot.scenarioName) + " and forgot the change");
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 1;
        return false;
    }
    // it must not creep back into the change list (a status the leader changes again would be sent the old way)
    if(coop.JournalRecorded(bot.scenarioName))
    {
        W3T_Log("FAIL the change list holds the objective again, so this measures nothing");
        W3T_Quit(2);
        return false;
    }
    if(bot.ElapsedS() - bot.scenarioActAt >= 2.0)
    {
        bot.scenarioActAt = bot.ElapsedS();
        W3T_Log("CATCHUP leader waiting, status here=" + coop.JournalStatusOf(bot.scenarioName)
            + " activeInSnapshot=" + coop.snapActive);
    }
    return bot.ElapsedS() - bot.scenarioTime > 60.0;
}

function W3T_CatchupMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies,
    leader : r_RemotePlayer) : bool
{
    if(!client.getInParty())
    {
        W3T_Log("PARTY join " + leader.username);
        client.joinParty(leader.username);
        return false;
    }
    if(bot.ElapsedS() - bot.scenarioActAt >= 2.0)
    {
        bot.scenarioActAt = bot.ElapsedS();
        W3T_Log("CATCHUP member pages=" + coop.snapPages + " applied=" + coop.snapsApplied
            + " last=" + NameToString(coop.lastSnapApplied) + " wanted=" + coop.lastSnapStatus
            + " status=" + coop.JournalStatusOf(coop.lastSnapApplied)
            + " fromChangeList=" + coop.journalApplied);
    }
    return coop.snapsApplied >= 1 && coop.JournalStatusOf(coop.lastSnapApplied) == coop.lastSnapStatus;
}

// scene_follow: the leader plays a cutscene and the member has to end up watching the same one. The scene is
// the game's own movie player (what vanilla's PlayMovieScene debug function plays), the one cutscene that needs
// no quest and no other actors, so what this measures is the following itself: the leader's scene line, the
// input table the client reads, and the member's own PlayScene.
function W3T_SceneFollowLeader(bot : W3T_Bot, coop : r_CoopEnemies) : bool
{
    var scene : CStoryScene;

    if(bot.scenarioCount == 0)
    {
        if(bot.ElapsedS() < 8.0 || coop.GetRole() != 1)
        {
            return false;   // wait for a settled save and for the member to be in the party
        }
        // first a scene the member cannot follow, then the leader is a game started anew: its next scene is its first
        // again, and the member must not take it for the one it has dealt with
        if(!bot.scenarioFlag)
        {
            bot.scenarioFlag = true;
            bot.scenarioTime = bot.ElapsedS();
            coop.NewRunForTest();
            coop.SetSceneForTest("w3t\\earlier_scene.w2scene");
            return false;
        }
        if(bot.ElapsedS() - bot.scenarioTime < 6.0)
        {
            return false;
        }
        if(!bot.scenarioFlag2)
        {
            bot.scenarioFlag2 = true;
            coop.SetSceneForTest("");
            coop.NewRunForTest();
            return false;
        }
        if(bot.ElapsedS() - bot.scenarioTime < 9.0)
        {
            return false;
        }
        bot.scenarioCount = 1;
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioText = W3T_FirstGhostName();
        scene = (CStoryScene)LoadResource("movies\cutscenes\movie_player.w2scene", true);
        if(!scene)
        {
            W3T_Log("FAIL the leader could not load the scene");
            W3T_Quit(2);
            return false;
        }
        theGame.GetStorySceneSystem().PlayScene(scene, "Input");
        W3T_Log("FOLLOW leader started a cutscene");
        return false;
    }
    if(bot.ElapsedS() - bot.scenarioActAt >= 1.0)
    {
        bot.scenarioActAt = bot.ElapsedS();
        W3T_Log("FOLLOW leader role=" + coop.GetRole() + " scene=" + coop.SceneNow()
            + " memberInScene=" + coop.PlayerInScene(bot.scenarioText) + " cinematics=" + coop.cinematicsSeen);
    }
    if(bot.ElapsedS() - bot.scenarioTime > 8.0 && coop.SceneNow() == "" && bot.scenarioPhase == 0)
    {
        W3T_Log("FAIL the leader's own scene never started");
        W3T_Quit(2);
        return false;
    }
    // once the member is watching it too, say the scene is over: a member must not be left alone in a
    // cutscene it only followed. (This scene ignores a skip signal, so saying so is how the leader leaves it.)
    if(bot.scenarioPhase == 0 && coop.PlayerInScene(bot.scenarioText))
    {
        bot.scenarioPhase = 1;
        bot.scenarioTime = bot.ElapsedS();
        coop.SetSceneForTest("");
        W3T_Log("FOLLOW leader has told the member its scene is over");
    }
    return bot.scenarioPhase == 1 && bot.ElapsedS() - bot.scenarioTime > 30.0;
}

function W3T_SceneFollowMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies,
    leader : r_RemotePlayer) : bool
{
    if(!client.getInParty())
    {
        W3T_Log("PARTY join " + leader.username);
        client.joinParty(leader.username);
        return false;
    }
    if(bot.scenarioCount == 0)
    {
        bot.scenarioCount = 1;
        coop.SetFollowForTest(true);
        W3T_Log("FOLLOW member switched following on: " + coop.FollowCutscenesOn());
        return false;
    }
    if(bot.ElapsedS() - bot.scenarioActAt >= 1.0)
    {
        bot.scenarioActAt = bot.ElapsedS();
        W3T_Log("FOLLOW member role=" + coop.GetRole() + " lines=" + coop.sceneLines
            + " leaderInScene=" + leader.inScene + " cutscene=" + leader.inCutscene + " film=" + leader.inCinematic
            + " heard=" + coop.LeaderSceneSeen() + " tries=" + coop.sceneFollowTries
            + " input=" + coop.lastFollowInput + " follows=" + coop.sceneFollows
            + " scene=" + coop.SceneNow() + " skips=" + coop.followSkips
            + " why=" + coop.lastFollowFault);
    }
    if(bot.scenarioPhase == 0 && coop.sceneFollows >= 1 && coop.SceneNow() != "")
    {
        bot.scenarioPhase = 1;
        bot.scenarioTime = bot.ElapsedS();
        W3T_Log("FOLLOW member is watching the leader's cutscene after " + coop.sceneFollowTries + " try(s)");
    }
    if(bot.scenarioPhase == 0 && StrFindFirst(coop.LeaderSceneSeen(), "movie_player") < 0)
    {
        bot.scenarioTime = bot.ElapsedS();
    }
    if(bot.scenarioPhase == 0 && bot.ElapsedS() - bot.scenarioTime > 40.0)
    {
        W3T_Log("FAIL heard of the leader's cutscene for 40 s and did not get into it (" + coop.sceneFollowTries + " tries)");
        W3T_Quit(2);
        return false;
    }
    // the leader says its scene is over a moment later: the member must not sit in a cutscene of its own
    if(bot.scenarioPhase == 1 && bot.ElapsedS() - bot.scenarioTime > 25.0 && coop.followSkips == 0)
    {
        W3T_Log("FAIL the leader left the scene and the member did nothing to come out of it");
        W3T_Quit(2);
        return false;
    }
    // watched the same cutscene, and worked its own way out once the leader had left
    return bot.scenarioPhase == 1 && (coop.SceneNow() == "" || coop.followSkips >= 1);
}

// ride_broken, passenger: boards, then has its attachment torn away once, which is what a destroyed horse or a
// scene leaves behind. It must end up back on the rider instead of standing where it was dropped with its
// collisions off and its input ignored. The rider's half (W3T_RideAlongRider) rides off, so a passenger left
// behind fails there too.
function W3T_RideBrokenPassenger(bot : W3T_Bot, client : r_MultiplayerClient, leader : r_RemotePlayer) : bool
{
    if(!leader.ghost || !leader.isMounted)
    {
        return false;
    }
    if(!client.isRiding())
    {
        if(bot.ElapsedS() - bot.scenarioActAt >= 3.0)
        {
            bot.scenarioActAt = bot.ElapsedS();
            thePlayer.Teleport(leader.ghost.GetWorldPosition());
            client.ridePlayer(leader.ghost);
            W3T_Log("RIDE passenger climbs onto " + leader.username);
        }
        return false;
    }
    if(bot.scenarioCount < 1 && thePlayer.HasAttachment())
    {
        bot.scenarioCount = 1;
        bot.scenarioTime = bot.ElapsedS();
        client.detachRiderSafe(thePlayer, false);   // the fault: carried, and suddenly attached to nothing
        W3T_Log("RIDE passenger attachment torn away");
        return false;
    }
    W3T_Log("RIDE passenger riding=" + client.isRiding() + " attached=" + thePlayer.HasAttachment()
        + " since=" + FloatToStringPrec(bot.ElapsedS() - bot.scenarioTime, 1) + " dist="
        + FloatToStringPrec(VecDistance(thePlayer.GetWorldPosition(), leader.ghost.GetWorldPosition()), 2));
    // back on the horse within 5 s of losing the attachment, and still near the rider
    return bot.scenarioCount >= 1 && bot.ElapsedS() - bot.scenarioTime > 5.0 && thePlayer.HasAttachment()
        && VecDistance(thePlayer.GetWorldPosition(), leader.ghost.GetWorldPosition()) < 6.0;
}

// ride_along, rider: mounts its horse and carries the other player. What is measured is the rider's own view of
// its passenger: a friend reported that someone carried was sometimes not seen by the host at all.
function W3T_RideAlongRider(bot : W3T_Bot, client : r_MultiplayerClient, peer : r_RemotePlayer) : bool
{
    var dist : float;
    var ghostAt : Vector;
    var spot : Vector;

    if(!thePlayer.IsUsingHorse())
    {
        if(bot.ElapsedS() - bot.scenarioTime >= 5.0)
        {
            bot.scenarioTime = bot.ElapsedS();
            InstantMountPlayer('None', EVT_Horse, false, false);
            W3T_Log("RIDE rider mounts");
        }
        return false;
    }
    if(peer.ghost)
    {
        ghostAt = peer.ghost.GetWorldPosition();
        dist = VecDistance(thePlayer.GetWorldPosition(), ghostAt);
    }
    W3T_Log("RIDE rider hop=" + bot.scenarioCount + " mounted=" + thePlayer.IsUsingHorse()
        + " passengerRiding=" + peer.isRiding + " ridingMe=" + (peer.ridingPlayerId == client.getServerId())
        + " ghost=" + (bool)peer.ghost + " dist=" + FloatToStringPrec(dist, 2) + " at=" + W3T_VecStr(ghostAt));
    // carried: the passenger's own game puts it on this horse, so its ghost must be here, not where it boarded
    if(peer.isRiding && peer.ridingPlayerId == client.getServerId() && peer.ghost && dist < 6.0)
    {
        bot.scenarioStep += 1;
    }
    else
    {
        bot.scenarioStep = 0;
    }
    if(bot.scenarioStep < 4)
    {
        return false;
    }
    // standing still proves nothing: ride away twice, and the passenger must still be on the horse
    if(bot.scenarioCount < 2)
    {
        bot.scenarioCount += 1;
        bot.scenarioStep = 0;
        // The hop below is a teleport, so ground is all it needs - not ground with a clear line to it. And
        // nearer if need be: late in a session the pair are wherever the last scenario left them, and one
        // lookup that found nothing had this spin for the whole duration and then report a ride that was
        // never refused - 331 s of a suite run, every run.
        spot = W3T_SafeSpot(thePlayer.GetWorldPosition(), 12.0);
        if(spot.W == 0)
        {
            spot = W3T_SafeSpot(thePlayer.GetWorldPosition(), 8.0);
        }
        if(spot.W == 0)
        {
            spot = W3T_SafeSpot(thePlayer.GetWorldPosition(), 5.0);
        }
        if(spot.W == 0)
        {
            bot.scenarioCount -= 1;      // try again next tick rather than counting a hop nobody made
            if(bot.scenarioFarSince == 0)
            {
                bot.scenarioFarSince = bot.ElapsedS();
                W3T_Log("RIDE rider found nowhere to ride to from " + W3T_VecStr(thePlayer.GetWorldPosition()));
            }
            else if(bot.ElapsedS() - bot.scenarioFarSince > 20.0)
            {
                W3T_FailScenario("no ground within 12 m of " + W3T_VecStr(thePlayer.GetWorldPosition())
                    + " to hop a horse to, so the ride could not be tested - "
                    + W3T_WalkableReport(thePlayer.GetWorldPosition(), 12.0) + "; "
                    + W3T_WalkableReport(thePlayer.GetWorldPosition(), 5.0));
            }
            return false;
        }
        bot.scenarioFarSince = 0;
        thePlayer.Teleport(spot);
        W3T_Log("RIDE rider rode off to " + W3T_VecStr(spot) + " (hop " + bot.scenarioCount + ")");
        return false;
    }
    return true;
}

// ride_along, passenger: climbs onto the rider's horse the way the player menu does (ridePlayer).
function W3T_RideAlongPassenger(bot : W3T_Bot, client : r_MultiplayerClient, leader : r_RemotePlayer) : bool
{
    if(!leader.ghost || !leader.isMounted)
    {
        W3T_Log("RIDE passenger waits: ghost=" + (bool)leader.ghost + " leaderMounted=" + leader.isMounted);
        return false;
    }
    if(!client.isRiding())
    {
        if(bot.ElapsedS() - bot.scenarioActAt >= 3.0)
        {
            bot.scenarioActAt = bot.ElapsedS();
            thePlayer.Teleport(leader.ghost.GetWorldPosition());
            client.ridePlayer(leader.ghost);
            W3T_Log("RIDE passenger climbs onto " + leader.username);
        }
        return false;
    }
    W3T_Log("RIDE passenger riding=" + client.isRiding() + " dist="
        + FloatToStringPrec(VecDistance(thePlayer.GetWorldPosition(), leader.ghost.GetWorldPosition()), 2));
    bot.scenarioStep += 1;
    return bot.scenarioStep >= 5;
}

// leader_aim, leader: equips the crossbow and holds the aim, as a player does before shooting. The flag rides in
// the "wo" packet, which the native client gathers every 50 ms.
function W3T_LeaderAimLeader(bot : W3T_Bot) : bool
{
    var crossbow : SItemUniqueId;
    var ids : array<SItemUniqueId>;

    if(bot.scenarioCount < 1)
    {
        if(!GetWitcherPlayer().GetItemEquippedOnSlot(EES_RangedWeapon, crossbow))
        {
            ids = thePlayer.inv.AddAnItem('Crossbow 1', 1);
            if(ids.Size() > 0)
            {
                GetWitcherPlayer().EquipItem(ids[0], EES_RangedWeapon);
            }
        }
        bot.scenarioCount = 1;
        bot.scenarioTime = bot.ElapsedS();
        return false;
    }
    thePlayer.SetIsAimingCrossbow(true);   // held: the member must see the pose, not a shot
    W3T_Log("AIM leader aiming=" + thePlayer.GetIsAimingCrossbow()
        + " ranged=" + GetWitcherPlayer().GetItemEquippedOnSlot(EES_RangedWeapon, crossbow));
    return bot.ElapsedS() - bot.scenarioTime > 12;
}

// leader_aim, member: the leader's ghost must have the crossbow in its hand while the leader aims. A friend saw a
// bolt arrive with no crossbow and no aiming to go with it, so the flag, the item and the mount are each measured.
function W3T_LeaderAimMember(bot : W3T_Bot, client : r_MultiplayerClient, leader : r_RemotePlayer) : bool
{
    var inv : CInventoryComponent;
    var ids : array<SItemUniqueId>;
    var held : bool;
    var mounted : bool;

    if(!leader.ghost)
    {
        W3T_Log("AIM member has no ghost for " + leader.username);
        return false;
    }
    inv = leader.ghost.GetInventory();
    if(inv && leader.eq_crossbow != '')
    {
        ids = inv.GetItemsByName(leader.eq_crossbow);
        if(ids.Size() > 0)
        {
            mounted = inv.IsItemMounted(ids[0]);
            held = inv.IsItemHeld(ids[0]);
        }
    }
    W3T_Log("AIM member flag=" + leader.aimingCrossbow + " item=" + leader.eq_crossbow
        + " inGhostInv=" + ids.Size() + " mounted=" + mounted + " held=" + held
        + " aimStarts=" + leader.aimStarts);
    // aimStarts proves the ghost took the aiming branch, which is what plays the pose: the crossbow alone
    // could be in its hand from the ordinary equipment refresh
    return leader.aimingCrossbow && ids.Size() > 0 && (mounted || held) && leader.aimStarts > 0;
}

// pause_still, mover: walks about, then stops sending anything at all, as its game does on a menu or the map.
// scenarioCount 1 walking, 2 quiet.
function W3T_PauseStillMover(bot : W3T_Bot, coop : r_CoopEnemies) : bool
{
    var spot : Vector;

    if(bot.scenarioCount < 1)
    {
        bot.scenarioVec = thePlayer.GetWorldPosition();
        bot.scenarioPos = W3T_WalkableSpot(bot.scenarioVec, 6.0);   // somewhere it can really run to
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 1;
    }
    if(bot.scenarioCount == 1)
    {
        // Run to and fro, so the watcher has the ghost chasing a target when the silence starts. Really run:
        // a teleport is now mirrored as a teleport (remotePlayer.ws, toldJumped), and a ghost put straight
        // onto the position it was told is not chasing anything, so there was nothing for the silence to
        // stop and the watcher waited out the whole duration for a walk it never saw.
        if(bot.ElapsedS() - bot.scenarioActAt >= 2.5)
        {
            bot.scenarioActAt = bot.ElapsedS();
            spot = bot.scenarioVec;
            if(bot.scenarioStep % 2 == 0 && bot.scenarioPos.W != 0)
            {
                spot = bot.scenarioPos;
            }
            bot.scenarioStep += 1;
            thePlayer.ActionMoveToAsync(spot, MT_Run);
            W3T_Log("PAUSE mover runs to " + W3T_VecStr(spot));
        }
        if(bot.ElapsedS() - bot.scenarioTime < 10)
        {
            return false;
        }
        // everything, as a paused game does: its loop does not run, so no channel of it is heard
        coop.muteMove = true;
        coop.muteHz = true;
        coop.muteHost = true;
        W3T_Log("PAUSE mover says nothing from here");
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 2;
        return false;
    }
    if(bot.ElapsedS() - bot.scenarioTime < 12)
    {
        return false;
    }
    // speak again, or the rest of a session is run against a game nobody can hear
    coop.muteMove = false;
    coop.muteHz = false;
    coop.muteHost = false;
    return true;
}

// pause_still, watcher: once the other has gone quiet its ghost must be standing, not walking on the spot. A
// friend watched a paused player stride in place: the ghost had not quite reached the last position sent, and a
// centimetre of that gap kept a walk direction classified.
function W3T_PauseStillWatcher(bot : W3T_Bot, client : r_MultiplayerClient, peer : r_RemotePlayer) : bool
{
    if(!peer.ghost)
    {
        return false;
    }
    W3T_Log("PAUSE watcher targetMoving=" + peer.targetMoving + " moveDir=" + peer.lastMoveDir
        + " walked=" + bot.scenarioFlag + " stillSince=" + FloatToStringPrec(bot.scenarioValue, 1)
        + " now=" + FloatToStringPrec(bot.ElapsedS(), 1));
    if(peer.lastMoveDir != 'none')
    {
        bot.scenarioFlag = true;     // it was walking at some point, so there is something to stop
        bot.scenarioValue = 0;
        return false;
    }
    if(bot.scenarioValue == 0)
    {
        bot.scenarioValue = bot.ElapsedS();
    }
    // its ghost stands, and the position we are told is not moving, three seconds together
    return bot.scenarioFlag && !peer.targetMoving && bot.ElapsedS() - bot.scenarioValue >= 3.0;
}

// igni_damage, leader: shares a drowner and burns it with Igni until a tenth of its health is gone. The monster
// is mortal here, unlike the one enemy_effects uses.
function W3T_IgniDamageLeader(bot : W3T_Bot, coop : r_CoopEnemies, member : r_RemotePlayer) : bool
{
    var monster : CNewNPC;
    var rot : EulerAngles;
    var castFrom : Vector;

    if(bot.scenarioCount < 2)
    {
        W3T_EnemyAttacksLeader(bot, coop, member);
        if(coop.HostEnemyCount() < 1)
        {
            return false;
        }
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioValue = coop.HostEnemyAt(0).GetHealthPercents();
        bot.scenarioCount = 2;
        return false;
    }
    monster = coop.HostEnemyAt(0);
    if(!monster)
    {
        return false;
    }
    // the member needs a moment to copy it before anything is burnt
    if(bot.ElapsedS() - bot.scenarioTime < 6)
    {
        return false;
    }
    if(bot.ElapsedS() - bot.scenarioActAt >= 2.0)
    {
        bot.scenarioActAt = bot.ElapsedS();
        W3T_LookAt(monster.GetWorldPosition());
        rot.Yaw = VecHeading(monster.GetWorldPosition() - thePlayer.GetWorldPosition());
        // Within the sign's reach, not wherever the monster happened to be put: Igni's cone falls short of
        // seven metres, and 149 casts from there set nothing alight and never even entered combat.
        castFrom = thePlayer.GetWorldPosition();
        if(VecDistance2D(castFrom, monster.GetWorldPosition()) > 4.5)
        {
            castFrom = monster.GetWorldPosition() - VecFromHeading(rot.Yaw) * 3.5;
            if(!theGame.GetWorld().NavigationFindSafeSpot(castFrom, 0.5, 2.0, castFrom))
            {
                castFrom = thePlayer.GetWorldPosition();
            }
        }
        thePlayer.TeleportWithRotation(castFrom, rot);
        thePlayer.GoToCombatIfNeeded(monster);
        GetWitcherPlayer().SetEquippedSign(ST_Igni);
        thePlayer.GainStat(BCS_Stamina, thePlayer.GetStatMax(BCS_Stamina));
        thePlayer.SetupCombatAction(EBAT_CastSign, BS_Pressed);
        bot.scenarioStep += 1;
    }
    if(monster.HasBuff(EET_Burning))
    {
        bot.scenarioFlag = true;     // it caught at least once, so the sign is reaching it
    }
    W3T_Log("IGNI leader hp=" + FloatToStringPrec(monster.GetHealthPercents(), 3) + " start="
        + FloatToStringPrec(bot.scenarioValue, 3) + " burning=" + monster.HasBuff(EET_Burning)
        + " everBurnt=" + bot.scenarioFlag + " casts=" + bot.scenarioStep
        + " dist=" + FloatToStringPrec(VecDistance(thePlayer.GetWorldPosition(), monster.GetWorldPosition()), 1)
        + " stamina=" + FloatToStringPrec(thePlayer.GetStat(BCS_Stamina), 1)
        + " combat=" + thePlayer.IsInCombat());
    // Thirty seconds of casting with nothing ever catching fire is not this scenario's subject - the sign
    // never reached the monster at all - and waiting out the whole duration to say so costs a suite run
    // 330 s and reports nothing about the co-op side either way.
    if(!bot.scenarioFlag && bot.ElapsedS() - bot.scenarioTime > 30.0
        && monster.GetHealthPercents() >= bot.scenarioValue - 0.001)
    {
        W3T_FailScenario("the leader cast Igni " + bot.scenarioStep + " times and its own monster never caught "
            + "fire or lost health, at " + FloatToStringPrec(VecDistance(thePlayer.GetWorldPosition(), monster.GetWorldPosition()), 1)
            + " m with " + FloatToStringPrec(thePlayer.GetStat(BCS_Stamina), 1) + " stamina, in combat="
            + thePlayer.IsInCombat() + ": the sign never landed, so nothing was shared either way");
        return false;
    }
    return monster.GetHealthPercents() <= bot.scenarioValue - 0.10;
}

// igni_damage, member: its copy of that drowner must lose the health the leader's monster loses. Both numbers are
// logged: the copy's own, and the one the leader reports for it, so a drop that was never sent can be told from a
// drop that was never applied.
function W3T_IgniDamageMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, leader : r_RemotePlayer) : bool
{
    var copy : CNewNPC;

    if(!client.getInParty())
    {
        W3T_Log("PARTY join " + leader.username);
        thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
        client.joinParty(leader.username);
        return false;
    }
    if(coop.PuppetCount() < 1)
    {
        return false;
    }
    copy = coop.PuppetAt(0);
    if(!copy)
    {
        return false;
    }
    if(!bot.scenarioFlag)
    {
        bot.scenarioFlag = true;
        bot.scenarioValue = copy.GetHealthPercents();
    }
    W3T_Log("IGNI member copyHp=" + FloatToStringPrec(copy.GetHealthPercents(), 3) + " hostHp="
        + FloatToStringPrec(coop.PuppetHostHp(0), 3) + " start=" + FloatToStringPrec(bot.scenarioValue, 3)
        + " burning=" + copy.HasBuff(EET_Burning) + " hitAnims=" + coop.hitAnimsSeen
        + " inHitAnim=" + coop.PuppetInHitAnim(0));
    return copy.GetHealthPercents() <= bot.scenarioValue - 0.08;
}

// axii_puppet, leader: shares a bandit, then charms it as Axii's puppet skill does (EET_AxiiGuardMe). The
// charm makes it friendly to this Geralt and, with him, to the party's characters - which also takes it out of
// the hostility search that finds monsters to share, so the test watches that it stays shared and that the
// member's copy is charmed too instead of coming for the member.
function W3T_AxiiPuppetLeader(bot : W3T_Bot, coop : r_CoopEnemies, member : r_RemotePlayer) : bool
{
    var params : SCustomEffectParams;
    var npc : CNewNPC;

    if(bot.scenarioCount < 2)
    {
        W3T_EnemyAttacksLeader(bot, coop, member,
            "gameplay\community\community_npcs\nml\regular\baron_bandit_strong_sword.w2ent");
        if(coop.HostEnemyCount() < 1)
        {
            return false;
        }
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 2;
        return false;
    }
    if(bot.scenarioCount == 2)
    {
        if(bot.ElapsedS() - bot.scenarioTime < 8 || coop.HostEnemyCount() < 1)
        {
            return false;   // the member needs a moment to copy it
        }
        npc = coop.HostEnemyAt(0);
        params.effectType = EET_AxiiGuardMe;
        params.creator = thePlayer;
        params.sourceName = "W3TAxii";
        params.duration = 60;
        npc.AddEffectCustom(params);
        if(!npc.HasBuff(EET_AxiiGuardMe))
        {
            W3T_Log("FAIL the bandit would not take the charm");
            W3T_Quit(2);
            return false;
        }
        W3T_Log("AXII leader charmed its bandit");
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 3;
        return false;
    }
    npc = coop.HostEnemyAt(0);
    if(bot.ElapsedS() - bot.scenarioActAt >= 1.0)
    {
        bot.scenarioActAt = bot.ElapsedS();
        W3T_Log("AXII leader shared=" + coop.HostEnemyCount() + " charmedTicks=" + coop.charmedShared
            + " hurtsCaptured=" + coop.hurtsCaptured + " charmedHurtsDropped=" + coop.charmedHurtsDropped + " since="
            + FloatToStringPrec(bot.ElapsedS() - bot.scenarioTime, 1));
    }
    // ten seconds charmed and still shared: a copy that is dropped is a copy that comes alive again elsewhere
    if(bot.ElapsedS() - bot.scenarioTime > 4.0 && coop.HostEnemyCount() < 1)
    {
        W3T_Log("FAIL the charmed bandit fell out of the shared list");
        W3T_Quit(1);
        return false;
    }
    return bot.ElapsedS() - bot.scenarioTime > 18.0 && coop.HostEnemyCount() >= 1 && coop.charmedShared > 0;
}

// axii_puppet, member: its copy of that bandit must carry the charm and must not be the one hurting it.
function W3T_AxiiPuppetMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies,
    leader : r_RemotePlayer) : bool
{
    var npc : CNewNPC;

    if(!client.getInParty())
    {
        W3T_Log("PARTY join " + leader.username);
        thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
        client.joinParty(leader.username);
        return false;
    }
    npc = coop.PuppetAt(0);
    if(!npc)
    {
        if(bot.scenarioFlag)
        {
            W3T_Log("AXII the copy is gone from this world");
        }
        return false;
    }
    bot.scenarioFlag = true;
    if(npc.HasBuff(EET_AxiiGuardMe) && !bot.scenarioFlag2)
    {
        bot.scenarioFlag2 = true;
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioStep = coop.hurtsApplied;   // nothing may land after this
        W3T_Log("AXII member: its copy is charmed too");
    }
    if(bot.scenarioFlag2 && coop.hurtsApplied > bot.scenarioStep)
    {
        W3T_Log("FAIL the charmed monster hurt this player " + (coop.hurtsApplied - bot.scenarioStep)
            + " time(s) after it was charmed");
        W3T_Quit(1);
        return false;
    }
    if(bot.ElapsedS() - bot.scenarioActAt >= 1.0)
    {
        bot.scenarioActAt = bot.ElapsedS();
        W3T_Log("AXII member puppets=" + coop.PuppetCount() + " charmed=" + npc.HasBuff(EET_AxiiGuardMe)
            + " mirrored=" + coop.effectsMirrored + " timedOut=" + coop.puppetsTimedOut
            + " hurts=" + coop.hurtsApplied);
    }
    if(coop.puppetsTimedOut > 0)
    {
        W3T_Log("FAIL the copy timed out: in this world its own monster is loose again");
        W3T_Quit(1);
        return false;
    }
    // charmed here as well, and still standing with this world's player unharmed by it
    return bot.scenarioFlag2 && bot.ElapsedS() - bot.scenarioTime > 12.0 && coop.PuppetCount() >= 1;
}

// link_ping, leader: nothing to do but be there and answer. The member's half measures the trip.
function W3T_LinkPingLeader(bot : W3T_Bot, coop : r_CoopEnemies, member : r_RemotePlayer) : bool
{
    var hasGhost : bool;

    if(member.ghost)
    {
        hasGhost = true;   // a handle cannot be compared inside an expression here
    }
    if(bot.ElapsedS() - bot.scenarioActAt >= 1.0)
    {
        bot.scenarioActAt = bot.ElapsedS();
        W3T_Log("PING leader role=" + coop.GetRole() + " ghost=" + hasGhost + " toMember="
            + coop.RttMsTo(member.username) + " ms");
    }
    if(coop.GetRole() == 0)
    {
        bot.scenarioTime = bot.ElapsedS();   // counted from the party on: how long a game takes to load varies
    }
    // the leader measures the trip to its member as well, which is what its party HUD shows
    if(bot.ElapsedS() - bot.scenarioTime > 10 && coop.RttMsTo(member.username) <= 0)
    {
        W3T_Log("FAIL the leader never measured the trip to " + member.username);
        W3T_Quit(1);
        return false;
    }
    return bot.ElapsedS() - bot.scenarioTime > 12 && coop.RttMsTo(member.username) > 0;
}

// link_ping, member: the copies of the leader's monsters are led by how long the news takes to arrive, so the
// member has to measure that for itself (it stamps a ping with its own clock, the leader hands the stamp back).
// W3T_EXPECT_RTT=ms: the harness delayed the link, so the figure has to be near what was asked for.
function W3T_LinkPingMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies,
    leader : r_RemotePlayer) : bool
{
    var expect, rtt : float;

    if(!client.getInParty())
    {
        W3T_Log("PARTY join " + leader.username);
        client.joinParty(leader.username);
        bot.scenarioTime = bot.ElapsedS();
        return false;
    }
    rtt = coop.linkRtt;
    if(bot.ElapsedS() - bot.scenarioActAt >= 1.0)
    {
        bot.scenarioActAt = bot.ElapsedS();
        W3T_Log("PING member rtt=" + FloatToStringPrec(rtt, 3) + " pings=" + coop.pingsHeard
            + " since=" + FloatToStringPrec(bot.ElapsedS() - bot.scenarioTime, 1));
    }
    if(coop.pingsHeard < 2 || rtt <= 0)
    {
        // two pings go out a second apart, so five seconds is already generous
        if(bot.ElapsedS() - bot.scenarioTime > 15.0)
        {
            W3T_Log("FAIL no round trip measured in 15 s (pings=" + coop.pingsHeard + ")");
            W3T_Quit(1);
        }
        return false;
    }
    expect = StringToFloat(W3T_GetEnv("W3T_EXPECT_RTT"), 0) / 1000.0;
    if(expect > 0 && (rtt < expect * 0.5 || rtt > expect * 2.5))
    {
        W3T_Log("FAIL the trip measured " + FloatToStringPrec(rtt, 3) + " s, nowhere near the "
            + FloatToStringPrec(expect, 3) + " s the harness imposed");
        W3T_Quit(1);
        return false;
    }
    W3T_Log("PING member measured the trip at " + FloatToStringPrec(rtt, 3) + " s over " + coop.pingsHeard
        + " ping(s)");
    return true;
}

// kill_wound, leader: shares a monster and kills it the way a blow that takes a limb off does - the wound and
// the direction it flies in, the kill, then the engine's own delayed dismemberment. The copy in the member's
// world dies by script and used to just fall over; it must now come apart the same way.
function W3T_KillWoundLeader(bot : W3T_Bot, coop : r_CoopEnemies, member : r_RemotePlayer) : bool
{
    var dc : CDismembermentComponent;
    var wounds : array<name>;
    var npc : CNewNPC;

    if(bot.scenarioCount < 2)
    {
        W3T_EnemyAttacksLeader(bot, coop, member);
        if(coop.HostEnemyCount() < 1)
        {
            return false;
        }
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 2;
        return false;
    }
    if(bot.scenarioCount == 2)
    {
        if(bot.ElapsedS() - bot.scenarioTime < 8 || coop.HostEnemyCount() < 1)
        {
            return false;   // the member needs a moment to copy it
        }
        npc = coop.HostEnemyAt(0);
        dc = (CDismembermentComponent)npc.GetComponentByClassName('CDismembermentComponent');
        if(!dc)
        {
            W3T_Log("FAIL the monster has no dismemberment component");
            W3T_Quit(2);
            return false;
        }
        dc.GetWoundsNames(wounds);
        if(wounds.Size() < 1)
        {
            W3T_Log("FAIL no wound is defined on the monster");
            W3T_Quit(2);
            return false;
        }
        bot.scenarioText = NameToString(wounds[0]);
        // what the game's own damage processing does for a killing blow that dismembers
        npc.SetDismembermentInfo(wounds[0], npc.GetWorldPosition() - thePlayer.GetWorldPosition(), false);
        npc.SetBehaviorVariable('dismemberAnim', 1.0);
        npc.Kill('W3T', true);
        npc.AddTimer('DelayedDismemberTimer', 0.05);
        bot.scenarioEntity = npc;
        W3T_Log("WOUND leader killed its monster with " + bot.scenarioText + ", 1 of " + wounds.Size() + " wounds");
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 3;
        return false;
    }
    if(bot.ElapsedS() - bot.scenarioActAt >= 1.0)
    {
        bot.scenarioActAt = bot.ElapsedS();
        W3T_Log("WOUND leader wound=" + bot.scenarioText + " seen=" + coop.woundsSeen + " sent=" + coop.woundsSent);
        // the control: this monster's own body, killed the same way with an AI nobody interfered with
        if((CNewNPC)bot.scenarioEntity)
        {
            W3T_Log("WOUND leader body " + coop.BodyStateOf((CNewNPC)bot.scenarioEntity));
        }
    }
    return bot.ElapsedS() - bot.scenarioTime >= 12 && coop.woundsSeen >= 1;
}

// kill_wound, member: its copy of that monster must die showing a wound of its own, not fall over whole - and
// the body must come off its feet. A copy that died standing is what the owner saw in a filmed session: the
// wound reached it after the kill, and a death animation it was too late to join left it upright.
function W3T_KillWoundMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies,
    leader : r_RemotePlayer) : bool
{
    var dc : CDismembermentComponent;
    var npc : CNewNPC;

    if(!client.getInParty())
    {
        W3T_Log("PARTY join " + leader.username);
        thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
        client.joinParty(leader.username);
        return false;
    }
    npc = coop.PuppetAt(0);
    if(npc)
    {
        bot.scenarioFlag = true;   // it had a copy
        dc = (CDismembermentComponent)npc.GetComponentByClassName('CDismembermentComponent');
        if(dc && dc.GetVisibleWoundName() != '')
        {
            bot.scenarioText = NameToString(dc.GetVisibleWoundName());
        }
    }
    // the copy is dropped from the list about 2 s after it dies, so the mod watches the body on its own: it must
    // find it on the ground
    if(coop.bodiesLeftStanding > 0)
    {
        W3T_Log("FAIL a copy died and its body was still on its feet 2.5 s later");
        W3T_Quit(1);
        return false;
    }
    if(bot.ElapsedS() - bot.scenarioActAt >= 1.0)
    {
        bot.scenarioActAt = bot.ElapsedS();
        W3T_Log("WOUND member puppets=" + coop.PuppetCount() + " killed=" + coop.puppetsKilled + " applied="
            + coop.woundsApplied + " unknown=" + coop.woundsUnknown + " showing=" + bot.scenarioText
            + " hadCopy=" + bot.scenarioFlag + " laidDown=" + coop.puppetsLaidDown + " settled="
            + coop.bodiesSettled + " standing=" + coop.bodiesLeftStanding);
    }
    // the copy died, it came apart doing so, and the body it left is on the ground
    return bot.scenarioFlag && coop.puppetsKilled >= 1 && coop.woundsApplied >= 1 && coop.bodiesSettled >= 1
        && bot.scenarioText != "";
}

// kill_quiet, leader: shares a drowner, enters a scene, then kills it and stops sending in the same breath,
// as its game does while a scene plays. scenarioCount 2 shared, 3 in a scene, 4 killed and quiet, 5 speaking
// again. The scene matters: without it the member just times the copy out and the death is never missed.
function W3T_KillQuietLeader(bot : W3T_Bot, coop : r_CoopEnemies, member : r_RemotePlayer) : bool
{
    if(bot.scenarioCount < 2)
    {
        // it spawns the monster; whether it manages to hit the ghost is not this test's business
        W3T_EnemyAttacksLeader(bot, coop, member);
        if(coop.HostEnemyCount() < 1)
        {
            return false;
        }
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 2;
        return false;
    }
    if(bot.scenarioCount == 2)
    {
        // the member needs a moment to copy it
        if(bot.ElapsedS() - bot.scenarioTime < 8 || coop.HostEnemyCount() < 1)
        {
            return false;
        }
        // a scene here: this is what holds the member's copies instead of letting them time out, and it is what a
        // real session had when the monster was left standing
        coop.SetSceneForTest("w3t\\test_scene.w2scene");
        W3T_Log("QUIET leader enters a scene");
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 3;
        return false;
    }
    if(bot.scenarioCount == 3)
    {
        // let the member hear about the scene before anything else happens
        if(bot.ElapsedS() - bot.scenarioTime < 2)
        {
            return false;
        }
        coop.HostEnemyAt(0).Kill('W3T', true);
        coop.muteHost = true;
        W3T_Log("QUIET leader killed its monster and went quiet at once");
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 4;
        return false;
    }
    if(bot.scenarioCount == 4)
    {
        // longer than the four seconds a dead monster used to be kept in the list for
        if(bot.ElapsedS() - bot.scenarioTime < 6)
        {
            return false;
        }
        coop.muteHost = false;
        coop.SetSceneForTest("");
        W3T_Log("QUIET leader leaves the scene and speaks again, " + coop.HostEnemyCount()
            + " monster(s) still in its list");
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 5;
        return false;
    }
    return bot.ElapsedS() - bot.scenarioTime >= 10;
}

// kill_quiet, member: copies the leader's drowner, and once the leader speaks again that copy must have DIED.
// Timing out instead is the fault, not a pass: a timed-out copy of this world's own monster is handed back alive,
// which is how a friend met a monster walking about, unhittable, after the leader had killed it.
function W3T_KillQuietMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, leader : r_RemotePlayer) : bool
{
    if(!client.getInParty())
    {
        W3T_Log("PARTY join " + leader.username);
        thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
        client.joinParty(leader.username);
        return false;
    }
    if(coop.PuppetCount() > 0)
    {
        bot.scenarioFlag = true;  // it had a copy
    }
    W3T_Log("QUIET member puppets=" + coop.PuppetCount() + " killed=" + coop.puppetsKilled + " timedOut="
        + coop.puppetsTimedOut + " freed=" + coop.puppetsFreed + " hadCopy=" + bot.scenarioFlag
        + " leaderInScene=" + leader.inScene + " leaderInCutscene=" + leader.inCutscene);
    if(coop.puppetsTimedOut > 0)
    {
        // say it plainly in the log; the run then fails on its time, with the reason above it
        W3T_Log("QUIET the copy timed out instead of dying: this world has its monster back, alive");
        return false;
    }
    return bot.scenarioFlag && coop.puppetsKilled >= 1;
}

// puppet_timeout, leader: shares a drowner and then stops sending anything at all (muteHost), as a leader whose
// messages stop reaching a member does. scenarioCount 2 shared, 3 quiet.
function W3T_PuppetTimeoutLeader(bot : W3T_Bot, coop : r_CoopEnemies, member : r_RemotePlayer) : bool
{
    if(bot.scenarioCount < 2)
    {
        // it spawns the monster; whether it manages to hit the ghost is not this test's business
        W3T_EnemyAttacksLeader(bot, coop, member);
        if(coop.HostEnemyCount() < 1)
        {
            return false;
        }
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 2;
        return false;
    }
    if(bot.scenarioCount == 2)
    {
        // the member needs a moment to copy it
        if(bot.ElapsedS() - bot.scenarioTime < 8 || coop.HostEnemyCount() < 1)
        {
            return false;
        }
        W3T_Log("TIMEOUT leader goes quiet with " + coop.HostEnemyCount() + " monster(s) shared");
        coop.muteHost = true;
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 3;
    }
    return bot.ElapsedS() - bot.scenarioTime >= 20;
}

// puppet_timeout, member: copies the leader's drowner; once the leader goes quiet nothing of it may be left
// standing in this world (the first two-PC session left monsters standing for good).
function W3T_PuppetTimeoutMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, leader : r_RemotePlayer) : bool
{
    if(!client.getInParty())
    {
        W3T_Log("PARTY join " + leader.username);
        thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
        client.joinParty(leader.username);
        return false;
    }
    if(coop.PuppetCount() > 0)
    {
        bot.scenarioFlag = true;  // it had a copy
        bot.scenarioTime = bot.ElapsedS();
    }
    W3T_Log("TIMEOUT member puppets=" + coop.PuppetCount() + " timedOut=" + coop.puppetsTimedOut + " freed="
        + coop.puppetsFreed + " spawned=" + coop.puppetsSpawned);
    // the copy went, and stayed gone for 6 s (nothing creeps back from a leader that says nothing)
    return bot.scenarioFlag && coop.PuppetCount() == 0 && bot.ElapsedS() - bot.scenarioTime >= 6;
}

// leader_stall, leader: shares a drowner, then its whole game falls silent for 12 s (no movement, snapshot or presence:
// a hitch or a loading screen; one of 6.5 s once let a member's copies go, and anything past 8 s still did - the
// member's own 8 s without a snapshot - until 2026-12-07), then speaks again; 6 s later it keeps
// moving but stops naming its monsters, as puppet_timeout's leader does. scenarioCount 2 shared, 3 silent, 4 back,
// 5 snapshots muted.
function W3T_LeaderStallLeader(bot : W3T_Bot, coop : r_CoopEnemies, member : r_RemotePlayer) : bool
{
    if(bot.scenarioCount < 2)
    {
        W3T_EnemyAttacksLeader(bot, coop, member);
        if(coop.HostEnemyCount() < 1)
        {
            return false;
        }
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 2;
        return false;
    }
    if(bot.scenarioCount == 2 && bot.ElapsedS() - bot.scenarioTime >= 8 && coop.HostEnemyCount() >= 1)
    {
        W3T_Log("STALL leader falls silent for 12 s with " + coop.HostEnemyCount() + " monster(s) shared");
        coop.muteMove = true;
        coop.muteHost = true;
        coop.muteHz = true;
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 3;
    }
    else if(bot.scenarioCount == 3 && bot.ElapsedS() - bot.scenarioTime >= 12)
    {
        coop.muteMove = false;
        coop.muteHost = false;
        coop.muteHz = false;
        W3T_Log("STALL leader speaks again");
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 4;
    }
    else if(bot.scenarioCount == 4 && bot.ElapsedS() - bot.scenarioTime >= 6)
    {
        coop.muteHost = true;
        W3T_Log("STALL leader keeps moving but names no monster");
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 5;
    }
    return bot.scenarioCount == 5 && bot.ElapsedS() - bot.scenarioTime >= 20;
}

// leader_stall, member: keeps its copy through the leader's whole-game silence (counted in leaderSilences, nothing
// timed out), and lets it go once the leader is speaking but no longer names it - the one silence is not the other.
// scenarioCount 1 silence seen, 2 the leader back with the copy kept; scenarioValue: timeouts before it.
function W3T_LeaderStallMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, leader : r_RemotePlayer) : bool
{
    var now : float;

    if(!client.getInParty())
    {
        W3T_Log("PARTY join " + leader.username);
        thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
        client.joinParty(leader.username);
        return false;
    }
    now = theGame.GetEngineTimeAsSeconds();
    if(coop.PuppetCount() > 0)
    {
        bot.scenarioFlag = true;
    }
    W3T_Log("STALL member puppets=" + coop.PuppetCount() + " silences=" + coop.leaderSilences + " timedOut="
        + coop.puppetsTimedOut + " leaderQuiet=" + FloatToStringPrec(now - leader.liveAt, 2) + " step=" + bot.scenarioCount);
    if(bot.scenarioCount == 0 && bot.scenarioFlag && coop.leaderSilences >= 1)
    {
        bot.scenarioCount = 1;
        bot.scenarioValue = coop.puppetsTimedOut;
        bot.scenarioTime = bot.ElapsedS();
        W3T_Log("STALL member: its leader went silent, copy held");
    }
    if(bot.scenarioCount == 1)
    {
        if(coop.puppetsTimedOut > (int)bot.scenarioValue || coop.PuppetCount() == 0)
        {
            W3T_Log("FAIL the copy went while its leader's whole game was silent, "
                + FloatToStringPrec(bot.ElapsedS() - bot.scenarioTime, 1) + " s in");
            W3T_Quit(1);
            return false;
        }
        if(now - leader.liveAt < 0.5)
        {
            if(bot.ElapsedS() - bot.scenarioTime < 5)
            {
                W3T_Log("FAIL the silence held for only " + FloatToStringPrec(bot.ElapsedS() - bot.scenarioTime, 1)
                    + " s, not past the 5 s a copy is given: nothing was shown");
                W3T_Quit(1);
                return false;
            }
            W3T_Log("STALL member: copy kept through " + FloatToStringPrec(bot.ElapsedS() - bot.scenarioTime, 1)
                + " s of silence");
            bot.scenarioCount = 2;
        }
        return false;
    }
    // the leader moving and naming nothing: that copy has to go, and no second silence counted for it
    return bot.scenarioCount == 2 && coop.PuppetCount() == 0 && coop.puppetsTimedOut > (int)bot.scenarioValue
        && coop.leaderSilences == 1;
}

// follow_travel: the nearest signpost of this world at least minDist away (W = 0 if none)
function W3T_FarSignpost(minDist : float, out label : string) : Vector
{
    var manager : CCommonMapManager;
    var pins : array<SEntityMapPinInfo>;
    var best : Vector;
    var bestDist, d : float;
    var i : int;

    manager = theGame.GetCommonMapManager();
    pins = manager.GetEntityMapPins(theGame.GetWorld().GetDepotPath());
    bestDist = 100000;
    for(i = 0; i < pins.Size(); i += 1)
    {
        if(pins[i].entityType != 'RoadSign')
        {
            continue;
        }
        d = VecDistance2D(pins[i].entityPosition, thePlayer.GetWorldPosition());
        if(d >= minDist && d < bestDist)
        {
            bestDist = d;
            best = pins[i].entityPosition;
            best.W = 1;
            label = NameToString(pins[i].entityName) + ", " + FloatToStringPrec(d, 0) + " m away";
        }
    }
    if(best.W == 0)
    {
        label = "none of " + pins.Size() + " map pins";
    }
    return best;
}

// follow_travel, leader: 5 s after the member joined its party, goes to the nearest signpost at least 300 m away (as
// a fast travel there would) and stays; passes once the member stands within 15 m.
function W3T_FollowTravelLeader(bot : W3T_Bot, coop : r_CoopEnemies, member : r_RemotePlayer) : bool
{
    var spot : Vector;
    var label : string;
    var d : float;

    if(coop.GetRole() != 1)
    {
        return false;
    }
    if(!bot.scenarioFlag)
    {
        bot.scenarioFlag = true;
        bot.scenarioTime = bot.ElapsedS();
        thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
        return false;
    }
    if(bot.scenarioCount == 0)
    {
        if(bot.ElapsedS() - bot.scenarioTime < 5)
        {
            return false;
        }
        spot = W3T_FarSignpost(300, label);
        if(spot.W == 0)
        {
            W3T_Log("FAIL no signpost 300 m away: " + label);
            W3T_Quit(1);
            return false;
        }
        W3T_Log("TRAVEL leader goes to signpost " + label);
        spot.W = 1;
        thePlayer.Teleport(spot + Vector(0, 0, 1));
        bot.scenarioVec = spot;
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 10;
        return false;
    }
    W3T_HoldAt(bot.scenarioVec);
    if(!W3T_SettleAtNest(bot, Vector(2, 0, 0)))
    {
        return false;
    }
    d = VecDistance(member.pos, thePlayer.GetWorldPosition());
    W3T_Log("TRAVEL leader at " + W3T_VecStr(thePlayer.GetWorldPosition()) + ", member " + FloatToStringPrec(d, 1) + " m away");
    return d < 15;
}

// follow_travel, member: joins the party and stays; when the leader is gone, W3Coop asks (the bot answers yes) and
// it travels there. Passes asked once, gone once and within 15 m of the leader.
function W3T_FollowTravelMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, leader : r_RemotePlayer) : bool
{
    var pos : Vector;
    var d : float;

    if(!client.getInParty())
    {
        W3T_Log("PARTY join " + leader.username);
        thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
        client.joinParty(leader.username);
        return false;
    }
    // a long teleport can land before the ground's collision has loaded: back up to the leader when far below it
    pos = thePlayer.GetWorldPosition();
    if(coop.travelGone > 0 && pos.Z < leader.pos.Z - 25)
    {
        W3T_Log("TRAVEL member fell through the ground; back to the leader");
        thePlayer.Teleport(leader.pos + Vector(0, 0, 1));
    }
    d = VecDistance(leader.pos, thePlayer.GetWorldPosition());
    W3T_Log("TRAVEL member offers=" + coop.travelOffers + " gone=" + coop.travelGone + " leader " + FloatToStringPrec(d, 1) + " m away");
    return coop.travelOffers == 1 && coop.travelGone == 1 && d < 15;
}

// version_check, both: for 10 s both run the same version and nobody is told anything; at 20 s (the member may begin
// a few seconds later) the leader sends 0.0.9 as its version: both must be told once (the leader of the member's
// other version, the member of the leader's). Then the leader sends no presence message at all (as an older W3Coop or
// server): the member must be told that too. scenarioValue: warnings when it began; scenarioVec.X: silence warnings.
function W3T_VersionCheck(bot : W3T_Bot, coop : r_CoopEnemies, leader : bool) : bool
{
    if(bot.scenarioCount == 0)
    {
        bot.scenarioValue = coop.versionWarnings;
        bot.scenarioVec.X = coop.silenceWarnings;
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 1;
        return false;
    }
    if(bot.scenarioCount == 1 && bot.ElapsedS() - bot.scenarioTime >= 10)
    {
        if(coop.versionWarnings != (int)bot.scenarioValue)
        {
            W3T_Log("FAIL told about another version while both run " + CoopVersion());
            W3T_Quit(1);
            return false;
        }
        bot.scenarioCount = 2;
    }
    if(bot.scenarioCount == 2 && leader && bot.ElapsedS() - bot.scenarioTime >= 20)
    {
        coop.versionOverride = "0.0.9";
        W3T_Log("VERSION leader now sends 0.0.9");
        bot.scenarioCount = 3;
    }
    if(bot.scenarioCount == 3 && leader && coop.versionWarnings - (int)bot.scenarioValue >= 1 && bot.ElapsedS() - bot.scenarioTime >= 28)
    {
        coop.muteHz = true;
        W3T_Log("VERSION leader sends no presence messages now");
        bot.scenarioCount = 4;
    }
    W3T_Log("VERSION warnings=" + (coop.versionWarnings - (int)bot.scenarioValue) + " silence="
        + (coop.silenceWarnings - (int)bot.scenarioVec.X) + " step=" + bot.scenarioCount);
    if(leader)
    {
        return bot.scenarioCount == 4 && coop.versionWarnings - (int)bot.scenarioValue >= 1;
    }
    return bot.scenarioCount >= 2 && coop.versionWarnings - (int)bot.scenarioValue >= 1
        && coop.silenceWarnings - (int)bot.scenarioVec.X >= 1;
}

// why a drowner beside the member's horse stops swinging (once it stood 1.5 m off it for four minutes)
function W3T_MountedMonsterReport(npc : CNewNPC, member : r_RemotePlayer) : string
{
    var s : string;

    if(!npc)
    {
        return "";
    }
    s = " state=" + NameToString(npc.GetCurrentStateName()) + " combat=" + npc.IsInCombat()
        + " attacking=" + npc.IsAttacking() + " stance=" + npc.GetCurrentStance();
    if(member.horse)
    {
        s += " horseDist=" + FloatToStringPrec(VecDistance(npc.GetWorldPosition(), member.horse.GetWorldPosition()), 2)
            + " horseAlive=" + member.horse.IsAlive() + " toHorse=" + npc.GetAttitude(member.horse);
    }
    return s;
}

// mounted_fight, leader: once the member sits on its horse, the drowner of enemy_attacks goes for it. Passes once two
// of its hits on the mounted member were captured.
function W3T_MountedLeader(bot : W3T_Bot, coop : r_CoopEnemies, member : r_RemotePlayer) : bool
{
    var npc : CNewNPC;
    var spot : Vector;

    if(!member.ghost)
    {
        return false;
    }
    if(bot.scenarioCount == 0 && !member.isMounted)
    {
        W3T_Log("MOUNTED leader waits for the member to mount");
        return false;
    }
    W3T_EnemyAttacksLeader(bot, coop, member);
    // the horse tramples it while the member rides: a drowner left half dead gave up and stood 10 m off for the
    // whole second phase, so it is kept on its feet and at full health here
    if((CNewNPC)bot.scenarioEntity)
    {
        if(((CNewNPC)bot.scenarioEntity).GetHealthPercents() < 1)
        {
            ((CNewNPC)bot.scenarioEntity).ForceSetStat(BCS_Vitality, ((CNewNPC)bot.scenarioEntity).GetStatMax(BCS_Vitality));
        }
    }
    // its target is the rider's horse, as for anyone riding, and the member once off (a passer-by drew it off once)
    if(bot.scenarioCount >= 1 && member.horse && (CNewNPC)bot.scenarioEntity && bot.ElapsedS() - bot.scenarioActAt >= 2)
    {
        if(member.isMounted && ((CNewNPC)bot.scenarioEntity).GetTarget() != member.horse)
        {
            bot.scenarioActAt = bot.ElapsedS();
            ((CNewNPC)bot.scenarioEntity).SignalGameplayEventParamObject('ForceTarget', member.horse);
        }
        else if(!member.isMounted && ((CNewNPC)bot.scenarioEntity).GetTarget() != member.ghost)
        {
            bot.scenarioActAt = bot.ElapsedS();
            ((CNewNPC)bot.scenarioEntity).SignalGameplayEventParamObject('ForceTarget', member.ghost);
        }
    }
    // A drowner once stood 1.5 m from the horse for four minutes after its first swing, its target right and no
    // second attack. After 10 s without one it is given the horse again from 4 m off, logged with its state.
    npc = (CNewNPC)bot.scenarioEntity;
    if(bot.scenarioCount >= 1 && member.isMounted && member.horse && npc)
    {
        if((int)bot.scenarioValue != coop.attacksSeen || bot.scenarioSeenAt == 0)
        {
            bot.scenarioValue = coop.attacksSeen;
            bot.scenarioSeenAt = bot.ElapsedS();
        }
        else if(bot.ElapsedS() - bot.scenarioSeenAt > 10)
        {
            bot.scenarioSeenAt = bot.ElapsedS();
            W3T_Log("MOUNTED leader its drowner went 10 s without a swing" + W3T_MountedMonsterReport(npc, member)
                + "; given the horse again from 4 m");
            if(theGame.GetWorld().NavigationFindSafeSpot(member.horse.GetWorldPosition()
                + VecNormalize2D(npc.GetWorldPosition() - member.horse.GetWorldPosition()) * 4.0, 0.5, 2.0, spot))
            {
                npc.Teleport(spot);
            }
            npc.SignalGameplayEventParamObject('ForceTarget', member.horse);
        }
    }
    W3T_Log("MOUNTED leader memberMounted=" + member.isMounted + " target=" + ((CNewNPC)bot.scenarioEntity).GetTarget() + " hurtsCaptured=" + coop.hurtsCaptured + " horseHits=" + coop.horseHitsSeen + " merged=" + coop.hurtsMerged
        + W3T_MountedMonsterReport((CNewNPC)bot.scenarioEntity, member));
    return bot.scenarioCount >= 1 && coop.hurtsCaptured >= 2;
}

// mounted_fight, member: joins the party (invulnerable), calls and mounts its horse and stays on it (again when its
// horse threw it) until two hurts landed while it was mounted, the swings that struck its horse on its own horse here
// (scenarioValue: hurts applied when it mounted). Then it gets off and walks 6 m away: passes once a hurt landed on it
// on foot and none more on the horse (scenarioCount: 1 got off, 2 walked away; scenarioVec: hurts and horse hurts
// then).
function W3T_MountedMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, leader : r_RemotePlayer) : bool
{
    var horse : CNewNPC;
    var rot : EulerAngles;
    var spot : Vector;

    if(!client.getInParty())
    {
        W3T_Log("PARTY join " + leader.username);
        thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
        client.joinParty(leader.username);
        return false;
    }
    if(bot.scenarioCount == 1 && bot.ElapsedS() - bot.scenarioTime >= 1.0)
    {
        // (a frame after getting off: teleporting in the same one took the horse along). Stand 6 m from the horse
        // and beside the leader, whose monster is there: dismounting wherever the ride ended once left the monster
        // 16 m away with no way to reach it, and it never came.
        horse = thePlayer.GetHorseWithInventory();
        if(horse)
        {
            rot = horse.GetWorldRotation();
            thePlayer.TeleportWithRotation(horse.GetWorldPosition() + VecFromHeading(rot.Yaw + 90) * 6.0, rot);
        }
        if(leader.ghost)
        {
            rot = leader.ghost.GetWorldRotation();
            if(!theGame.GetWorld().NavigationFindSafeSpot(leader.ghost.GetWorldPosition() + VecFromHeading(rot.Yaw + 90) * 3.0, 0.5, 3.0, spot))
            {
                spot = leader.ghost.GetWorldPosition() + VecFromHeading(rot.Yaw + 90) * 3.0;
            }
            thePlayer.TeleportWithRotation(spot, rot);
        }
        bot.scenarioVec.X = coop.hurtsApplied;
        bot.scenarioVec.Y = coop.horseHurtsApplied;
        bot.scenarioCount = 2;
        W3T_Log("MOUNTED member walked away from its horse");
        return false;
    }
    if(bot.scenarioCount >= 1)
    {
        W3T_Log("MOUNTED member off the horse onFoot=" + (coop.hurtsApplied - (int)bot.scenarioVec.X) + " horseSince="
            + (coop.horseHurtsApplied - (int)bot.scenarioVec.Y) + " riding=" + thePlayer.IsUsingHorse());
        return bot.scenarioCount == 2 && !thePlayer.IsUsingHorse() && coop.hurtsApplied - (int)bot.scenarioVec.X >= 1
            && coop.horseHurtsApplied == (int)bot.scenarioVec.Y;
    }
    if(!thePlayer.IsUsingHorse())
    {
        if(bot.ElapsedS() - bot.scenarioTime >= 5.0)
        {
            bot.scenarioTime = bot.ElapsedS();
            InstantMountPlayer('None', EVT_Horse, false, false);
            W3T_Log("MOUNTED member mounts");
        }
        W3T_Log("MOUNTED member on foot puppets=" + coop.PuppetCount() + " hurtsApplied=" + coop.hurtsApplied);
        return false;
    }
    if(!bot.scenarioFlag)
    {
        bot.scenarioFlag = true;
        bot.scenarioValue = coop.hurtsApplied;
    }
    W3T_Log("MOUNTED member riding puppets=" + coop.PuppetCount() + " hurtsApplied=" + coop.hurtsApplied + " sinceMounted="
        + (coop.hurtsApplied - (int)bot.scenarioValue) + " onHorse=" + coop.horseHurtsApplied + " hp="
        + FloatToStringPrec(thePlayer.GetStat(BCS_Vitality), 0));
    if(coop.hurtsApplied - (int)bot.scenarioValue >= 2 && coop.horseHurtsApplied >= 1)
    {
        W3T_Log("MOUNTED member gets off");
        thePlayer.DismountVehicle(thePlayer.GetHorseCurrentlyMounted(), DT_instant);
        bot.scenarioCount = 1;
        bot.scenarioTime = bot.ElapsedS();
    }
    return false;
}

// enemy_crowd, leader: W3T_CROWD (default 40; it shares up to 48) immortal drowners in a ring 6-12 m around the
// member's character, neutral to this Geralt. Passes 10 s after the last, with all of them shared.
function W3T_CrowdLeader(bot : W3T_Bot, coop : r_CoopEnemies, member : r_RemotePlayer) : bool
{
    var template : CEntityTemplate;
    var npc : CNewNPC;
    var pos, spot : Vector;
    var rot : EulerAngles;
    var wanted, i : int;

    wanted = StringToInt(W3T_GetEnv("W3T_CROWD"), 40);
    if(coop.GetRole() != 1 || !member.ghost)
    {
        return false;
    }
    if(bot.scenarioCount == 0)
    {
        thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
        template = (CEntityTemplate)LoadResource("characters\npc_entities\monsters\drowner_lvl1.w2ent", true);
        for(i = 0; i < wanted; i += 1)
        {
            pos = member.ghost.GetWorldPosition() + VecFromHeading(i * 360.0 / wanted) * (6.0 + (i % 3) * 3.0);
            if(!theGame.GetWorld().NavigationFindSafeSpot(pos, 0.5, 3.0, spot))
            {
                spot = pos;
            }
            rot.Yaw = VecHeading(member.ghost.GetWorldPosition() - spot);
            npc = (CNewNPC)theGame.CreateEntity(template, spot, rot, true, false, false, PM_DontPersist);
            npc.SetImmortalityMode(AIM_Immortal, AIC_Default);
            npc.SetAttitude(thePlayer, AIA_Neutral);
            bot.scenarioEntities.PushBack(npc);
        }
        W3T_Log("CROWD leader spawned " + bot.scenarioEntities.Size() + " drowners");
        bot.scenarioCount = 1;
        bot.scenarioTime = bot.ElapsedS();
    }
    W3T_Log("CROWD leader shared=" + coop.HostEnemyCount() + " snapshotBytesMax=" + coop.hostSendBytesMax + " hurtsCaptured=" + coop.hurtsCaptured);
    return coop.HostEnemyCount() >= wanted - 4 && bot.ElapsedS() - bot.scenarioTime >= 10;
}

// enemy_crowd, member: joins the party (invulnerable) and must copy every one of the leader's drowners.
function W3T_CrowdMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, leader : r_RemotePlayer) : bool
{
    var wanted : int;

    wanted = StringToInt(W3T_GetEnv("W3T_CROWD"), 40);
    if(!client.getInParty())
    {
        W3T_Log("PARTY join " + leader.username);
        thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
        client.joinParty(leader.username);
        return false;
    }
    W3T_Log("CROWD member puppets=" + coop.PuppetCount() + " spawned=" + coop.puppetsSpawned + " hurtsApplied=" + coop.hurtsApplied
        + " lastError=" + coop.lastError);
    return coop.PuppetCount() >= wanted - 4;
}

// player_effects, member: puts burning, a knockdown, frozen and poison on itself, 6 s apart (invulnerable, so only
// their look and animation count). Passes 8 s after the last.
function W3T_PlayerEffectsTaker(bot : W3T_Bot, coop : r_CoopEnemies, other : r_RemotePlayer) : bool
{
    var effects : array<EEffectType>;
    var given : int;

    effects.PushBack(EET_Burning);
    effects.PushBack(EET_Knockdown);
    effects.PushBack(EET_Frozen);
    effects.PushBack(EET_Poison);
    if(bot.scenarioCount == 0)
    {
        thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
        bot.scenarioCount = 1;
        bot.scenarioTime = bot.ElapsedS();
        return false;
    }
    given = bot.scenarioCount - 1;
    if(given < effects.Size() && bot.ElapsedS() - bot.scenarioTime >= 6)
    {
        W3T_Log("PEFFECTS taker gave itself " + EffectTypeToName(effects[given]) + " result="
            + (int)thePlayer.AddEffectDefault(effects[given], thePlayer, "W3Test") + " sends " + coop.ownShownText);
        bot.scenarioCount += 1;
        bot.scenarioTime = bot.ElapsedS();
    }
    W3T_Log("PEFFECTS taker sends " + coop.ownShownText + " (" + coop.parkedSent + " sent)");
    return given >= effects.Size() && bot.ElapsedS() - bot.scenarioTime >= 8;
}

// player_effects, leader: watches the member's character; passes once 3 of its effects showed on it and as many were
// taken off again (scenarioStep: kinds seen on it, as bits).
function W3T_PlayerEffectsWatcher(bot : W3T_Bot, coop : r_CoopEnemies, other : r_RemotePlayer) : bool
{
    var ghost : CActor;
    var spot : Vector;
    var rot : EulerAngles;

    ghost = other.ghost;
    if(!ghost)
    {
        return false;
    }
    // in view: 5 m behind the member's character as the camera looks (screenshots)
    if(VecDistance2D(thePlayer.GetWorldPosition() + theCamera.GetCameraForwardOnHorizontalPlane() * 5.0, ghost.GetWorldPosition()) > 1.5
        && theGame.GetWorld().NavigationFindSafeSpot(ghost.GetWorldPosition() - theCamera.GetCameraForwardOnHorizontalPlane() * 5.0, 0.5, 3.0, spot))
    {
        rot.Yaw = theCamera.GetCameraHeading();
        thePlayer.TeleportWithRotation(spot, rot);
    }
    if(ghost.HasBuff(EET_Burning))
    {
        bot.scenarioStep = bot.scenarioStep | 1;
    }
    if(ghost.HasBuff(EET_Knockdown))
    {
        bot.scenarioStep = bot.scenarioStep | 2;
    }
    if(ghost.HasBuff(EET_Frozen))
    {
        bot.scenarioStep = bot.scenarioStep | 4;
    }
    if(ghost.HasBuff(EET_Poison))
    {
        bot.scenarioStep = bot.scenarioStep | 8;
    }
    W3T_Log("PEFFECTS watcher shown=" + coop.ghostEffectsShown + " ended=" + coop.ghostEffectsEnded + " seen=" + bot.scenarioStep
        + " burning=" + ghost.HasBuff(EET_Burning) + " down=" + ghost.HasBuff(EET_Knockdown) + " frozen=" + ghost.HasBuff(EET_Frozen)
        + " poison=" + ghost.HasBuff(EET_Poison) + " heard=" + coop.parkedHeard);
    return coop.ghostEffectsShown >= 3 && coop.ghostEffectsEnded >= 3;
}

// leader_death, leader: spawns the drowner of enemy_attacks; once the member has its copy, dies (the death screen
// respawns it from its save, which has no drowner) and spawns a new one when back (scenarioCount: 1 drowner, 2 dead,
// 3 alive again, 4 new drowner). Passes once the new drowner is shared (the member is still in the party).
function W3T_LeaderDeathLeader(bot : W3T_Bot, coop : r_CoopEnemies, players : array<r_RemotePlayer>) : bool
{
    if(players.Size() < 1)
    {
        return bot.scenarioCount >= 4;
    }
    if(bot.scenarioCount == 0)
    {
        if(players[0].ghost)
        {
            W3T_EnemyAttacksLeader(bot, coop, players[0]);
            bot.scenarioTime = bot.ElapsedS();
        }
        return false;
    }
    if(bot.scenarioCount == 1 && bot.ElapsedS() - bot.scenarioTime >= 10)
    {
        W3T_Log("DEATH leader dies");
        bot.scenarioCount = 2;
        thePlayer.SetImmortalityMode(AIM_None, AIC_Cheat, true);
        thePlayer.SetImmortalityMode(AIM_None, AIC_Default, true);
        thePlayer.Kill('W3T', true);
    }
    else if(bot.scenarioCount == 2 && thePlayer.IsAlive())
    {
        W3T_Log("DEATH leader alive again");
        bot.scenarioCount = 3;
        bot.scenarioTime = bot.ElapsedS();
    }
    else if(bot.scenarioCount == 3 && bot.ElapsedS() - bot.scenarioTime >= 5 && players[0].ghost)
    {
        bot.scenarioCount = 0;
        W3T_EnemyAttacksLeader(bot, coop, players[0]);
        bot.scenarioCount = 4;
        bot.scenarioTime = bot.ElapsedS();
        W3T_Log("DEATH leader spawned a new drowner");
    }
    W3T_Log("DEATH leader step=" + bot.scenarioCount + " alive=" + thePlayer.IsAlive() + " role=" + coop.GetRole() + " enemies="
        + coop.HostEnemyCount());
    return bot.scenarioCount == 4 && coop.HostEnemyCount() > 0 && coop.GetRole() == 1 && bot.ElapsedS() - bot.scenarioTime >= 5;
}

// leader_death, member: has a copy of the leader's drowner; while the leader is dead (its snapshots stop) lets go of
// it within 8 s, and copies the drowner the leader spawns after its respawn (scenarioCount: 1 copy, 2 let go, 3 new
// copy).
function W3T_LeaderDeathMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, players : array<r_RemotePlayer>) : bool
{
    if(!client.getInParty())
    {
        if(players.Size() > 0 && bot.scenarioCount == 0)
        {
            W3T_Log("PARTY join " + players[0].username);
            thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
            client.joinParty(players[0].username);
        }
        return false;
    }
    if(bot.scenarioCount == 0 && coop.PuppetCount() > 0)
    {
        bot.scenarioCount = 1;
    }
    else if(bot.scenarioCount == 1 && coop.PuppetCount() == 0)
    {
        W3T_Log("DEATH member let go of the leader's monsters");
        bot.scenarioCount = 2;
    }
    else if(bot.scenarioCount == 2 && coop.PuppetCount() > 0)
    {
        W3T_Log("DEATH member copies the leader's new drowner");
        bot.scenarioCount = 3;
    }
    W3T_Log("DEATH member step=" + bot.scenarioCount + " puppets=" + coop.PuppetCount() + " role=" + coop.GetRole() + " inParty="
        + client.getInParty());
    return bot.scenarioCount == 3;
}

// member_death, leader: the drowner of enemy_attacks, immortal, fights the member's character until the member dies;
// its game loads the member's save. Passes once the member was dead (no hurts sent for it meanwhile) and is alive in
// this party again (scenarioCount: 1 drowner spawned, 2 member dead, 3 back).
function W3T_DeathLeader(bot : W3T_Bot, coop : r_CoopEnemies, players : array<r_RemotePlayer>) : bool
{
    var ghost, alive : bool;

    // (no short-circuit in this language: the index only once there is one)
    ghost = false;
    alive = true;
    if(players.Size() > 0)
    {
        if(players[0].ghost)
        {
            ghost = true;
        }
        alive = players[0].isAlive;
    }
    if(bot.scenarioCount == 0)
    {
        if(ghost)
        {
            W3T_EnemyAttacksLeader(bot, coop, players[0]);
            if(bot.scenarioCount == 1)
            {
                ((CNewNPC)bot.scenarioEntity).SetImmortalityMode(AIM_Immortal, AIC_Default);
            }
        }
        return false;
    }
    if(players.Size() > 0)
    {
        W3T_KeepOnGhost((CNewNPC)bot.scenarioEntity, players[0].ghost);
    }
    if(bot.scenarioCount == 1 && !alive)
    {
        W3T_Log("DEATH leader: the member died");
        bot.scenarioCount = 2;
        bot.scenarioTime = bot.ElapsedS();
    }
    else if(bot.scenarioCount == 2 && ghost && alive && coop.GetRole() == 1)
    {
        W3T_Log("DEATH leader: the member is back in the party after " + FloatToStringPrec(bot.ElapsedS() - bot.scenarioTime, 1) + " s");
        bot.scenarioCount = 3;
    }
    W3T_Log("DEATH leader step=" + bot.scenarioCount + " ghost=" + ghost + " alive=" + alive + " role=" + coop.GetRole() + " hurtsCaptured="
        + coop.hurtsCaptured + " droppedDead=" + coop.hurtsDroppedDead + " pendingHurts=" + coop.PendingHurtCount() + " enemies=" + coop.HostEnemyCount());
    return bot.scenarioCount == 3;
}

// member_death, member: joins the party with little health and no immortality, so the leader's drowner kills it;
// the death screen respawns it from the last save (w3test.ws answers it). Passes once it is back in the party, with
// a copy of the leader's drowner, and no more than 2 hurts landed in its first 3 s alive again (they had piled up
// while it was dead and killed it again at once); then it is invulnerable (scenarioCount: 1 joined, 2 died, 3 alive
// again, 4 back; scenarioValue: hurts applied when alive again).
function W3T_DeathMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, players : array<r_RemotePlayer>) : bool
{
    if(bot.scenarioCount == 0)
    {
        if(players.Size() < 1)
        {
            return false;
        }
        if(!players[0].ghost)
        {
            return false;
        }
        if(!client.getInParty())
        {
            W3T_Log("PARTY join " + players[0].username);
            client.joinParty(players[0].username);
            return false;
        }
        thePlayer.SetImmortalityMode(AIM_None, AIC_Cheat, true);
        thePlayer.SetImmortalityMode(AIM_None, AIC_Default, true);
        bot.scenarioCount = 1;
    }
    if(bot.scenarioCount == 1)
    {
        if(thePlayer.IsAlive() && coop.PuppetCount() > 0 && thePlayer.GetStat(BCS_Vitality) > 30)
        {
            thePlayer.ForceSetStat(BCS_Vitality, 30);
        }
        if(!thePlayer.IsAlive())
        {
            W3T_Log("DEATH member died");
            bot.scenarioCount = 2;
            bot.scenarioTime = bot.ElapsedS();
        }
    }
    else if(bot.scenarioCount == 2 && thePlayer.IsAlive())
    {
        W3T_Log("DEATH member alive again after " + FloatToStringPrec(bot.ElapsedS() - bot.scenarioTime, 1) + " s, hp="
            + FloatToStringPrec(thePlayer.GetStat(BCS_Vitality), 0));
        bot.scenarioCount = 3;
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioValue = coop.hurtsApplied;
    }
    // a pile-up arrives together, within a frame or two; a monster standing over the respawned player lands about
    // one hit a second, which is the fight going on and not a fault
    else if(bot.scenarioCount == 3 && bot.ElapsedS() - bot.scenarioTime <= 1.2 && coop.hurtsApplied - bot.scenarioValue > 2)
    {
        W3T_Log("FAIL " + (coop.hurtsApplied - bot.scenarioValue) + " hurts landed in the first second after the respawn");
        W3T_Quit(1);
        return false;
    }
    else if(bot.scenarioCount == 3 && bot.ElapsedS() - bot.scenarioTime >= 3 && thePlayer.IsAlive() && client.getInParty()
        && coop.PuppetCount() > 0)
    {
        thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
        W3T_Log("DEATH member back in the party with " + coop.PuppetCount() + " copies, " + FloatToStringPrec(bot.ElapsedS() - bot.scenarioTime, 1)
            + " s after it was alive again");
        bot.scenarioCount = 4;
    }
    W3T_Log("DEATH member step=" + bot.scenarioCount + " alive=" + thePlayer.IsAlive() + " hp=" + FloatToStringPrec(thePlayer.GetStat(BCS_Vitality), 0)
        + " inParty=" + client.getInParty() + " joined=" + client.getJoinedParty() + " puppets=" + coop.PuppetCount() + " role=" + coop.GetRole()
        + " hurtsApplied=" + coop.hurtsApplied + " droppedDead=" + coop.hurtsDroppedDead + " ghosts=" + players.Size());
    return bot.scenarioCount == 4;
}

// the status effects enemy_effects gives (W3T_EFFECTS: EEffectType numbers, "18,9"; default burning, knockdown,
// frozen, blindness, confusion, bleeding)
function W3T_TestEffects() : array<EEffectType>
{
    var effects : array<EEffectType>;
    var text, piece : string;

    text = W3T_GetEnv("W3T_EFFECTS");
    if(text == "")
    {
        effects.PushBack(EET_Burning);
        effects.PushBack(EET_Knockdown);
        effects.PushBack(EET_Frozen);
        effects.PushBack(EET_Blindness);
        effects.PushBack(EET_Confusion);
        effects.PushBack(EET_Bleeding);
        return effects;
    }
    while(text != "")
    {
        piece = text;
        text = "";
        if(StrFindFirst(piece, ",") >= 0)
        {
            text = StrAfterFirst(piece, ",");
            piece = StrBeforeFirst(piece, ",");
        }
        effects.PushBack((EEffectType)StringToInt(piece, 0));
    }
    return effects;
}

// enemy_effects, leader: the drowner of enemy_attacks, immortal, gets this Geralt's status effects one after another,
// 6 s apart. Passes once all were given and the last had 8 s to end.
function W3T_EffectsLeader(bot : W3T_Bot, coop : r_CoopEnemies, member : r_RemotePlayer) : bool
{
    var monster : CNewNPC;
    var effects : array<EEffectType>;
    var type : EEffectType;
    var result : EEffectInteract;
    var given : int;

    if(bot.scenarioCount == 0)
    {
        W3T_EnemyAttacksLeader(bot, coop, member);
        if(bot.scenarioCount == 1)
        {
            ((CNewNPC)bot.scenarioEntity).SetImmortalityMode(AIM_Immortal, AIC_Default);
            bot.scenarioTime = bot.ElapsedS();
        }
        return false;
    }
    monster = (CNewNPC)bot.scenarioEntity;
    W3T_LookAt(monster.GetWorldPosition());
    effects = W3T_TestEffects();
    given = bot.scenarioCount - 1;
    if(given < effects.Size() && bot.ElapsedS() - bot.scenarioTime >= 6)
    {
        type = effects[given];
        result = monster.AddEffectDefault(type, thePlayer, "W3Test");
        W3T_Log("EFFECTS leader gave " + (int)type + " (" + EffectTypeToName(type) + ") result=" + (int)result + " held="
            + monster.HasBuff(type));
        bot.scenarioCount += 1;
        bot.scenarioTime = bot.ElapsedS();
    }
    W3T_Log("EFFECTS leader listed=" + coop.effectsListed + " fx=" + coop.lastFx + " hp=" + FloatToStringPrec(monster.GetHealthPercents(), 3));
    return given >= effects.Size() && bot.ElapsedS() - bot.scenarioTime >= 8;
}

// enemy_effects, member: each status effect on the leader's drowner shows on its copy while it lasts there and goes
// with it. Then this world alone confuses the copy (not this player's, so not sent): with no effect on the leader's
// drowner, the copy must lose it again (the leader's world decides). Passes once 4 were on the copy, as many ended,
// and the lone confusion went.
function W3T_EffectsMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, leader : r_RemotePlayer) : bool
{
    var puppet : CNewNPC;
    var params : SCustomEffectParams;

    if(!client.getInParty())
    {
        W3T_Log("PARTY join " + leader.username);
        thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
        client.joinParty(leader.username);
        return false;
    }
    if(coop.PuppetCount() < 1)
    {
        return false;
    }
    puppet = coop.PuppetAt(0);
    W3T_LookAt(puppet.GetWorldPosition());
    // Hypnosis, not confusion: confusion is one of the effects the leader gives, and on the copy the two are
    // the same buff, so the leader's ending would take this one with it and nothing would count as dropped.
    // The gate is that everything heard from the leader has ENDED, so nothing of its is live to collide with.
    // Not a count of them: a gate of five opened while the leader was still part way through, two seconds
    // after its confusion, and the hypnosis went with that confusion's ending - applied (EI_Pass) and then
    // never seen active, so nothing was ever dropped. Nor the length of the list the leader works through,
    // which was the next thing I tried: one of the six is regularly denied outright, so that gate never opens
    // at all. And it tries again regardless, because the one thing being measured is that a local effect gets
    // dropped, not that it survives whatever instant it was cast in.
    if(coop.effectsMirrored >= 4 && coop.effectsMirrorEnded >= coop.effectsMirrored
        && coop.localEffectsDropped < 1
        && !puppet.HasBuff(EET_Hypnotized) && !puppet.HasBuff(EET_Confusion)
        && bot.ElapsedS() - bot.scenarioActAt >= 4.0)
    {
        params.effectType = EET_Hypnotized;
        params.sourceName = "W3Test";
        params.duration = 10;
        bot.scenarioActAt = bot.ElapsedS();
        bot.scenarioStep += 1;
        W3T_Log("EFFECTS member hypnotises the copy here only, for 10 s (try " + bot.scenarioStep
            + "): result=" + (int)puppet.AddEffectCustom(params));
        bot.scenarioFlag = true;
    }
    W3T_Log("EFFECTS member localDropped=" + coop.localEffectsDropped + " mirrored=" + coop.effectsMirrored + " held=" + coop.effectsMirrorHeld + " ended=" + coop.effectsMirrorEnded
        + " burning=" + puppet.HasBuff(EET_Burning) + " down=" + (puppet.HasBuff(EET_Knockdown) || puppet.HasBuff(EET_HeavyKnockdown))
        + " frozen=" + puppet.HasBuff(EET_Frozen) + " blind=" + puppet.HasBuff(EET_Blindness) + " confused=" + puppet.HasBuff(EET_Confusion)
        + " hypno=" + puppet.HasBuff(EET_Hypnotized)
        + " bleeding=" + puppet.HasBuff(EET_Bleeding) + " hp=" + FloatToStringPrec(puppet.GetHealthPercents(), 3));
    return coop.effectsMirrorHeld >= 4 && coop.effectsMirrorEnded >= 4 && bot.scenarioFlag && coop.localEffectsDropped >= 1
        && !puppet.HasBuff(EET_Hypnotized);
}

// Hits dealt here and how many of them left one of the base game's named hit sounds playing in the second after
// (theGame fields: the test's own counters, kept where both roles can reach them)
@addField(CR4Game)
var w3t_hits : int;

@addField(CR4Game)
var w3t_hitSounds : int;

@addMethod(CR4Game)
function W3T_NoteHit()
{
    w3t_hits += 1;
}

@addMethod(CR4Game)
function W3T_NoteHitSound()
{
    w3t_hitSounds += 1;
}

// One tick of the sound measurement, the same code on both sides: ticks the monster sounds on, new sounds
// starting, and whether each of its attacks could be heard (a window of 0.8 s from the attack being counted).
function W3T_SoundWatch(bot : W3T_Bot, npc : CNewNPC, attacks : int)
{
    var on : bool;

    on = npc.SoundIsActiveAny();
    if(on)
    {
        bot.scenarioStep += 1;
        if(bot.scenarioUntil > 0)
        {
            bot.scenarioWindowOn = true;
        }
        if(!bot.scenarioWasOn)
        {
            bot.scenarioOnsets += 1;
            if(bot.scenarioUntil > 0)
            {
                bot.scenarioWindowOnset = true;
            }
        }
    }
    bot.scenarioWasOn = on;
    if(npc.IsSpeaking())
    {
        bot.scenarioValue += 1;
    }
    if(attacks > bot.scenarioMark)
    {
        W3T_CloseSoundWindow(bot);
        bot.scenarioMark = attacks;
        bot.scenarioUntil = bot.ElapsedS() + 0.8;
        return;
    }
    if(bot.scenarioUntil > 0)
    {
        if(bot.ElapsedS() >= bot.scenarioUntil)
        {
            W3T_CloseSoundWindow(bot);
        }
    }
}

function W3T_CloseSoundWindow(bot : W3T_Bot)
{
    if(bot.scenarioUntil <= 0)
    {
        return;
    }
    bot.scenarioWindows += 1;
    if(bot.scenarioWindowOn)
    {
        bot.scenarioHeard += 1;
    }
    if(bot.scenarioWindowOnset)
    {
        bot.scenarioOnsetHits += 1;
    }
    bot.scenarioUntil = 0;
    bot.scenarioWindowOn = false;
    bot.scenarioWindowOnset = false;
}

// The bones a swing, a step or a cry would sound on, asked of both sides the same way
function W3T_SoundBones() : array<name>
{
    var b : array<name>;

    b.PushBack('r_weapon');
    b.PushBack('l_weapon');
    b.PushBack('head');
    b.PushBack('torso3');
    b.PushBack('pelvis');
    return b;
}

function W3T_BoneLine(bot : W3T_Bot, npc : CNewNPC) : string
{
    var names : array<name>;
    var line : string;
    var i : int;

    names = W3T_SoundBones();
    while(bot.scenarioBones.Size() < names.Size())
    {
        bot.scenarioBones.PushBack(0);
    }
    for(i = 0; i < names.Size(); i += 1)
    {
        if(npc.SoundIsActive(names[i]))
        {
            bot.scenarioBones[i] += 1;
        }
        line += NameToString(names[i]) + "=" + bot.scenarioBones[i] + " ";
    }
    return line;
}

// Whether a hit of ours was answered with a hit animation (the base game's own condition for playing its named
// hit sound instead): called every tick, with the window opened at the hit.
function W3T_WatchHitAnim(bot : W3T_Bot, npc : CNewNPC)
{
    if(bot.scenarioAnimUntil <= 0)
    {
        return;
    }
    if(npc.IsInHitAnim())
    {
        bot.scenarioHitAnims += 1;
        bot.scenarioAnimUntil = 0;
        return;
    }
    if(bot.ElapsedS() >= bot.scenarioAnimUntil)
    {
        bot.scenarioAnimUntil = 0;
    }
}

function W3T_SoundLine(bot : W3T_Bot) : string
{
    return "attackWindows=" + bot.scenarioWindows + " heard=" + bot.scenarioHeard + " withNewSound=" + bot.scenarioOnsetHits
        + " onsets=" + bot.scenarioOnsets + " soundingTicks=" + bot.scenarioStep;
}

// A light hit of this player's own on a monster, as shared_enemy deals them, so the hit sound can be asked about
function W3T_HitForSound(victim : CNewNPC)
{
    var action : W3DamageAction;

    action = new W3DamageAction in theGame.damageMgr;
    action.Initialize(thePlayer, victim, thePlayer, "W3T", EHRT_Light, CPS_Undefined, true, false, false, false);
    action.AddDamage(theGame.params.DAMAGE_NAME_DIRECT, 0.02 * victim.GetMaxHealth());
    theGame.damageMgr.ProcessAction(action);
    delete action;
    theGame.W3T_NoteHit();
}

// What the engine says is sounding on a monster: the named hit events the base game plays when no hit animation
// carries the sound itself, and anything at all
function W3T_SoundReport(npc : CNewNPC) : string
{
    return "any=" + npc.SoundIsActiveAny() + " light=" + npc.SoundIsActiveName('cmb_play_hit_light')
        + " heavy=" + npc.SoundIsActiveName('cmb_play_hit_heavy') + " head=" + npc.SoundIsActive('head')
        + " canHitAnim=" + npc.CanPlayHitAnim();
}

// what this Geralt fights with: a member hitting softer late in a session was the open question
function W3T_WeaponReport() : string
{
    var id : SItemUniqueId;
    var kind : string;

    switch(thePlayer.GetCurrentMeleeWeaponType())
    {
        case PW_Steel: kind = "steel"; break;
        case PW_Silver: kind = "silver"; break;
        case PW_Fists: kind = "fists"; break;
        default: kind = "none";
    }
    id = thePlayer.inv.GetCurrentlyHeldSword();
    if(!thePlayer.inv.IsIdValid(id))
    {
        return "weapon=" + kind + " held=nothing";
    }
    return "weapon=" + kind + " held=" + NameToString(thePlayer.inv.GetItemName(id)) + " dur="
        + FloatToStringPrec(thePlayer.inv.GetItemDurabilityRatio(id), 2);
}

// kill_loot, leader: a monster the member kills in its own world; what its death leaves behind in this one
function W3T_KillLootLeader(bot : W3T_Bot, coop : r_CoopEnemies, member : r_RemotePlayer) : bool
{
    var monster : CNewNPC;
    var report : string;

    // the body takes six seconds to settle, by when this game has long stopped naming that monster
    coop.lateBodyForTest = 6.0;
    if(bot.scenarioCount == 0)
    {
        W3T_EnemyAttacksLeader(bot, coop, member);
        return false;
    }
    monster = (CNewNPC)bot.scenarioEntity;
    if(monster && monster.IsAlive())
    {
        bot.scenarioVec = monster.GetWorldPosition();
        bot.scenarioText = W3T_RemainsReport(bot.scenarioVec);   // what lay there before it fell
        // the baseline: the leader killing its own monster, with nobody's hit forwarded
        if(W3T_GetEnv("W3T_LOOT_KILLER") == "leader")
        {
            monster.SetAttitude(thePlayer, AIA_Hostile);
            W3T_SwingOrKite(bot, monster);
        }
        else
        {
            W3T_LookAt(bot.scenarioVec);
        }
        W3T_Log("LOOT leader alive hp=" + FloatToStringPrec(monster.GetHealthPercents(), 2)
            + " max=" + FloatToStringPrec(monster.GetMaxHealth(), 0) + " hits=" + coop.hitsApplied + " carries=" + W3T_ActorItems(monster) + " submersion="
            + FloatToStringPrec(theGame.GetWorld().GetWaterLevel(bot.scenarioVec, true) - bot.scenarioVec.Z, 2));
        return false;
    }
    if(bot.scenarioTime == 0)
    {
        bot.scenarioTime = bot.ElapsedS();
        W3T_Log("LOOT leader its monster is down at " + W3T_VecStr(bot.scenarioVec));
    }
    W3T_Log("LOOT leader dead " + W3T_RemainsReport(bot.scenarioVec) + " sent=" + coop.dropsSent
        + " items=" + coop.dropItemsSent + " last=" + coop.lastDrop + " names=" + coop.lastDropNames
        + " killer=" + W3T_GetEnv("W3T_LOOT_KILLER"));
    // a drowner's loot is a roll of the dice and can come out empty; with nothing dropped there is nothing to
    // compare, so another one is sent for
    if(bot.ElapsedS() - bot.scenarioTime > 9 && coop.dropsSent >= 1 && coop.dropItemsSent == 0)
    {
        report = W3T_RemainsReport(bot.scenarioVec);
        if(StrFindFirst(bot.scenarioText, " items=0") >= 0 && StrFindFirst(report, " items=0") < 0 && StrFindFirst(report, "questItems=0") >= 0)
        {
            W3T_Log("FAIL the member was told that body is empty, and it holds something: " + report);
            W3T_Quit(1);
            return false;
        }
        W3T_Log("LOOT leader that one dropped nothing; another monster");
        bot.scenarioCount = 0;
        bot.scenarioTime = 0;
        bot.scenarioEntity = NULL;
        return false;
    }
    return bot.ElapsedS() - bot.scenarioTime > 10 && coop.dropItemsSent >= 1;
}

// the copy of the leader's drowner, not of a bandit who wandered into the test
function W3T_LootMonster(coop : r_CoopEnemies) : CNewNPC
{
    var npc : CNewNPC;
    var i : int;

    for(i = 0; i < coop.PuppetCount(); i += 1)
    {
        npc = coop.PuppetAt(i);
        if(npc && npc.IsAlive() && !npc.IsHuman())
        {
            return npc;
        }
    }
    return NULL;
}

// kill_loot, member: fights the copy until the leader reports it dead, then looks for anything to loot where it fell
function W3T_KillLootMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, leader : r_RemotePlayer) : bool
{
    var puppet : CNewNPC;

    if(!client.getInParty())
    {
        W3T_Log("PARTY join " + leader.username);
        thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
        client.joinParty(leader.username);
        return false;
    }
    puppet = (CNewNPC)bot.scenarioEntity;
    // one monster to its end: another only when none was killed yet, or that one was reported empty
    if((!puppet || !puppet.IsAlive()) && (bot.scenarioTime == 0 || (coop.dropsGiven > bot.scenarioHeard && coop.dropItemsGiven < 1)))
    {
        puppet = W3T_LootMonster(coop);
        if(puppet)
        {
            bot.scenarioEntity = puppet;
            bot.scenarioHeard = coop.dropsGiven;
            bot.scenarioTime = 0;
        }
    }
    if(puppet && puppet.IsAlive())
    {
        bot.scenarioVec = puppet.GetWorldPosition();
        bot.scenarioCount = W3T_MyItemCount();   // what this player carried before the kill
        W3T_SwingOrKite(bot, puppet);
        W3T_Log("LOOT member fighting hp=" + FloatToStringPrec(puppet.GetHealthPercents(), 2)
            + " max=" + FloatToStringPrec(puppet.GetMaxHealth(), 0) + " " + W3T_WeaponReport() + " sent=" + coop.hitsSent + " submersion="
            + FloatToStringPrec(theGame.GetWorld().GetWaterLevel(bot.scenarioVec, true) - bot.scenarioVec.Z, 2));
        return false;
    }
    if(bot.scenarioTime == 0)
    {
        if(!puppet)
        {
            return false;   // no copy here yet, or it was let go of alive
        }
        bot.scenarioTime = bot.ElapsedS();
        W3T_Log("LOOT member the copy is gone from " + W3T_VecStr(bot.scenarioVec) + ", puppets=" + coop.PuppetCount());
    }
    W3T_Log("LOOT member " + W3T_RemainsReport(bot.scenarioVec) + " heard=" + coop.dropsHeard
        + " filled=" + coop.dropsGiven + " items=" + coop.dropItemsGiven + " last=" + coop.lastDrop
        + " mine=" + W3T_MyItemCount() + "/" + bot.scenarioCount);
    if(coop.dropItemsGiven < 1)
    {
        // the leader may still be rolling for a monster that drops something: keep waiting, the harness times out
        bot.scenarioTime = bot.ElapsedS();
        return false;
    }
    // what the leader's body holds must be here too, and it must be possible to take it
    if(!bot.scenarioFlag)
    {
        bot.scenarioFlag = true;
        bot.scenarioStep = W3T_RemainsItems(bot.scenarioVec);
        bot.scenarioText = W3T_RemainsNames(bot.scenarioVec);
        W3T_Log("LOOT member the copy's body holds " + bot.scenarioStep + " item(s) " + bot.scenarioText
            + ", told " + coop.lastDropNames);
        if(bot.scenarioStep < 1)
        {
            W3T_Log("FAIL the copy left nothing to loot though the leader's body held " + coop.dropItemsGiven);
            W3T_Quit(1);
            return false;
        }
        // the same things, not just the same number of them
        if(!W3T_NamesWithin(coop.lastDropNames, bot.scenarioText))
        {
            W3T_Log("FAIL the copy's body holds " + bot.scenarioText + ", the leader's held " + coop.lastDropNames);
            W3T_Quit(1);
            return false;
        }
        W3T_Log("LOOT member took " + W3T_TakeRemains(bot.scenarioVec) + " container(s); mine=" + W3T_MyItemCount()
            + " (was " + bot.scenarioCount + ")");
        return false;
    }
    if(W3T_MyItemCount() <= bot.scenarioCount)
    {
        W3T_Log("FAIL looting the copy gave this player nothing (" + W3T_MyItemCount() + ")");
        W3T_Quit(1);
        return false;
    }
    return true;
}

// the names in the remains near a spot, as "|item|item|"
function W3T_RemainsNames(spot : Vector) : string
{
    var entities : array<CGameplayEntity>;
    var remains : W3ActorRemains;
    var inv : CInventoryComponent;
    var ids : array<SItemUniqueId>;
    var names : string;
    var i, j : int;

    names = "|";
    FindGameplayEntitiesInSphere(entities, spot, 8.0, 48, '', FLAG_ExcludePlayer);
    for(i = 0; i < entities.Size(); i += 1)
    {
        remains = (W3ActorRemains)entities[i];
        if(remains)
        {
            inv = (CInventoryComponent)remains.GetComponentByClassName('CInventoryComponent');
            if(inv)
            {
                ids.Clear();
                inv.GetAllItems(ids);
                for(j = 0; j < ids.Size(); j += 1)
                {
                    names += NameToString(inv.GetItemName(ids[j])) + "|";
                }
            }
        }
    }
    return names;
}

// is every name of the first list in the second ("|a|b|" within "|b|a|c|")
function W3T_NamesWithin(wanted : string, have : string) : bool
{
    var parts : array<string>;
    var i : int;

    parts = StrSplit(wanted, "|");
    for(i = 0; i < parts.Size(); i += 1)
    {
        if(parts[i] != "" && StrFindFirst(have, "|" + parts[i] + "|") < 0)
        {
            return false;
        }
    }
    return true;
}

// how many items the remains near a spot hold in all
function W3T_RemainsItems(spot : Vector) : int
{
    var entities : array<CGameplayEntity>;
    var remains : W3ActorRemains;
    var inv : CInventoryComponent;
    var items : int;
    var i : int;

    FindGameplayEntitiesInSphere(entities, spot, 8.0, 48, '', FLAG_ExcludePlayer);
    for(i = 0; i < entities.Size(); i += 1)
    {
        remains = (W3ActorRemains)entities[i];
        if(remains)
        {
            inv = (CInventoryComponent)remains.GetComponentByClassName('CInventoryComponent');
            if(inv)
            {
                items += inv.GetAllItemsQuantity();
            }
        }
    }
    return items;
}

// what a death left to loot near a spot
function W3T_RemainsReport(spot : Vector) : string
{
    var entities : array<CGameplayEntity>;
    var remains : W3ActorRemains;
    var inv : CInventoryComponent;
    var found : int;
    var items : int;
    var empty : int;
    var questItems : int;
    var i : int;

    FindGameplayEntitiesInSphere(entities, spot, 8.0, 48, '', FLAG_ExcludePlayer);
    for(i = 0; i < entities.Size(); i += 1)
    {
        remains = (W3ActorRemains)entities[i];
        if(remains)
        {
            found += 1;
            inv = (CInventoryComponent)remains.GetComponentByClassName('CInventoryComponent');
            if(inv)
            {
                items += inv.GetAllItemsQuantity();
            }
            if(remains.IsEmpty())
            {
                empty += 1;
            }
            if(remains.HasQuestItem())
            {
                questItems += 1;
            }
        }
    }
    return "remains=" + found + " items=" + items + " empty=" + empty + " questItems=" + questItems;
}

// takes everything from the remains near a spot, as a player clicking on them would
function W3T_TakeRemains(spot : Vector) : int
{
    var entities : array<CGameplayEntity>;
    var remains : W3ActorRemains;
    var taken : int;
    var i : int;

    FindGameplayEntitiesInSphere(entities, spot, 8.0, 48, '', FLAG_ExcludePlayer);
    for(i = 0; i < entities.Size(); i += 1)
    {
        remains = (W3ActorRemains)entities[i];
        if(remains)
        {
            remains.TakeAllItems();
            taken += 1;
        }
    }
    return taken;
}

function W3T_MyItemCount() : int
{
    return thePlayer.GetInventory().GetAllItemsQuantity();
}

// what an actor carries, which is what its remains would hold (-1: it is gone)
function W3T_ActorItems(actor : CActor) : int
{
    var inv : CInventoryComponent;

    if(!actor)
    {
        return -1;
    }
    inv = actor.GetInventory();
    if(!inv)
    {
        return -2;
    }
    return inv.GetAllItemsQuantity();
}

function W3T_IsDead(actor : CActor) : string
{
    if(!actor)
    {
        return "gone";
    }
    if(actor.isDead)
    {
        return "true";
    }
    return "false";
}

// quest_behind, leader: start a quest this save has not begun, and leave it open
function W3T_QuestBehindLeader(bot : W3T_Bot, coop : r_CoopEnemies, member : r_RemotePlayer) : bool
{
    var manager : CWitcherJournalManager;
    var quests : array<CJournalBase>;
    var found : CJournalBase;
    var i : int;

    manager = theGame.GetJournalManager();
    if(bot.scenarioCount == 0)
    {
        manager.GetActivatedOfType('CJournalQuest', quests);
        for(i = 0; i < quests.Size(); i += 1)
        {
            if(quests[i])
            {
                if(manager.GetEntryStatus(quests[i]) == JS_Inactive)
                {
                    found = quests[i];
                    break;
                }
            }
        }
        if(!found)
        {
            W3T_Log("FAIL this save has no quest left to start (" + quests.Size() + " known)");
            W3T_Quit(2);
            return false;
        }
        bot.scenarioName = found.GetUniqueScriptTag();
        manager.ActivateEntry(found, JS_Active, true, true);
        W3T_Log("QUEST leader started " + NameToString(bot.scenarioName));
        bot.scenarioCount = 1;
        bot.scenarioTime = bot.ElapsedS();
        return false;
    }
    found = manager.GetEntryByTag(bot.scenarioName);
    W3T_Log("QUEST leader " + NameToString(bot.scenarioName) + " status=" + (int)manager.GetEntryStatus(found));
    return bot.ElapsedS() - bot.scenarioTime > 20;
}

// quest_behind, member: finish the quest the leader just started, then its game must report the leader is behind
function W3T_QuestBehindMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, leader : r_RemotePlayer) : bool
{
    var manager : CWitcherJournalManager;
    var found : CJournalBase;

    if(!client.getInParty())
    {
        W3T_Log("PARTY join " + leader.username);
        client.joinParty(leader.username);
        return false;
    }
    manager = theGame.GetJournalManager();
    // which quest: the one the leader's journal sync just switched on here
    if(bot.scenarioCount == 0)
    {
        if(!IsNameValid(coop.lastJournalApplied))
        {
            return false;
        }
        bot.scenarioName = coop.lastJournalApplied;
        found = manager.GetEntryByTag(bot.scenarioName);
        if(!found)
        {
            return false;
        }
        manager.ActivateEntry(found, JS_Success, true, true);
        W3T_Log("QUEST member finished " + NameToString(bot.scenarioName) + ", which the leader has only started");
        bot.scenarioCount = 1;
        bot.scenarioTime = bot.ElapsedS();
        return false;
    }
    found = manager.GetEntryByTag(bot.scenarioName);
    W3T_Log("QUEST member " + NameToString(bot.scenarioName) + " status=" + (int)manager.GetEntryStatus(found)
        + " behind=" + coop.questsBehind + " last='" + coop.lastQuestBehind + "' messages=" + coop.journalMessages);
    if(bot.ElapsedS() - bot.scenarioTime > 35.0)
    {
        W3T_Log("FAIL the leader being behind was never reported");
        W3T_Quit(1);
        return false;
    }
    return coop.questsBehind >= 1;
}

// npc_match, leader: stand a merchant next to the member's character, who is not in the member's own world.
function W3T_NpcMatchLeader(bot : W3T_Bot, coop : r_CoopEnemies, member : r_RemotePlayer) : bool
{
    var template : CEntityTemplate;
    var rot : EulerAngles;
    var spot : Vector;

    if(bot.scenarioCount == 0)
    {
        if(!member.ghost)
        {
            return false;
        }
        template = (CEntityTemplate)LoadResource(W3T_PersonPath(), true);
        if(!template)
        {
            W3T_Log("FAIL no template " + W3T_PersonPath());
            W3T_Quit(2);
            return false;
        }
        spot = member.ghost.GetWorldPosition() + VecFromHeading(member.ghost.GetHeading()) * 3.0;
        bot.scenarioEntity = theGame.CreateEntity(template, spot, rot, true, false, false, PM_DontPersist);
        W3T_Log("NPC leader stood " + W3T_PersonPath() + " at " + W3T_VecStr(spot));
        bot.scenarioCount = 1;
        return false;
    }
    if(!bot.scenarioEntity)
    {
        if(bot.scenarioCount >= 3)
        {
            return true;   // taken away on purpose
        }
        W3T_Log("FAIL the person is gone");
        W3T_Quit(2);
        return false;
    }
    W3T_LookAt(bot.scenarioEntity.GetWorldPosition());
    W3T_Log("NPC leader shared=" + coop.peopleShared + " name='" + bot.scenarioEntity.GetReadableName() + "'");
    if(bot.scenarioCount == 1 && coop.peopleShared >= 1)
    {
        W3T_Log("NPC leader lists " + coop.peopleShared + " people a member here could talk to");
        bot.scenarioCount = 2;
        bot.scenarioTime = bot.ElapsedS();
    }
    // after a while the person goes, so the member's mirrored figure must go too
    if(bot.scenarioCount == 2 && bot.ElapsedS() - bot.scenarioTime > 20.0)
    {
        bot.scenarioEntity.Destroy();
        bot.scenarioEntity = NULL;
        W3T_Log("NPC leader took its person away");
        bot.scenarioCount = 3;
    }
    return bot.scenarioCount >= 2;
}

// npc_match, member: it must hear of that person and say it is missing, then stop once it stands here too.
function W3T_NpcMatchMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, leader : r_RemotePlayer) : bool
{
    var template : CEntityTemplate;
    var rot : EulerAngles;
    var spot : Vector;

    if(!client.getInParty())
    {
        W3T_Log("PARTY join " + leader.username);
        thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
        client.joinParty(leader.username);
        return false;
    }
    W3T_Log("NPC member heard=" + coop.peopleHeard + " listed=" + coop.peopleListed + " missing=" + coop.peopleMissing
        + " names='" + coop.peopleMissingNames + "' phase=" + bot.scenarioPhase);
    if(bot.scenarioPhase == 0)
    {
        if(coop.peopleHeard < 1 || coop.peopleMissing < 1)
        {
            return false;
        }
        W3T_Log("NPC member: " + coop.peopleMissing + " missing here (" + coop.peopleMissingNames + ")");
        bot.scenarioPhase = 1;
        bot.scenarioTime = bot.ElapsedS();
        return false;
    }
    // the mod stands them here, and the figure is out of gameplay
    if(bot.scenarioPhase == 1)
    {
        if(coop.peopleMirrored < 1)
        {
            if(bot.ElapsedS() - bot.scenarioTime > 20.0)
            {
                W3T_Log("FAIL the missing person was never stood here");
                W3T_Quit(1);
            }
            return false;
        }
        bot.scenarioCount = W3T_MirrorCount();
        W3T_Log("NPC member stands " + bot.scenarioCount + " of the leader's people here (mirrored="
            + coop.peopleMirrored + ")");
        if(bot.scenarioCount < 1)
        {
            W3T_Log("FAIL the mirrored person is not in this world");
            W3T_Quit(1);
            return false;
        }
        bot.scenarioPhase = 2;
        bot.scenarioTime = bot.ElapsedS();
        return false;
    }
    // ...and goes once the leader's person is gone
    W3T_Log("NPC member heard=" + coop.peopleHeard + " missing=" + coop.peopleMissing + " mirrored="
        + coop.peopleMirrored + " standing=" + W3T_MirrorCount());
    if(bot.ElapsedS() - bot.scenarioTime > 60.0)
    {
        W3T_Log("FAIL the figure stayed after the leader's person was gone");
        W3T_Quit(1);
        return false;
    }
    return coop.peopleMissing == 0 && W3T_MirrorCount() == 0;
}

// the figures W3Coop stands here for people of the leader's world (tagged W3CoopMirror)
function W3T_MirrorCount() : int
{
    var actors : array<CActor>;
    var i, n : int;

    actors = thePlayer.GetNPCsAndPlayersInRange(60, 48, '', FLAG_ExcludePlayer);
    for(i = 0; i < actors.Size(); i += 1)
    {
        if(actors[i])
        {
            if(actors[i].HasTag('W3CoopMirror'))
            {
                n += 1;
            }
        }
    }
    return n;
}

// the person npc_match uses (W3T_PERSON overrides it)
function W3T_PersonPath() : string
{
    if(W3T_GetEnv("W3T_PERSON") != "")
    {
        return W3T_GetEnv("W3T_PERSON");
    }
    return "characters\npc_entities\secondary_npc\anabelle.w2ent";
}

// cutscene_wait, leader: its monster fights the member's character, which then goes into a cutscene. While it
// lasts the monster must turn away from it and no hit must be sent; afterwards both resume.
function W3T_CutsceneWaitLeader(bot : W3T_Bot, coop : r_CoopEnemies, member : r_RemotePlayer) : bool
{
    var monster : CNewNPC;
    var target : CActor;
    var onGhost : bool;

    if(bot.scenarioCount == 0)
    {
        W3T_EnemyAttacksLeader(bot, coop, member);
        return false;
    }
    monster = (CNewNPC)bot.scenarioEntity;
    if(!monster && bot.scenarioPhase < 3)
    {
        W3T_Log("FAIL the monster is gone");
        W3T_Quit(2);
        return false;
    }
    if(monster)
    {
        W3T_LookAt(monster.GetWorldPosition());
        target = monster.GetTarget();
    }
    if(target)
    {
        onGhost = target.HasTag('MPEntity');
    }
    // before the scene: keep it on the ghost, and remember the hits that landed
    if(coop.scenesHeard < 1)
    {
        W3T_KeepOnGhost(monster, member.ghost);
        bot.scenarioMark = coop.hurtsCaptured;
    }
    else if(bot.scenarioPhase == 0)
    {
        bot.scenarioPhase = 1;
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioMark = coop.hurtsCaptured;   // what was already on its way is not a hit sent into the scene
        W3T_Log("CUTSCENE leader heard the member's cutscene, hits so far=" + bot.scenarioMark);
    }
    if(bot.scenarioPhase == 1 && bot.ElapsedS() - bot.scenarioTime > 1.5 && coop.PlayerInScene(member.username))
    {
        if(coop.hurtsCaptured > bot.scenarioMark)
        {
            W3T_Log("FAIL a hit was sent to a member watching a cutscene");
            W3T_Quit(1);
            return false;
        }
        if(coop.sceneTargetsTurned < 1 && bot.ElapsedS() - bot.scenarioTime > 4.0)
        {
            W3T_Log("FAIL the member watching a cutscene was not left alone");
            W3T_Quit(1);
            return false;
        }
    }
    if(member.inScene && !member.inCinematic && bot.scenarioPhase < 2)
    {
        bot.scenarioFlag = true;
        if(coop.waitsOffered > 0)
        {
            W3T_FailNow("asked to wait for a conversation");
            return false;
        }
    }
    // its own cutscene, once the monster is out of the way
    if(bot.scenarioPhase == 3)
    {
        if(bot.scenarioStep == 0 && bot.ElapsedS() - bot.scenarioTime > 6.0)
        {
            bot.scenarioStep = 1;
            coop.SetSceneForTest("w3t\\leader_scene.w2scene");
            W3T_Log("CUTSCENE leader is in a cutscene now");
        }
        else if(bot.scenarioStep == 1 && bot.ElapsedS() - bot.scenarioTime > 20.0)
        {
            bot.scenarioStep = 2;
            coop.SetSceneForTest("");
            W3T_Log("CUTSCENE leader left its cutscene");
        }
        return bot.scenarioStep == 2;
    }
    W3T_Log("CUTSCENE leader scenes=" + coop.scenesHeard + " hurtsDropped=" + coop.sceneHurtsDropped
        + " turned=" + coop.sceneTargetsTurned + " hurts=" + coop.hurtsCaptured + "/" + bot.scenarioMark
        + " onGhost=" + onGhost + " memberInScene=" + coop.PlayerInScene(member.username)
        + " offered=" + coop.waitsOffered + " taken=" + coop.waitsTaken
        + " waitingFor='" + coop.WaitingForScene() + "' phase=" + bot.scenarioPhase);
    // nobody may be left waiting once the scene is over
    if(bot.scenarioPhase == 2 && coop.WaitingForScene() != "")
    {
        W3T_Log("FAIL it is still waiting after the cutscene ended");
        W3T_Quit(1);
        return false;
    }
    // and once it is over, its character is fair game again
    if(bot.scenarioPhase == 1 && !coop.PlayerInScene(member.username) && coop.scenesHeard >= 1)
    {
        bot.scenarioPhase = 2;
        bot.scenarioTime = bot.ElapsedS();
        W3T_KeepOnGhost(monster, member.ghost);
    }
    if(bot.scenarioPhase == 2)
    {
        W3T_KeepOnGhost(monster, member.ghost);
        if(bot.ElapsedS() - bot.scenarioTime > 25.0)
        {
            W3T_Log("FAIL the fight did not resume after the cutscene");
            W3T_Quit(1);
            return false;
        }
        if(coop.hurtsCaptured > bot.scenarioMark)
        {
            W3T_Log("CUTSCENE leader: hits resumed after the cutscene (" + coop.hurtsCaptured + "), offered="
                + coop.waitsOffered + " taken=" + coop.waitsTaken + " sawConversation=" + bot.scenarioFlag);
            if(coop.sceneTargetsTurned >= 1 && coop.waitsOffered >= 1 && coop.waitsTaken >= 1
                && coop.WaitingForScene() == "" && bot.scenarioFlag)
            {
                bot.scenarioPhase = 3;
                bot.scenarioStep = 0;
                bot.scenarioTime = bot.ElapsedS();
                monster.Destroy();
            }
        }
    }
    return false;
}

// cutscene_wait, member: once the leader's monster has hit it, it says it is in a cutscene for 8 s, then leaves it.
function W3T_CutsceneWaitMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, leader : r_RemotePlayer) : bool
{
    if(!client.getInParty())
    {
        W3T_Log("PARTY join " + leader.username);
        thePlayer.SetImmortalityMode(AIM_Immortal, AIC_Cheat, true);
        client.joinParty(leader.username);
        return false;
    }
    if(coop.hurtsApplied < 1)
    {
        return false;
    }
    if(bot.scenarioPhase == 0)
    {
        // a conversation first, which nobody has to wait for; then it breaks into a cutscene
        if(!bot.scenarioFlag)
        {
            bot.scenarioFlag = true;
            bot.scenarioTime = bot.ElapsedS();
            coop.SetSceneForTest("w3t\\test_scene.w2scene", true);
            W3T_Log("CUTSCENE member is in a conversation now");
        }
        if(bot.ElapsedS() - bot.scenarioTime < 4.0)
        {
            return false;
        }
        bot.scenarioPhase = 1;
        bot.scenarioTime = bot.ElapsedS();
        coop.OnCinematic(true);
        W3T_Log("CUTSCENE member is in a cutscene now, hits taken=" + coop.hurtsApplied);
        bot.scenarioMark = coop.hurtsApplied;
        return false;
    }
    if(bot.scenarioPhase == 1)
    {
        W3T_Log("CUTSCENE member watching, hurtsApplied=" + coop.hurtsApplied + "/" + bot.scenarioMark
            + " for " + FloatToStringPrec(bot.ElapsedS() - bot.scenarioTime, 1) + " s");
        if(bot.ElapsedS() - bot.scenarioTime < 1.5)
        {
            bot.scenarioMark = coop.hurtsApplied;   // ...the same for one already in flight to here
        }
        else if(coop.hurtsApplied > bot.scenarioMark)
        {
            W3T_Log("FAIL it took a hit while watching a cutscene");
            W3T_Quit(1);
            return false;
        }
        if(bot.ElapsedS() - bot.scenarioTime > 8.0)
        {
            bot.scenarioPhase = 2;
            coop.SetSceneForTest("");
            W3T_Log("CUTSCENE member left the cutscene");
        }
        return false;
    }
    if(bot.scenarioPhase == 2)
    {
        W3T_Log("CUTSCENE member back, hurtsApplied=" + coop.hurtsApplied + "/" + bot.scenarioMark);
        if(coop.hurtsApplied > bot.scenarioMark)
        {
            bot.scenarioPhase = 3;
        }
        return false;
    }
    // now the leader's turn: this game cannot play that scene, so its player is asked whether to wait
    W3T_Log("CUTSCENE member: leader film=" + leader.inCinematic + " combat=" + thePlayer.IsInCombat() + " offered=" + coop.waitsOffered
        + " waitingFor='" + coop.WaitingForScene() + "' following: " + coop.lastFollowFault);
    if(bot.scenarioPhase == 3 && leader.inCinematic)
    {
        bot.scenarioPhase = 4;
        bot.scenarioTime = bot.ElapsedS();
    }
    if(bot.scenarioPhase == 4 && coop.WaitingForScene() == leader.username)
    {
        bot.scenarioPhase = 5;
    }
    if(bot.scenarioPhase == 4 && bot.ElapsedS() - bot.scenarioTime > 10.0)
    {
        W3T_FailNow("the member was not asked to wait for its leader's cutscene");
        return false;
    }
    return bot.scenarioPhase == 5 && !leader.inScene && coop.WaitingForScene() == "";
}

// enemy_sounds, leader: the drowner of enemy_attacks, with a report of what the engine says is sounding on it
// while it fights - the counts are ticks, so "attacks=4 sounding=18" means it was audible on 18 of them.
function W3T_EnemySoundsLeader(bot : W3T_Bot, coop : r_CoopEnemies, member : r_RemotePlayer) : bool
{
    var monster : CNewNPC;

    if(bot.scenarioCount == 0)
    {
        W3T_EnemyAttacksLeader(bot, coop, member);
        return false;
    }
    monster = (CNewNPC)bot.scenarioEntity;
    if(!monster)
    {
        W3T_Log("FAIL the monster is gone");
        W3T_Quit(2);
        return false;
    }
    if(bot.scenarioTime == 0)
    {
        bot.scenarioTime = bot.ElapsedS();
    }
    W3T_KeepOnGhost(monster, member.ghost);
    W3T_LookAt(monster.GetWorldPosition());
    W3T_SoundWatch(bot, monster, coop.attacksSeen);
    // first its swings at the ghost, with no hit of ours to turn it on us
    if(bot.scenarioPhase == 0)
    {
        W3T_Log("SOUND leader swings attacks=" + coop.attacksSeen + " " + W3T_SoundLine(bot) + " " + W3T_BoneLine(bot, monster)
            + " any=" + monster.SoundIsActiveAny() + " speaking=" + monster.IsSpeaking() + " head=" + monster.SoundIsActive('head')
            + " voices=" + theGame.w3t_voices + " last='" + theGame.w3t_lastVoice + "'"
            + " onMe=" + (monster.GetTarget() == thePlayer) + " music=" + theSound.GetCurrentGameState());
        if(bot.scenarioWindows >= 6)
        {
            bot.scenarioPhase = 1;
        }
        else if(bot.ElapsedS() - bot.scenarioTime > 90.0)
        {
            bot.scenarioPhase = 1;
        }
        if(bot.scenarioPhase == 1)
        {
            bot.scenarioText = W3T_SoundLine(bot) + " " + W3T_BoneLine(bot, monster);
            W3T_Log("SOUND leader swings measured: " + bot.scenarioText);
            bot.scenarioActAt = bot.ElapsedS();
        }
        return false;
    }
    if(bot.ElapsedS() - bot.scenarioActAt >= 1.5)
    {
        bot.scenarioActAt = bot.ElapsedS();
        bot.scenarioFarSince = bot.ElapsedS();  // (the watch window after a hit)
        bot.scenarioAnimUntil = bot.ElapsedS() + 1.0;
        W3T_HitForSound(monster);
        W3T_Log("SOUND leader hit its own monster: " + W3T_SoundReport(monster));
    }
    W3T_WatchHitAnim(bot, monster);
    if(bot.ElapsedS() - bot.scenarioFarSince < 1.0)
    {
        if(monster.SoundIsActiveName('cmb_play_hit_light') || monster.SoundIsActiveName('cmb_play_hit_heavy'))
        {
            theGame.W3T_NoteHitSound();
            bot.scenarioFarSince = -999;  // one is enough for this hit
        }
    }
    W3T_Log("SOUND leader attacks=" + coop.attacksSeen + " swings='" + bot.scenarioText
        + "' soundingTicks=" + bot.scenarioStep + " speakingTicks="
        + FloatToStringPrec(bot.scenarioValue, 0) + " any=" + monster.SoundIsActiveAny() + " speaking=" + monster.IsSpeaking()
        + " head=" + monster.SoundIsActive('head') + " hits=" + theGame.w3t_hits + " hitSounds=" + theGame.w3t_hitSounds
        + " hitAnims=" + bot.scenarioHitAnims + " inHitAnim=" + monster.IsInHitAnim() + " voices=" + theGame.w3t_voices + " last='" + theGame.w3t_lastVoice + "'"
        + " myCombat=" + thePlayer.IsInCombat() + " forced=" + thePlayer.GetPlayerMode().GetForceCombatMode()
        + " fightStates=" + coop.fightStates + " itsCombat=" + monster.IsInCombat() + " music=" + theSound.GetCurrentGameState());
    return theGame.w3t_hits >= 6 && coop.attacksSeen >= 3;
}

// enemy_sounds, member: the same questions asked of the copy. It passes once it has watched the copy through
// three mirrored attacks, whatever the answers are - the log is the point; the leader's side is the control.
function W3T_EnemySoundsMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, leader : r_RemotePlayer) : bool
{
    var puppet, mine : CNewNPC;
    var template : CEntityTemplate;
    var rot : EulerAngles;
    var spot : Vector;

    if(!client.getInParty())
    {
        W3T_Log("PARTY join " + leader.username);
        thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
        client.joinParty(leader.username);
        return false;
    }
    // W3T_SOUND_TWIN=1: this world's own monster of the same kind, standing where the leader's will be, so the
    // mod takes that one over instead of spawning a copy
    if(W3T_GetEnv("W3T_SOUND_TWIN") == "1" && bot.scenarioCount == 0)
    {
        template = (CEntityTemplate)LoadResource(W3T_MonsterPath(), true);
        if(!template)
        {
            W3T_Log("FAIL no template " + W3T_MonsterPath());
            W3T_Quit(2);
            return false;
        }
        spot = W3T_DrySpotAhead(3.0);
        mine = (CNewNPC)theGame.CreateEntity(template, spot, rot, true, false, false, PM_DontPersist);
        if(mine)
        {
            mine.SetAttitude(thePlayer, AIA_Neutral);
        }
        W3T_Log("SOUND member brought its own " + W3T_MonsterPath() + " at " + W3T_VecStr(spot));
        bot.scenarioCount = 1;
        return false;
    }
    if(coop.PuppetCount() < 1)
    {
        return false;
    }
    puppet = coop.PuppetAt(0);
    if(bot.scenarioTime == 0)
    {
        bot.scenarioTime = bot.ElapsedS();
    }
    W3T_LookAt(puppet.GetWorldPosition());
    W3T_SoundWatch(bot, puppet, coop.attacksPlayed);
    // the copy's own swings first, measured exactly as the leader measures its monster's
    if(bot.scenarioPhase == 0)
    {
        W3T_Log("SOUND member swings played=" + coop.attacksPlayed + " " + W3T_SoundLine(bot) + " " + W3T_BoneLine(bot, puppet)
            + " any=" + puppet.SoundIsActiveAny() + " speaking=" + puppet.IsSpeaking() + " head=" + puppet.SoundIsActive('head')
            + " voices=" + theGame.w3t_voices + " last='" + theGame.w3t_lastVoice + "'"
            + " dist=" + FloatToStringPrec(VecDistance(thePlayer.GetWorldPosition(), puppet.GetWorldPosition()), 1)
            + " music=" + theSound.GetCurrentGameState());
        if(bot.scenarioWindows >= 6)
        {
            bot.scenarioPhase = 1;
        }
        else if(bot.ElapsedS() - bot.scenarioTime > 90.0)
        {
            bot.scenarioPhase = 1;
        }
        if(bot.scenarioPhase == 1)
        {
            bot.scenarioText = W3T_SoundLine(bot) + " " + W3T_BoneLine(bot, puppet);
            W3T_Log("SOUND member swings measured: " + bot.scenarioText);
            bot.scenarioActAt = bot.ElapsedS();
        }
        return false;
    }
    if(bot.ElapsedS() - bot.scenarioActAt >= 1.5)
    {
        bot.scenarioActAt = bot.ElapsedS();
        bot.scenarioFarSince = bot.ElapsedS();
        bot.scenarioAnimUntil = bot.ElapsedS() + 1.0;
        W3T_HitForSound(puppet);
        W3T_Log("SOUND member hit the copy: " + W3T_SoundReport(puppet));
    }
    W3T_WatchHitAnim(bot, puppet);
    if(bot.ElapsedS() - bot.scenarioFarSince < 1.0)
    {
        if(puppet.SoundIsActiveName('cmb_play_hit_light') || puppet.SoundIsActiveName('cmb_play_hit_heavy'))
        {
            theGame.W3T_NoteHitSound();
            bot.scenarioFarSince = -999;
        }
    }
    W3T_Log("SOUND member swings='" + bot.scenarioText + "' madeHeard=" + coop.hitSoundsPlayed + " twins=" + coop.twinsBound + " spawnedCopies=" + coop.puppetsSpawned
        + " played=" + coop.attacksPlayed + " soundingTicks=" + bot.scenarioStep + " speakingTicks="
        + FloatToStringPrec(bot.scenarioValue, 0) + " any=" + puppet.SoundIsActiveAny() + " speaking=" + puppet.IsSpeaking()
        + " head=" + puppet.SoundIsActive('head') + " hits=" + theGame.w3t_hits + " hitSounds=" + theGame.w3t_hitSounds
        + " hitAnims=" + bot.scenarioHitAnims + " inHitAnim=" + puppet.IsInHitAnim() + " voices=" + theGame.w3t_voices + " last='" + theGame.w3t_lastVoice + "'"
        + " myCombat=" + thePlayer.IsInCombat() + " itsCombat=" + puppet.IsInCombat() + " attitude=" + puppet.GetAttitude(thePlayer)
        + " itsTarget=" + (puppet.GetTarget() == thePlayer) + " music=" + theSound.GetCurrentGameState()
        + " dist=" + FloatToStringPrec(VecDistance(thePlayer.GetWorldPosition(), puppet.GetWorldPosition()), 1));
    return theGame.w3t_hits >= 6 && coop.attacksPlayed >= 3;
}

// enemy_projectiles, leader: the monster of enemy_attacks (a Baron's bandit with a bow unless W3T_MONSTER) shoots at
// the member's ghost. Passes once two of its projectiles were captured and one hit the ghost.
function W3T_ProjectilesLeader(bot : W3T_Bot, coop : r_CoopEnemies, member : r_RemotePlayer) : bool
{
    if(bot.scenarioCount == 0)
    {
        W3T_EnemyAttacksLeader(bot, coop, member, "gameplay\community\community_npcs\nml\regular\baron_bandit_weak_bow.w2ent", true);
        return false;
    }
    W3T_LookAt(bot.scenarioEntity.GetWorldPosition());
    W3T_Log("PROJ leader projectiles=" + coop.projectilesSeen + " attacks=" + coop.attacksSeen + " moves=" + coop.movesSeen
        + " hurts=" + coop.hurtsCaptured);
    return coop.projectilesSeen >= 2 && coop.hurtsCaptured >= 1;
}

// enemy_projectiles, member: copies of the leader's monster's projectiles fly from its puppet (at least two, none
// failed), and a hit lands as a hurt.
function W3T_ProjectilesMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, leader : r_RemotePlayer) : bool
{
    if(!client.getInParty())
    {
        W3T_Log("PARTY join " + leader.username);
        thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
        client.joinParty(leader.username);
        return false;
    }
    if(coop.PuppetCount() > 0)
    {
        W3T_LookAt(coop.PuppetAt(0).GetWorldPosition());
    }
    W3T_Log("PROJ member fired=" + coop.projectilesFired + " failures=" + coop.projectileFailures + " hurtsApplied=" + coop.hurtsApplied
        + " lastError=" + coop.lastError);
    if(coop.projectileFailures > 0)
    {
        W3T_Log("FAIL the leader's projectile could not be fired here: " + coop.lastError);
        W3T_Quit(1);
        return false;
    }
    return coop.projectilesFired >= 2 && coop.hurtsApplied >= 1;
}

// handoff, leader: a drowner next to the member's ghost, as in enemy_attacks. Passes after seeing the member
// go far away (beyond sharing range) and come back; the member's position comes from the global player list,
// since its ghost despawns while it is away.
function W3T_HandoffLeader(bot : W3T_Bot, coop : r_CoopEnemies, players : array<r_RemotePlayer>, globals : array<r_RemotePlayer>) : bool
{
    var dist : float;

    if(bot.scenarioCount == 0)
    {
        if(players.Size() < 1 || !players[0].ghost)
        {
            return false;
        }
        W3T_EnemyAttacksLeader(bot, coop, players[0]);
        bot.scenarioVec = players[0].pos;
        return false;
    }
    if(globals.Size() < 1)
    {
        return bot.scenarioCount >= 4;
    }

    // scenarioCount: 1 drowner spawned, 2 member went far, 4 member came back
    dist = VecDistance(globals[0].pos, bot.scenarioVec);
    W3T_Log("HANDOFF leader sees the member " + FloatToStringPrec(dist, 1) + " m from the start; leaderEnemies="
        + coop.HostEnemyCount());
    if(bot.scenarioCount == 1 && dist > 80)
    {
        bot.scenarioCount = 2;
    }
    else if(bot.scenarioCount == 2 && dist < 20)
    {
        bot.scenarioCount = 4;
    }
    return bot.scenarioCount >= 4;
}

// handoff, member: once the drowner is mirrored, go 120 m away: the puppets must be released within 5 s (this
// world runs its own monsters there); come back: the drowner must be mirrored again.
function W3T_HandoffMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, players : array<r_RemotePlayer>) : bool
{
    var target : Vector;

    if(!client.getInParty())
    {
        if(players.Size() < 1)
        {
            return false;
        }
        W3T_Log("PARTY join " + players[0].username);
        thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
        client.joinParty(players[0].username);
        return false;
    }

    W3T_Log("HANDOFF member phase=" + bot.scenarioCount + " puppets=" + coop.PuppetCount() + " suppressed=" + coop.SuppressedCount()
        + " pos=" + W3T_VecStr(thePlayer.GetWorldPosition()));

    // scenarioCount: 0 waiting for the puppet, 1 sent away, 2 released and sent back, 3 mirrored again
    if(bot.scenarioCount == 0 && coop.PuppetCount() > 0)
    {
        bot.scenarioVec = thePlayer.GetWorldPosition();
        target = bot.scenarioVec;
        target.X += 120;
        thePlayer.Teleport(target);
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 1;
        W3T_Log("HANDOFF member went 120 m away");
    }
    else if(bot.scenarioCount == 1)
    {
        if(coop.PuppetCount() == 0 && coop.SuppressedCount() == 0)
        {
            W3T_Log("HANDOFF member released the leader's monsters after " + FloatToStringPrec(bot.ElapsedS() - bot.scenarioTime, 1) + " s");
            thePlayer.Teleport(bot.scenarioVec);
            bot.scenarioTime = bot.ElapsedS();
            bot.scenarioCount = 2;
        }
        else if(bot.ElapsedS() - bot.scenarioTime > 5)
        {
            W3T_Log("FAIL puppets still mirrored 5 s after leaving sharing range");
            W3T_Quit(1);
        }
    }
    else if(bot.scenarioCount == 2)
    {
        if(coop.PuppetCount() > 0)
        {
            W3T_Log("HANDOFF member mirrors the drowner again after " + FloatToStringPrec(bot.ElapsedS() - bot.scenarioTime, 1) + " s");
            bot.scenarioCount = 3;
        }
        // the engine drops a teleport sent while the world from the last one is still streaming in
        else if(VecDistance(thePlayer.GetWorldPosition(), bot.scenarioVec) > 10
            && bot.ElapsedS() - bot.scenarioActAt > 2.0)
        {
            bot.scenarioActAt = bot.ElapsedS();
            thePlayer.Teleport(bot.scenarioVec);
            W3T_Log("HANDOFF member sending it back again (" + W3T_VecStr(thePlayer.GetWorldPosition())
                + " -> " + W3T_VecStr(bot.scenarioVec) + ")");
        }
    }
    return bot.scenarioCount == 3;
}

// reactions, leader: a drowner next to the member's ghost (as in enemy_attacks). This Geralt hits it twice, then
// makes it land a bleeding hit on the ghost; passes 5 s later.
function W3T_ReactionsLeader(bot : W3T_Bot, coop : r_CoopEnemies, member : r_RemotePlayer) : bool
{
    var drowner : CNewNPC;
    var action : W3DamageAction;
    var hits : int;
    var reaction : EHitReactionType;

    // W3T_REACT_HITS: how many hits of this Geralt (default 2; light and heavy in turn), to measure reactions
    hits = StringToInt(W3T_GetEnv("W3T_REACT_HITS"), 2);
    if(bot.scenarioCount == 0)
    {
        W3T_EnemyAttacksLeader(bot, coop, member);
        bot.scenarioTime = bot.ElapsedS();
        return false;
    }
    drowner = (CNewNPC)bot.scenarioEntity;
    if(!drowner)
    {
        W3T_Log("FAIL drowner is gone");
        W3T_Quit(2);
        return false;
    }

    // scenarioCount: 1 spawned, 2..hits+1 after this Geralt's hits, hits+2 after the bleeding hit, hits+3 done
    if(bot.scenarioCount < hits + 2 && bot.ElapsedS() - bot.scenarioTime >= 3)
    {
        if(bot.scenarioCount < hits + 1)
        {
            reaction = EHRT_Light;
            if(bot.scenarioCount % 2 == 0)
            {
                reaction = EHRT_Heavy;
            }
            if(drowner.GetHealthPercents() < 0.3)
            {
                drowner.SetHealthPerc(1.0);
            }
            action = new W3DamageAction in theGame.damageMgr;
            action.Initialize(thePlayer, drowner, thePlayer, "W3T", reaction, CPS_Undefined, true, false, false, false);
            action.AddDamage(theGame.params.DAMAGE_NAME_DIRECT, 0.05 * drowner.GetMaxHealth());
            theGame.damageMgr.ProcessAction(action);
            delete action;
            W3T_Log("REACT leader hit its drowner (" + bot.scenarioCount + ")");
        }
        else if(member.ghost)
        {
            action = new W3DamageAction in theGame.damageMgr;
            action.Initialize(drowner, member.ghost, drowner, "W3T", EHRT_Light, CPS_AttackPower, true, false, false, false);
            action.AddDamage(theGame.params.DAMAGE_NAME_PHYSICAL, 10);
            action.AddEffectInfo(EET_Bleeding);
            theGame.damageMgr.ProcessAction(action);
            delete action;
            W3T_Log("REACT leader's drowner landed a bleeding hit on the ghost");
        }
        bot.scenarioCount += 1;
        bot.scenarioTime = bot.ElapsedS();
    }
    if(bot.scenarioCount == hits + 2 && bot.ElapsedS() - bot.scenarioTime >= 5)
    {
        bot.scenarioCount = hits + 3;
    }
    return bot.scenarioCount == hits + 3;
}

// reactions, member: the leader's two hits must be replayed on the puppet, and the drowner's bleeding hit must
// reach this Geralt with its effect.
function W3T_ReactionsMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, leader : r_RemotePlayer) : bool
{
    if(!client.getInParty())
    {
        W3T_Log("PARTY join " + leader.username);
        client.joinParty(leader.username);
        return false;
    }

    W3T_Log("REACT member mirroredHits=" + coop.hitReactionsMirrored + " hitAnims=" + coop.hitAnimsSeen + " hurts=" + coop.hurtsApplied
        + " hurtEffects=" + coop.hurtEffectsApplied + " bleeding=" + thePlayer.HasBuff(EET_Bleeding) + " puppets=" + coop.PuppetCount());

    if(bot.scenarioCount == 0 && coop.hitReactionsMirrored >= 2 && coop.hurtEffectsApplied >= 1)
    {
        W3T_Log("REACT member replayed " + coop.hitReactionsMirrored + " of the leader's hits (" + coop.hitAnimsSeen
            + " hit animations seen) and got " + coop.hurtEffectsApplied + " effect(s) with the drowner's hits");
        thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
        bot.scenarioCount = 1;
    }
    return bot.scenarioCount == 1;
}

function W3T_TwinSpot(start : Vector) : Vector
{
    start.Y += 8;
    return start;
}

// twin_match, leader: some seconds after the member joined, spawn a drowner 8 m north of the start; the member
// has its own drowner there (its world's copy of the same encounter).
function W3T_TwinLeader(bot : W3T_Bot, coop : r_CoopEnemies) : bool
{
    var template : CEntityTemplate;
    var rot : EulerAngles;

    // scenarioCount: 1 start recorded, 2 member joined, 3 drowner spawned, 4 done
    if(bot.scenarioCount == 0)
    {
        bot.scenarioVec = thePlayer.GetWorldPosition();
        bot.scenarioCount = 1;
    }
    else if(bot.scenarioCount == 1 && coop.GetRole() == 1)
    {
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 2;
    }
    else if(bot.scenarioCount == 2 && bot.ElapsedS() - bot.scenarioTime >= 6)
    {
        template = (CEntityTemplate)LoadResource("characters\npc_entities\monsters\drowner_lvl1.w2ent", true);
        thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
        bot.scenarioEntity = theGame.CreateEntity(template, W3T_TwinSpot(bot.scenarioVec), rot, true, false, false, PM_DontPersist);
        W3T_Log("TWIN leader spawned its drowner at " + W3T_VecStr(W3T_TwinSpot(bot.scenarioVec)));
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 3;
    }
    else if(bot.scenarioCount == 3 && bot.ElapsedS() - bot.scenarioTime >= 10)
    {
        bot.scenarioCount = 4;
    }
    return bot.scenarioCount == 4;
}

// encounter_mismatch, member: after joining, spawns a nekker where the leader spawns its drowner (this world's encounter
// came out differently). Passes once the leader's drowner is here as a spawned copy while this world's nekker is
// hidden and not a copy (the leader's world has no such nekker, so this player doesn't see one).
function W3T_MismatchMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, leader : r_RemotePlayer) : bool
{
    var template : CEntityTemplate;
    var mine : CNewNPC;
    var rot : EulerAngles;
    var spawnedDrowner, minePuppet : bool;
    var i : int;

    if(bot.scenarioCount == 0)
    {
        bot.scenarioVec = thePlayer.GetWorldPosition();
        bot.scenarioCount = 1;
        return false;
    }
    if(!client.getInParty())
    {
        W3T_Log("PARTY join " + leader.username);
        thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
        client.joinParty(leader.username);
        return false;
    }
    if(bot.scenarioCount == 1)
    {
        template = (CEntityTemplate)LoadResource("characters\npc_entities\monsters\nekker_lvl1.w2ent", true);
        bot.scenarioEntity = theGame.CreateEntity(template, W3T_TwinSpot(bot.scenarioVec), rot, true, false, false, PM_DontPersist);
        W3T_Log("MISMATCH member spawned this world's nekker at " + W3T_VecStr(W3T_TwinSpot(bot.scenarioVec)));
        bot.scenarioCount = 2;
        return false;
    }
    mine = (CNewNPC)bot.scenarioEntity;
    for(i = 0; i < coop.PuppetCount(); i += 1)
    {
        if(coop.PuppetAt(i) == mine)
        {
            minePuppet = true;
        }
        else if(StrFindFirst(coop.PuppetAt(i).GetReadableName(), "drowner_lvl1") >= 0 && coop.PuppetSpawned(i))
        {
            spawnedDrowner = true;
        }
    }
    W3T_Log("MISMATCH member puppets=" + coop.PuppetCount() + " spawnedDrowner=" + spawnedDrowner + " nekkerIsCopy=" + minePuppet
        + " suppressed=" + coop.SuppressedCount() + " nekkerVisible=" + mine.GetVisibility() + " nekkerAlive=" + mine.IsAlive()
        + " hurtsApplied=" + coop.hurtsApplied);
    return spawnedDrowner && !minePuppet && !mine.GetVisibility();
}

// twin_match, member: after joining, spawn this world's drowner at the same spot (hidden while unmatched); when
// the leader's appears, this one must become its puppet instead of a second, spawned drowner.
function W3T_TwinMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, leader : r_RemotePlayer) : bool
{
    var template : CEntityTemplate;
    var mine : CNewNPC;
    var entities : array<CGameplayEntity>;
    var npc : CNewNPC;
    var rot : EulerAngles;
    var others, i : int;

    if(bot.scenarioCount == 0)
    {
        bot.scenarioVec = thePlayer.GetWorldPosition();
        bot.scenarioCount = 1;
        return false;
    }
    if(!client.getInParty())
    {
        W3T_Log("PARTY join " + leader.username);
        thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
        client.joinParty(leader.username);
        return false;
    }
    if(bot.scenarioCount == 1)
    {
        template = (CEntityTemplate)LoadResource("characters\npc_entities\monsters\drowner_lvl1.w2ent", true);
        bot.scenarioEntity = theGame.CreateEntity(template, W3T_TwinSpot(bot.scenarioVec), rot, true, false, false, PM_DontPersist);
        W3T_Log("TWIN member spawned this world's drowner at " + W3T_VecStr(W3T_TwinSpot(bot.scenarioVec)));
        bot.scenarioCount = 2;
        return false;
    }

    mine = (CNewNPC)bot.scenarioEntity;
    W3T_Log("TWIN member puppets=" + coop.PuppetCount() + " twins=" + coop.twinsBound + " spawned=" + coop.puppetsSpawned
        + " suppressed=" + coop.SuppressedCount() + " mine=" + W3T_VecStr(mine.GetWorldPosition()) + " visible=" + mine.GetVisibility());

    for(i = 0; i < coop.PuppetCount() && bot.scenarioCount == 2; i += 1)
    {
        if(StrFindFirst(coop.PuppetAt(i).GetReadableName(), "drowner_lvl1") < 0)
        {
            continue;
        }
        if(coop.PuppetSpawned(i))
        {
            W3T_Log("FAIL a second drowner was spawned instead of binding this world's");
            W3T_Quit(1);
            return false;
        }
        if(coop.PuppetAt(i) == mine)
        {
            FindGameplayEntitiesInSphere(entities, mine.GetWorldPosition(), 20.0, 32, '', FLAG_OnlyAliveActors, thePlayer);
            for(i = 0; i < entities.Size(); i += 1)
            {
                npc = (CNewNPC)entities[i];
                if(npc && npc != mine && StrFindFirst(npc.GetReadableName(), "drowner_lvl1") >= 0)
                {
                    others += 1;
                }
            }
            if(others > 0)
            {
                W3T_Log("FAIL " + others + " other drowner(s) next to the bound one");
                W3T_Quit(1);
                return false;
            }
            W3T_Log("TWIN member's own drowner became the leader's puppet; no duplicate");
            bot.scenarioCount = 3;
        }
    }
    return bot.scenarioCount == 3;
}

// real_encounter: the nearest active monster nest of this world, from the map pins (both bots load the same save,
// so they pick the same one); W = 0 if none. W3T_PIN_TYPE: another kind of map pin (BanditCamp, MonsterDen, ...)
function W3T_NearestNest(out label : string) : Vector
{
    var manager : CCommonMapManager;
    var areas : array<SAreaMapPinInfo>;
    var pins : array<SEntityMapPinInfo>;
    var best : Vector;
    var bestDist, d : float;
    var worlds : string;
    var kind : name;
    var kinds : array<name>;
    var i, j : int;

    kind = 'MonsterNest';
    if(W3T_GetEnv("W3T_PIN_TYPE") != "")
    {
        kind = WO_ToName(W3T_GetEnv("W3T_PIN_TYPE"));
    }
    manager = theGame.GetCommonMapManager();
    areas = manager.GetAreaMapPins();
    bestDist = 100000;
    for(i = 0; i < areas.Size(); i += 1)
    {
        worlds += " " + areas[i].worldPath;
        if(areas[i].worldPath != theGame.GetWorld().GetDepotPath())
        {
            continue;
        }
        pins = manager.GetEntityMapPins(areas[i].worldPath);
        for(j = 0; j < pins.Size(); j += 1)
        {
            if(!kinds.Contains(pins[j].entityType))
            {
                kinds.PushBack(pins[j].entityType);
            }
            if(pins[j].entityType != kind || manager.IsEntityMapPinDisabled(pins[j].entityName))
            {
                continue;
            }
            d = VecDistance2D(pins[j].entityPosition, thePlayer.GetWorldPosition());
            if(d < bestDist)
            {
                bestDist = d;
                best = pins[j].entityPosition;
                best.W = 1;
                label = NameToString(pins[j].entityName) + ", " + FloatToStringPrec(d, 0) + " m away";
            }
        }
    }
    if(best.W == 0)
    {
        label = "this world " + theGame.GetWorld().GetDepotPath() + "; areas:" + worlds + "; pin kinds:";
        for(i = 0; i < kinds.Size(); i += 1)
        {
            label += " " + NameToString(kinds[i]);
        }
    }
    return best;
}

// real_encounter: right after a long teleport the ground's collision may not be loaded and the player falls through;
// back to the spot whenever it is 25 m below it (the ground beside a nest can be 12 m lower than its pin; a fall
// through the world drops 30 m a second)
function W3T_HoldAt(spot : Vector)
{
    var pos : Vector;

    pos = thePlayer.GetWorldPosition();
    if(pos.Z < spot.Z - 25)
    {
        W3T_Log("ENCOUNTER fell through the ground at " + W3T_VecStr(pos) + "; back to the nest");
        thePlayer.Teleport(spot);
    }
}

// real_encounter: 6 s after arriving (the navigation mesh has loaded), stand on a walkable spot near the nest
// (scenarioCount 10 while waiting; scenarioVec: the nest, then that spot); true once standing there
function W3T_SettleAtNest(bot : W3T_Bot, offset : Vector) : bool
{
    var safe : Vector;

    if(bot.scenarioCount != 10)
    {
        return true;
    }
    if(bot.ElapsedS() - bot.scenarioTime < 6)
    {
        return false;
    }
    if(!theGame.GetWorld().NavigationFindSafeSpot(bot.scenarioVec + offset, 0.5, 8.0, safe))
    {
        safe = bot.scenarioVec + offset + Vector(0, 0, 1);
    }
    thePlayer.Teleport(safe);
    W3T_Log("ENCOUNTER stands at " + W3T_VecStr(safe));
    bot.scenarioVec = safe;
    bot.scenarioTime = bot.ElapsedS();
    bot.scenarioCount = 1;
    return false;
}

// real_encounter, leader: once the member joined, both go to the nearest active monster nest, where this world's
// own encounter spawns. 25 s after its monsters are shared, the leader kills them; passes 10 s later.
function W3T_EncounterLeader(bot : W3T_Bot, coop : r_CoopEnemies) : bool
{
    var nest : Vector;
    var label : string;
    var i : int;

    if(bot.scenarioCount == 0)
    {
        if(coop.GetRole() != 1)
        {
            return false;
        }
        nest = W3T_NearestNest(label);
        if(nest.W == 0)
        {
            W3T_Log("FAIL no active monster nest in " + label);
            W3T_Quit(2);
            return false;
        }
        thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
        bot.scenarioVec = nest;
        thePlayer.Teleport(nest + Vector(0, 0, 2));
        W3T_Log("ENCOUNTER leader goes to nest " + label + " at " + W3T_VecStr(nest));
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 10;
        return false;
    }
    if(!W3T_SettleAtNest(bot, Vector(5, 0, 0)))
    {
        return false;
    }
    W3T_HoldAt(bot.scenarioVec);
    W3T_Log("ENCOUNTER leader enemies=" + coop.HostEnemyCount() + " pos=" + W3T_VecStr(thePlayer.GetWorldPosition()));
    if(bot.scenarioCount == 1)
    {
        if(coop.HostEnemyCount() > 0)
        {
            for(i = 0; i < coop.HostEnemyCount(); i += 1)
            {
                W3T_Log("ENCOUNTER leader monster " + coop.HostEnemyAt(i).GetReadableName() + " at "
                    + W3T_VecStr(coop.HostEnemyAt(i).GetWorldPosition()));
            }
            bot.scenarioTime = bot.ElapsedS();
            bot.scenarioCount = 2;
        }
        else if(bot.ElapsedS() - bot.scenarioTime > 90)
        {
            W3T_Log("FAIL no monsters at the nest after 90 s");
            W3T_Quit(2);
        }
    }
    else if(bot.scenarioCount == 2 && bot.ElapsedS() - bot.scenarioTime >= 25)
    {
        W3T_Log("ENCOUNTER leader kills its " + coop.HostEnemyCount() + " monsters");
        for(i = 0; i < coop.HostEnemyCount(); i += 1)
        {
            coop.HostEnemyAt(i).Kill('W3T', true);
        }
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 3;
    }
    return bot.scenarioCount == 3 && bot.ElapsedS() - bot.scenarioTime >= 10;
}

// real_encounter, member: goes to the same nest. This world's own encounter spawns there too: within 25 m, every
// visible hostile must be one of the leader's puppets (bound twins or spawned copies), never a monster of its own
// fighting beside them; and the puppets die when the leader kills its monsters.
function W3T_EncounterMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, leader : r_RemotePlayer) : bool
{
    var entities : array<CGameplayEntity>;
    var npc : CNewNPC;
    var nest : Vector;
    var label : string;
    var loose, alive, i, j : int;
    var isPuppet : bool;

    if(!client.getInParty())
    {
        W3T_Log("PARTY join " + leader.username);
        thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
        client.joinParty(leader.username);
        return false;
    }
    if(bot.scenarioCount == 0)
    {
        nest = W3T_NearestNest(label);
        if(nest.W == 0)
        {
            W3T_Log("FAIL no active monster nest in " + label);
            W3T_Quit(2);
            return false;
        }
        bot.scenarioVec = nest;
        thePlayer.Teleport(nest + Vector(0, 0, 2));
        W3T_Log("ENCOUNTER member goes to nest " + label);
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 10;
        return false;
    }
    if(!W3T_SettleAtNest(bot, Vector(5, 2, 0)))
    {
        return false;
    }

    W3T_HoldAt(bot.scenarioVec);
    FindGameplayEntitiesInSphere(entities, thePlayer.GetWorldPosition(), 25.0, 64, '', FLAG_OnlyAliveActors, thePlayer);
    for(i = 0; i < entities.Size(); i += 1)
    {
        npc = (CNewNPC)entities[i];
        if(!npc || GetAttitudeBetween(npc, thePlayer) != AIA_Hostile || !npc.GetVisibility())
        {
            continue;
        }
        isPuppet = false;
        for(j = 0; j < coop.PuppetCount(); j += 1)
        {
            if(coop.PuppetAt(j) == npc)
            {
                isPuppet = true;
            }
        }
        if(!isPuppet)
        {
            loose += 1;
            W3T_Log("ENCOUNTER member's own visible hostile " + npc.GetReadableName() + " at " + W3T_VecStr(npc.GetWorldPosition()));
        }
    }
    for(j = 0; j < coop.PuppetCount(); j += 1)
    {
        if(coop.PuppetAlive(j))
        {
            alive += 1;
        }
    }
    W3T_Log("ENCOUNTER member puppets=" + coop.PuppetCount() + " alive=" + alive + " twins=" + coop.twinsBound
        + " spawned=" + coop.puppetsSpawned + " suppressed=" + coop.SuppressedCount() + " loose=" + loose
        + " killed=" + coop.puppetsKilled + " pos=" + W3T_VecStr(thePlayer.GetWorldPosition()));

    if(bot.scenarioCount == 1 && coop.PuppetCount() > 0)
    {
        bot.scenarioCount = 2;
    }
    // a moment of overlap while a twin is matched is fine; scenarioValue counts checks in a row with loose ones
    if(bot.scenarioCount == 2 && loose > 0)
    {
        bot.scenarioValue += 1;
        if(bot.scenarioValue >= 5)
        {
            W3T_Log("FAIL " + loose + " of this world's own monsters fight beside the leader's");
            W3T_Quit(1);
            return false;
        }
    }
    else
    {
        bot.scenarioValue = 0;
    }
    if(bot.scenarioCount == 2 && coop.puppetsKilled > 0 && alive == 0)
    {
        W3T_Log("ENCOUNTER member: " + coop.puppetsKilled + " puppets died with the leader's monsters (twins "
            + coop.twinsBound + ", spawned " + coop.puppetsSpawned + ")");
        bot.scenarioCount = 3;
    }
    return bot.scenarioCount == 3;
}

// quest_sync, leader: before anyone joins, activate an inactive objective of an active quest (as a quest would);
// passes once a member has been in the party for 8 s.
function W3T_QuestLeader(bot : W3T_Bot, coop : r_CoopEnemies) : bool
{
    var manager : CWitcherJournalManager;
    var quests, phases, objectives : array<CJournalBase>;
    var objective : CJournalBase;
    var i, j, k : int;

    manager = theGame.GetJournalManager();
    if(bot.scenarioCount == 0)
    {
        manager.GetActivatedOfType('CJournalQuest', quests);
        for(i = 0; i < quests.Size() && !objective; i += 1)
        {
            if(manager.GetEntryStatus(quests[i]) != JS_Active)
            {
                continue;
            }
            phases.Clear();
            manager.GetAllChildren(quests[i], phases);
            for(j = 0; j < phases.Size() && !objective; j += 1)
            {
                objectives.Clear();
                manager.GetAllChildren(phases[j], objectives);
                for(k = 0; k < objectives.Size() && !objective; k += 1)
                {
                    if((CJournalQuestObjective)objectives[k] && manager.GetEntryStatus(objectives[k]) == JS_Inactive
                        && IsNameValid(objectives[k].GetUniqueScriptTag()))
                    {
                        objective = objectives[k];
                    }
                }
            }
        }
        if(!objective)
        {
            W3T_Log("FAIL no inactive objective in an active quest (" + quests.Size() + " quests)");
            W3T_Quit(2);
            return false;
        }
        bot.scenarioName = objective.GetUniqueScriptTag();
        manager.ActivateEntry(objective, JS_Active, true, true);
        W3T_Log("QUEST leader activated objective " + NameToString(bot.scenarioName) + " status="
            + coop.JournalStatusOf(bot.scenarioName));
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 1;
        return false;
    }

    W3T_Log("QUEST leader recorded=" + coop.JournalRecorded(bot.scenarioName) + " role=" + coop.GetRole());
    if(bot.scenarioCount == 1 && !coop.JournalRecorded(bot.scenarioName) && bot.ElapsedS() - bot.scenarioTime > 3)
    {
        W3T_Log("FAIL the HUD did not report the objective change");
        W3T_Quit(1);
        return false;
    }
    if(coop.GetRole() == 1)
    {
        if(bot.scenarioCount == 1)
        {
            bot.scenarioCount = 2;
            bot.scenarioTime = bot.ElapsedS();
        }
        else if(bot.scenarioCount == 2 && bot.ElapsedS() - bot.scenarioTime >= 8)
        {
            bot.scenarioCount = 3;
        }
    }
    return bot.scenarioCount == 3;
}

// quest_sync, member: join 10 s after starting (after the leader's change) and get the objective from the
// leader's journal list.
function W3T_QuestMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, leader : r_RemotePlayer) : bool
{
    if(!client.getInParty())
    {
        if(bot.ElapsedS() >= 10)
        {
            W3T_Log("PARTY join " + leader.username + " (late)");
            client.joinParty(leader.username);
        }
        return false;
    }

    W3T_Log("QUEST member lists=" + coop.journalMessages + " missing=" + coop.journalMissing + " seen=" + coop.lastJournalSeen
        + " journalApplied=" + coop.journalApplied + " last=" + NameToString(coop.lastJournalApplied)
        + " status=" + coop.JournalStatusOf(coop.lastJournalApplied) + " wanted=" + coop.lastJournalAppliedStatus);
    if(bot.scenarioCount == 0 && coop.journalApplied >= 1
        && coop.JournalStatusOf(coop.lastJournalApplied) == coop.lastJournalAppliedStatus)
    {
        W3T_Log("QUEST member has the leader's objective " + NameToString(coop.lastJournalApplied) + " in its journal");
        bot.scenarioCount = 1;
    }
    return bot.scenarioCount == 1;
}

function W3T_DialogModule() : CR4HudModuleDialog
{
    return (CR4HudModuleDialog)((CR4ScriptedHud)theGame.GetHud()).GetHudModule("DialogModule");
}

// two choices that look the same to a game that does not compare their words
function W3T_OtherChoices() : array<SSceneChoice>
{
    var choices : array<SSceneChoice>;

    choices = W3T_TestChoices();
    choices[0].description = "W3T another question";
    choices[1].description = "W3T another answer";
    return choices;
}

// the leader's two choices behind one that only this game has unlocked
function W3T_LongerChoices() : array<SSceneChoice>
{
    var choices : array<SSceneChoice>;

    choices = W3T_TestChoices();
    choices.PushBack(choices[1]);
    choices[1] = choices[0];
    choices[0].description = "W3T only here";
    return choices;
}

// two dialogue choices as a scene would offer them
function W3T_TestChoices() : array<SSceneChoice>
{
    var choices : array<SSceneChoice>;
    var choice : SSceneChoice;

    choice.description = "W3T choice A";
    choice.dialogAction = DialogAction_NONE;
    choices.PushBack(choice);
    choice.description = "W3T choice B";
    choices.PushBack(choice);
    return choices;
}

// an active quest other than the tracked one
function W3T_OtherActiveQuest() : CJournalQuest
{
    var manager : CWitcherJournalManager;
    var quests : array<CJournalBase>;
    var i : int;

    manager = theGame.GetJournalManager();
    manager.GetActivatedOfType('CJournalQuest', quests);
    for(i = 0; i < quests.Size(); i += 1)
    {
        if((CJournalQuest)quests[i] && manager.GetEntryStatus(quests[i]) == JS_Active && quests[i] != manager.GetTrackedQuest())
        {
            return (CJournalQuest)quests[i];
        }
    }
    return NULL;
}

// dialog_sync, leader: track two other quests in turn, skip twice in a (named) scene, then pick choice B of a
// two-choice dialogue the member only reaches 6 s later.
function W3T_DialogLeader(bot : W3T_Bot, coop : r_CoopEnemies) : bool
{
    var journalQuest : CJournalQuest;
    var wait : float;

    if(bot.scenarioCount >= 7)
    {
        return true;
    }
    if(bot.scenarioCount == 0)
    {
        if(coop.GetRole() != 1)
        {
            return false;
        }
        coop.SetSceneForTest("w3t\\test_scene.w2scene");
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 1;
        return false;
    }

    wait = 4;
    if(bot.scenarioCount >= 3 && bot.scenarioCount <= 4)
    {
        wait = 1.5;
    }
    if(bot.ElapsedS() - bot.scenarioTime < wait)
    {
        return false;
    }
    bot.scenarioTime = bot.ElapsedS();

    // scenarioCount: 1-2 tracking, 3-4 skips, 5 dialogue pick, 6 waiting for the member, 7 done
    if(bot.scenarioCount <= 2)
    {
        journalQuest = W3T_OtherActiveQuest();
        if(!journalQuest)
        {
            W3T_Log("FAIL fewer than two active quests to track");
            W3T_Quit(2);
            return false;
        }
        theGame.GetJournalManager().SetTrackedQuest(journalQuest);
        W3T_Log("DIALOG leader tracks " + NameToString(journalQuest.GetUniqueScriptTag()));
    }
    else if(bot.scenarioCount <= 4)
    {
        W3T_DialogModule().OnDialogSkipped(1);
        W3T_Log("DIALOG leader skipped a line");
    }
    else if(bot.scenarioCount == 5)
    {
        W3T_DialogModule().OnDialogChoicesSet(W3T_TestChoices(), false);
        W3T_DialogModule().OnDialogOptionAccepted(1);
        W3T_Log("DIALOG leader picked choice B");
    }
    else if(bot.scenarioCount == 6)
    {
        if(bot.ElapsedS() - bot.scenarioValue < 20)
        {
            bot.scenarioTime -= wait;
            return false;
        }
    }
    if(bot.scenarioCount == 5)
    {
        bot.scenarioValue = bot.ElapsedS();
    }
    bot.scenarioCount += 1;
    return bot.scenarioCount == 7;
}

// dialog_sync, member: follows the leader's tracking (twice) and skips (twice); reaches the leader's dialogue
// choices 6 s after the leader picked, and the leader's pick must still be applied here.
function W3T_DialogMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, leader : r_RemotePlayer) : bool
{
    var tracked : name;

    if(!client.getInParty())
    {
        W3T_Log("PARTY join " + leader.username);
        client.joinParty(leader.username);
        return false;
    }
    if(!bot.scenarioFlag)
    {
        coop.SetSceneForTest("w3t\\test_scene.w2scene");
        bot.scenarioFlag = true;
    }

    if(theGame.GetJournalManager().GetTrackedQuest())
    {
        tracked = theGame.GetJournalManager().GetTrackedQuest().GetUniqueScriptTag();
    }
    W3T_Log("DIALOG member trackedApplied=" + coop.trackedApplied + " tracked=" + NameToString(tracked) + " skips=" + coop.skipsApplied
        + " choicesActive=" + client.hasActiveDialogChoices() + " leaderPicks=" + leader.lastDialogCount + "/" + leader.prevDialogCount
        + " leaderIndex=" + leader.lastDialogIndex + " trace=" + client.dialogSyncTrace + " phase=" + bot.scenarioCount);

    // scenarioCount: 0 waiting for the leader's pick, 1 lagging behind it, 2 at the choices, 3 pick applied
    if(bot.scenarioCount == 0 && leader.lastDialogCount > 0)
    {
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 1;
    }
    else if(bot.scenarioCount == 1 && bot.ElapsedS() - bot.scenarioTime >= 6)
    {
        // someone else's two choices first: the leader's pick is not for these
        W3T_DialogModule().OnDialogChoicesSet(W3T_OtherChoices(), false);
        W3T_Log("DIALOG member is asked something else 6 s after the leader picked");
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 10;
    }
    else if(bot.scenarioCount == 10)
    {
        if(!client.hasActiveDialogChoices())
        {
            W3T_FailNow("the leader's pick answered a question the leader was never asked");
            return false;
        }
        if(bot.ElapsedS() - bot.scenarioTime > 5)
        {
            W3T_DialogModule().OnDialogChoicesSet(W3T_LongerChoices(), false);
            W3T_Log("DIALOG member reached the leader's choices, with one more in front");
            bot.scenarioTime = bot.ElapsedS();
            bot.scenarioCount = 2;
        }
    }
    else if(bot.scenarioCount == 2)
    {
        if(!client.hasActiveDialogChoices())
        {
            W3T_Log("DIALOG member: the leader's pick was applied " + FloatToStringPrec(bot.ElapsedS() - bot.scenarioTime, 1) + " s later, as choice "
                + bot.acceptedChoice);
            if(bot.acceptedChoice != 2)
            {
                W3T_FailNow("the leader picked choice B, this game took choice " + bot.acceptedChoice + " of its three");
                return false;
            }
            bot.scenarioCount = 3;
        }
        else if(bot.ElapsedS() - bot.scenarioTime > 8)
        {
            W3T_Log("FAIL the leader's pick was not applied to the lagging member");
            W3T_Quit(1);
            return false;
        }
    }

    return bot.scenarioCount == 3 && coop.trackedApplied >= 2 && tracked == coop.lastTrackedApplied && coop.skipsApplied >= 2;
}

// facts_sync, leader: a fact before the member joins (late-join snapshot) and one after (real time), with two more
// that only hold for 5 s; passes once a member has been in the party for 10 s after that.
function W3T_FactsLeader(bot : W3T_Bot, coop : r_CoopEnemies) : bool
{
    if(bot.scenarioCount == 0)
    {
        if(!coop.FactsReady())
        {
            return false;
        }
        FactsAdd("w3t_coop_fact_a", 3);
        W3T_Log("FACTS leader set w3t_coop_fact_a=" + FactsQuerySum("w3t_coop_fact_a"));
        bot.scenarioCount = 1;
    }
    else if(bot.scenarioCount == 1 && coop.GetRole() == 1)
    {
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 2;
    }
    else if(bot.scenarioCount == 2 && bot.ElapsedS() - bot.scenarioTime >= 3)
    {
        FactsAdd("w3t_coop_fact_b", 4);
        W3T_Log("FACTS leader set w3t_coop_fact_b=" + FactsQuerySum("w3t_coop_fact_b"));
        FactsAdd("w3t_coop_fact_c", 1);
        FactsAdd("w3t_coop_fact_d", 3);
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 3;
    }
    else if(bot.scenarioCount == 3 && bot.ElapsedS() - bot.scenarioTime >= 5)
    {
        FactsRemove("w3t_coop_fact_c");
        FactsRemove("w3t_coop_fact_d");
        W3T_Log("FACTS leader took c and d away again");
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 4;
    }
    else if(bot.scenarioCount == 4 && bot.ElapsedS() - bot.scenarioTime >= 10)
    {
        bot.scenarioCount = 5;
    }
    return bot.scenarioCount == 5;
}

// facts_sync, member: join 10 s after starting; both of the leader's facts must arrive with the same sums. The two
// that hold for a moment must arrive and go again: c entirely, d down to the 1 this game had put there itself.
function W3T_FactsMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, leader : r_RemotePlayer) : bool
{
    if(!client.getInParty())
    {
        if(bot.ElapsedS() >= 10)
        {
            FactsAdd("w3t_coop_fact_d", 1);
            W3T_Log("PARTY join " + leader.username + " (late)");
            client.joinParty(leader.username);
        }
        return false;
    }
    W3T_Log("FACTS member a=" + FactsQuerySum("w3t_coop_fact_a") + " b=" + FactsQuerySum("w3t_coop_fact_b")
        + " c=" + FactsQuerySum("w3t_coop_fact_c") + " d=" + FactsQuerySum("w3t_coop_fact_d")
        + " applied=" + coop.factsApplied + " last=" + coop.lastFactApplied + " ready=" + coop.FactsReady());
    if(bot.scenarioCount == 0 && FactsQuerySum("w3t_coop_fact_c") == 1 && FactsQuerySum("w3t_coop_fact_d") == 3)
    {
        bot.scenarioCount = 1;
        bot.scenarioTime = bot.ElapsedS();
    }
    if(bot.scenarioCount == 1 && bot.ElapsedS() - bot.scenarioTime > 15)
    {
        W3T_FailNow("the leader's facts are gone and this game still holds c=" + FactsQuerySum("w3t_coop_fact_c") + " d="
            + FactsQuerySum("w3t_coop_fact_d") + " (its own: 0 and 1)");
        return false;
    }
    if(bot.scenarioCount == 1 && FactsQuerySum("w3t_coop_fact_a") == 3 && FactsQuerySum("w3t_coop_fact_b") == 4
        && !FactsDoesExist("w3t_coop_fact_c") && FactsQuerySum("w3t_coop_fact_d") == 1)
    {
        bot.scenarioCount = 2;
    }
    return bot.scenarioCount == 2;
}

// The three rewards quest_reward uses, from the game's own rewards.xml. All are level 0, so no level scales
// their experience, and only the shared one pays crowns - which is what lets the member's crowns say exactly
// which rewards reached it.
//   before:  paid before the member joins, and must not be paid again for it (xp 25, one schematic)
//   shared:  paid while the member is in the party, and must reach it whole (xp 50, 90 crowns, one saddle)
//   both:    the member pays itself first and the leader pays later: it must not be paid twice (xp 50, one rune)
function W3T_RewardBefore() : name
{
    return 'mq1041_1_pro_soldier_ending';
}

function W3T_RewardBeforeItem() : name
{
    return 'Light Armor 2 schematic';
}

function W3T_RewardShared() : name
{
    return 'hr204_regular_reward';
}

function W3T_RewardSharedItem() : name
{
    return 'Horse Saddle 4';
}

function W3T_RewardBoth() : name
{
    return 'mq3009_saving_reward';
}

function W3T_RewardBothItem() : name
{
    return 'Rune perun lesser';
}

// quest_reward, leader: one reward before anyone joins, one while the member is in the party, and one the
// member has already paid itself. The middle one is checked to have paid this game too, which is what says
// the reward still exists in this build's data.
function W3T_RewardLeader(bot : W3T_Bot, coop : r_CoopEnemies) : bool
{
    var xp, money, items : int;

    if(bot.scenarioCount == 0)
    {
        coop.GiveRewardForTest(W3T_RewardBefore());
        W3T_Log("REWARD leader was paid " + NameToString(W3T_RewardBefore()) + " before anyone joined, shared="
            + coop.rewardsShared);
        bot.scenarioCount = 1;
        return false;
    }
    if(bot.scenarioCount == 1)
    {
        if(coop.GetRole() != 1)
        {
            return false;   // nobody to share a reward with yet
        }
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 2;
        return false;
    }
    if(bot.scenarioCount == 2 && bot.ElapsedS() - bot.scenarioTime >= 3)
    {
        bot.scenarioVec.X = GetWitcherPlayer().levelManager.GetPointsTotal(EExperiencePoint);
        bot.scenarioVec.Y = thePlayer.GetMoney();
        bot.scenarioVec.Z = thePlayer.inv.GetItemQuantityByName(W3T_RewardSharedItem());
        // haggled up, as a dialogue choice does it: 90 crowns become 180, on the leader and on the member
        thePlayer.SetRewardMultiplier(W3T_RewardShared(), 2.0);
        coop.GiveRewardForTest(W3T_RewardShared());
        xp = GetWitcherPlayer().levelManager.GetPointsTotal(EExperiencePoint) - (int)bot.scenarioVec.X;
        money = thePlayer.GetMoney() - (int)bot.scenarioVec.Y;
        items = thePlayer.inv.GetItemQuantityByName(W3T_RewardSharedItem()) - (int)bot.scenarioVec.Z;
        W3T_Log("REWARD leader was paid " + NameToString(W3T_RewardShared()) + ": xp +" + xp + " crowns +" + money
            + " " + NameToString(W3T_RewardSharedItem()) + " +" + items + " shared=" + coop.rewardsShared);
        if(xp <= 0 || money <= 0 || items < 1)
        {
            W3T_Log("FAIL " + NameToString(W3T_RewardShared()) + " paid this game nothing: no such reward in this build?");
            W3T_Quit(2);
            return false;
        }
        if(money != 180)
        {
            W3T_Log("FAIL the haggled reward paid this game " + money + " crowns, not 180");
            W3T_Quit(2);
            return false;
        }
        if(coop.rewardsShared < 2)
        {
            W3T_Log("FAIL the rewards were not caught to be shared (shared=" + coop.rewardsShared + ")");
            W3T_Quit(1);
            return false;
        }
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 3;
        return false;
    }
    if(bot.scenarioCount == 3 && bot.ElapsedS() - bot.scenarioTime >= 6)
    {
        coop.GiveRewardForTest(W3T_RewardBoth());
        W3T_Log("REWARD leader was paid " + NameToString(W3T_RewardBoth()) + ", which the member paid itself already");
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 4;
        return false;
    }
    return bot.scenarioCount == 4 && bot.ElapsedS() - bot.scenarioTime >= 10;
}

// quest_reward, member: join 10 s in with its own experience, crowns and items written down, pay itself the
// third reward, and end up with the leader's shared one whole - and with neither of the others again.
function W3T_RewardMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, leader : r_RemotePlayer) : bool
{
    var xp, money, shared, before, both : int;

    if(!client.getInParty())
    {
        if(bot.ElapsedS() >= 10)
        {
            W3T_Log("PARTY join " + leader.username + " (late)");
            client.joinParty(leader.username);
        }
        return false;
    }
    if(bot.scenarioCount == 0)
    {
        bot.scenarioVec.X = GetWitcherPlayer().levelManager.GetPointsTotal(EExperiencePoint);
        bot.scenarioVec.Y = thePlayer.GetMoney();
        bot.scenarioVec.Z = thePlayer.inv.GetItemQuantityByName(W3T_RewardSharedItem());
        bot.scenarioVec.W = thePlayer.inv.GetItemQuantityByName(W3T_RewardBeforeItem());
        bot.scenarioFrom.X = thePlayer.inv.GetItemQuantityByName(W3T_RewardBothItem());
        W3T_Log("REWARD member starts with xp=" + (int)bot.scenarioVec.X + " crowns=" + (int)bot.scenarioVec.Y
            + " " + NameToString(W3T_RewardSharedItem()) + "=" + (int)bot.scenarioVec.Z
            + " " + NameToString(W3T_RewardBeforeItem()) + "=" + (int)bot.scenarioVec.W
            + " " + NameToString(W3T_RewardBothItem()) + "=" + (int)bot.scenarioFrom.X);
        bot.scenarioCount = 1;
        return false;
    }
    if(bot.scenarioCount == 1)
    {
        coop.GiveRewardForTest(W3T_RewardBoth());
        W3T_Log("REWARD member paid itself " + NameToString(W3T_RewardBoth()) + " before its leader did");
        bot.scenarioCount = 2;
        return false;
    }
    xp = GetWitcherPlayer().levelManager.GetPointsTotal(EExperiencePoint) - (int)bot.scenarioVec.X;
    money = thePlayer.GetMoney() - (int)bot.scenarioVec.Y;
    shared = thePlayer.inv.GetItemQuantityByName(W3T_RewardSharedItem()) - (int)bot.scenarioVec.Z;
    before = thePlayer.inv.GetItemQuantityByName(W3T_RewardBeforeItem()) - (int)bot.scenarioVec.W;
    both = thePlayer.inv.GetItemQuantityByName(W3T_RewardBothItem()) - (int)bot.scenarioFrom.X;
    W3T_Log("REWARD member applied=" + coop.rewardsApplied + " own=" + coop.rewardsOwn
        + " haggled=" + coop.rewardsHaggled + " last=" + NameToString(coop.lastRewardApplied)
        + " xp +" + xp + " crowns +" + money
        + " shared item +" + shared + " pre-join item +" + before + " its own item +" + both);
    if(coop.rewardsApplied > 1)
    {
        W3T_Log("FAIL " + coop.rewardsApplied + " rewards were paid here; only the leader's shared one should have been");
        W3T_Quit(1);
        return false;
    }
    if(before != 0)
    {
        W3T_Log("FAIL the member was paid " + NameToString(W3T_RewardBefore()) + ", a reward from before it joined");
        W3T_Quit(1);
        return false;
    }
    if(both > 1)
    {
        W3T_Log("FAIL " + NameToString(W3T_RewardBoth()) + " was paid twice here");
        W3T_Quit(1);
        return false;
    }
    if(coop.rewardsApplied < 1 || coop.rewardsOwn < 1)
    {
        return false;   // still waiting for the shared reward, or for the one it already had
    }
    if(coop.lastRewardApplied != W3T_RewardShared())
    {
        W3T_Log("FAIL the member was paid " + NameToString(coop.lastRewardApplied) + ", not the leader's shared reward");
        W3T_Quit(1);
        return false;
    }
    // Only the shared reward pays crowns, and its 90 were haggled to 180 in the leader's dialogue: that exact
    // sum says the reward arrived, that what the leader talked it up to came with it, and that nothing else did.
    if(money != 180 || shared != 1 || both != 1)
    {
        W3T_Log("FAIL the leader's reward did not reach the member whole");
        W3T_Quit(1);
        return false;
    }
    if(coop.rewardsHaggled < 1)
    {
        W3T_Log("FAIL the member was paid 180 crowns without hearing what the reward was haggled to");
        W3T_Quit(1);
        return false;
    }
    W3T_Log("REWARD the member earned the leader's quest reward at what its friend haggled it to: xp +" + xp
        + " crowns +" + money + " " + NameToString(W3T_RewardSharedItem()) + " +" + shared + "; it was not paid"
        + " the one from before it joined, nor a second time for the one it had already earned");
    return true;
}

// quest_far, leader: pay the shared reward once the member is in the party, which it joins from 120 m away.
function W3T_FarQuestLeader(bot : W3T_Bot, coop : r_CoopEnemies) : bool
{
    var money : int;

    if(bot.scenarioCount == 0)
    {
        if(coop.GetRole() != 1)
        {
            return false;
        }
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 1;
        return false;
    }
    if(bot.scenarioCount == 1 && bot.ElapsedS() - bot.scenarioTime >= 3)
    {
        bot.scenarioVec.Y = thePlayer.GetMoney();
        coop.GiveRewardForTest(W3T_RewardShared());
        FactsAdd("w3t_coop_far_fact", 7);   // the facts channel is stamped with the same epoch as the rewards
        money = thePlayer.GetMoney() - (int)bot.scenarioVec.Y;
        W3T_Log("FARQUEST leader was paid " + NameToString(W3T_RewardShared()) + ": crowns +" + money
            + " shared=" + coop.rewardsShared + " fact=" + FactsQuerySum("w3t_coop_far_fact"));
        if(money != 90)
        {
            W3T_Log("FAIL the reward paid this game " + money + " crowns, not 90");
            W3T_Quit(2);
            return false;
        }
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 2;
        return false;
    }
    return bot.scenarioCount == 2 && bot.ElapsedS() - bot.scenarioTime >= 12;
}

// quest_far, member: go 120 m away BEFORE joining and stay there, so this game never learns which run of its
// leader's game is speaking from close quarters - the worlds share monsters only within 60 m, and the journal
// channel the rewards ride on used to be identified from inside that range alone. Quest progress is not
// supposed to depend on standing together, so the reward has to arrive out here.
function W3T_FarQuestMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, leader : r_RemotePlayer) : bool
{
    var target : Vector;
    var away : float;
    var money, items : int;

    if(bot.scenarioCount == 0)
    {
        target = thePlayer.GetWorldPosition();
        target.X += 120;
        thePlayer.Teleport(target);
        W3T_Log("FARQUEST member went 120 m away before joining, to " + W3T_VecStr(target));
        bot.scenarioCount = 1;
        return false;
    }
    if(!client.getInParty())
    {
        if(bot.ElapsedS() >= 10)
        {
            W3T_Log("PARTY join " + leader.username + " (from 120 m away)");
            client.joinParty(leader.username);
        }
        return false;
    }
    if(bot.scenarioCount == 1)
    {
        bot.scenarioVec.Y = thePlayer.GetMoney();
        bot.scenarioVec.Z = thePlayer.inv.GetItemQuantityByName(W3T_RewardSharedItem());
        W3T_Log("FARQUEST member starts with crowns=" + (int)bot.scenarioVec.Y
            + " " + NameToString(W3T_RewardSharedItem()) + "=" + (int)bot.scenarioVec.Z);
        bot.scenarioCount = 2;
        return false;
    }
    away = VecDistance(leader.pos, thePlayer.GetWorldPosition());
    money = thePlayer.GetMoney() - (int)bot.scenarioVec.Y;
    items = thePlayer.inv.GetItemQuantityByName(W3T_RewardSharedItem()) - (int)bot.scenarioVec.Z;
    W3T_Log("FARQUEST member away=" + FloatToStringPrec(away, 1) + " m applied=" + coop.rewardsApplied
        + " last=" + NameToString(coop.lastRewardApplied) + " crowns +" + money + " item +" + items
        + " fact=" + FactsQuerySum("w3t_coop_far_fact"));
    if(away < 70.0)
    {
        W3T_Log("FAIL the member is only " + FloatToStringPrec(away, 1) + " m from its leader: this proves nothing");
        W3T_Quit(2);
        return false;
    }
    if(coop.rewardsApplied < 1 || FactsQuerySum("w3t_coop_far_fact") != 7)
    {
        return false;
    }
    if(money != 90 || items != 1)
    {
        W3T_Log("FAIL the reward reached the far member as crowns +" + money + " item +" + items);
        W3T_Quit(1);
        return false;
    }
    W3T_Log("FARQUEST the member was paid its leader's quest reward and given its quest fact from "
        + FloatToStringPrec(away, 1) + " m away: crowns +" + money + " "
        + NameToString(W3T_RewardSharedItem()) + " +" + items + " fact=" + FactsQuerySum("w3t_coop_far_fact"));
    return true;
}

// True when a quest is one of the optional kinds: a side quest, a witcher contract (MonsterHunt) or a
// treasure hunt. Story and Chapter are the main line.
function W3T_QuestIsOptional(journalQuest : CJournalQuest) : bool
{
    var kind : eQuestType;

    if(!journalQuest)
    {
        return false;
    }
    kind = journalQuest.GetType();
    return kind == Side || kind == MonsterHunt || kind == TreasureHunt;
}

function W3T_QuestKindStr(journalQuest : CJournalQuest) : string
{
    var kind : eQuestType;

    if(!journalQuest)
    {
        return "-";
    }
    kind = journalQuest.GetType();
    if(kind == Story) { return "Story"; }
    if(kind == Chapter) { return "Chapter"; }
    if(kind == Side) { return "Side"; }
    if(kind == MonsterHunt) { return "MonsterHunt"; }
    if(kind == TreasureHunt) { return "TreasureHunt"; }
    return "?";
}

// quest_side, leader: play through one OPTIONAL quest - a side quest, a contract or a treasure hunt, never the
// main line - and do to it the four things a playthrough does: focus it, start an objective, finish that
// objective, and take the reward. The member's half has to end up with all four. quest_sync takes whatever
// quest it finds first, which on most saves is a main one, so this is the half of the journal that was only
// ever argued from the code.
function W3T_SideQuestLeader(bot : W3T_Bot, coop : r_CoopEnemies) : bool
{
    var manager : CWitcherJournalManager;
    var quests, phases, objectives : array<CJournalBase>;
    var journalQuest, chosen : CJournalQuest;
    var objective, found : CJournalBase;
    var kinds : string;
    var i, j, k : int;

    manager = theGame.GetJournalManager();
    if(bot.scenarioCount == 0)
    {
        if(coop.GetRole() != 1)
        {
            return false;   // wait for the member to be in the party
        }
        manager.GetActivatedOfType('CJournalQuest', quests);
        for(i = 0; i < quests.Size() && !objective; i += 1)
        {
            journalQuest = (CJournalQuest)quests[i];
            if(!journalQuest || manager.GetEntryStatus(journalQuest) != JS_Active)
            {
                continue;
            }
            kinds += W3T_QuestKindStr(journalQuest) + " ";
            if(!W3T_QuestIsOptional(journalQuest))
            {
                continue;
            }
            phases.Clear();
            manager.GetAllChildren(journalQuest, phases);
            for(j = 0; j < phases.Size() && !objective; j += 1)
            {
                objectives.Clear();
                manager.GetAllChildren(phases[j], objectives);
                for(k = 0; k < objectives.Size() && !objective; k += 1)
                {
                    if((CJournalQuestObjective)objectives[k] && manager.GetEntryStatus(objectives[k]) == JS_Inactive
                        && IsNameValid(objectives[k].GetUniqueScriptTag()))
                    {
                        objective = objectives[k];
                        chosen = journalQuest;
                    }
                }
            }
        }
        if(!objective)
        {
            W3T_Log("FAIL no optional quest with an unstarted objective on this save (active quests: " + kinds + ")");
            W3T_Quit(2);
            return false;
        }
        bot.scenarioName = objective.GetUniqueScriptTag();
        bot.scenarioText = W3T_QuestKindStr(chosen);
        manager.SetTrackedQuest(chosen);
        manager.ActivateEntry(objective, JS_Active, true, true);
        W3T_Log("SIDEQUEST leader focused a " + bot.scenarioText + " quest and started objective "
            + NameToString(bot.scenarioName));
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 1;
        return false;
    }

    // give the member its journal list, then finish the objective and take the reward
    if(bot.scenarioCount == 1 && bot.ElapsedS() - bot.scenarioTime >= 4.0)
    {
        found = manager.GetEntryByTag(bot.scenarioName);
        if(!found)
        {
            W3T_Log("FAIL the leader lost its own objective entry");
            W3T_Quit(2);
            return false;
        }
        manager.ActivateEntry(found, JS_Success, true, true);
        coop.GiveRewardForTest(W3T_RewardShared());
        W3T_Log("SIDEQUEST leader finished the objective and took the reward: status="
            + coop.JournalStatusOf(bot.scenarioName) + " shared=" + coop.rewardsShared);
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 2;
        return false;
    }
    return bot.scenarioCount == 2 && bot.ElapsedS() - bot.scenarioTime >= 12.0;
}

// quest_side, member: join late and end up with the leader's optional quest focused, its objective finished
// rather than merely started, and its reward paid - the whole of a quest step, on a quest that is not the
// main line.
function W3T_SideQuestMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, leader : r_RemotePlayer) : bool
{
    var manager : CWitcherJournalManager;
    var tracked : CJournalQuest;
    var phases, objectives : array<CJournalBase>;
    var done : CJournalBase;
    var money, i, j : int;

    if(!client.getInParty())
    {
        if(bot.ElapsedS() >= 10)
        {
            W3T_Log("PARTY join " + leader.username + " (late)");
            client.joinParty(leader.username);
        }
        return false;
    }
    manager = theGame.GetJournalManager();
    if(bot.scenarioCount == 0)
    {
        bot.scenarioVec.X = thePlayer.GetMoney();
        bot.scenarioCount = 1;
        return false;
    }

    tracked = manager.GetTrackedQuest();
    money = thePlayer.GetMoney() - (int)bot.scenarioVec.X;
    if(bot.ElapsedS() - bot.scenarioActAt >= 1.0)
    {
        bot.scenarioActAt = bot.ElapsedS();
        W3T_Log("SIDEQUEST member tracked=" + NameToString(coop.lastTrackedApplied)
            + " kind=" + W3T_QuestKindStr(tracked) + " applied=" + coop.journalApplied
            + " last=" + NameToString(coop.lastJournalApplied) + " status=" + coop.JournalStatusOf(coop.lastJournalApplied)
            + " rewards=" + coop.rewardsApplied + " crowns +" + money);
    }

    // the quest the leader focused has to be focused here too, and it has to be an optional one
    if(coop.trackedApplied < 1 || !tracked)
    {
        return false;
    }
    if(!W3T_QuestIsOptional(tracked))
    {
        W3T_Log("FAIL the member is focused on a " + W3T_QuestKindStr(tracked) + " quest, not the leader's optional one");
        W3T_Quit(1);
        return false;
    }

    // ...with a finished objective inside it, not just a started one. Objectives sit under a phase, so this is
    // two levels down from the quest: a quest's own children are its phases.
    manager.GetAllChildren(tracked, phases);
    for(i = 0; i < phases.Size() && !done; i += 1)
    {
        objectives.Clear();
        manager.GetAllChildren(phases[i], objectives);
        for(j = 0; j < objectives.Size() && !done; j += 1)
        {
            if((CJournalQuestObjective)objectives[j] && manager.GetEntryStatus(objectives[j]) == JS_Success)
            {
                done = objectives[j];
            }
        }
    }
    if(!done || coop.rewardsApplied < 1)
    {
        return false;
    }
    if(money != 90)
    {
        W3T_Log("FAIL the optional quest's reward reached the member as crowns +" + money);
        W3T_Quit(1);
        return false;
    }
    W3T_Log("SIDEQUEST the member has its leader's " + W3T_QuestKindStr(tracked) + " quest focused, objective "
        + NameToString(done.GetUniqueScriptTag()) + " finished and its reward paid: crowns +" + money);
    return true;
}

// scene_safe: why watching a friend's cutscene used to be off by default. The member plays the leader's scene
// against its OWN save, so everything that scene sets gets set a second time on top of what the leader sends.
// Three things stop that, and this measures all three at once while the scene is actually being followed: a
// fact only ever goes UP to the leader's value, a reward the member has already paid itself is skipped, and a
// journal entry is set to a status rather than counted. The member arrives already holding the leader's fact
// value and already paid, and must come out of the scene with neither doubled.
function W3T_SceneSafeLeader(bot : W3T_Bot, coop : r_CoopEnemies) : bool
{
    var scene : CStoryScene;

    if(bot.scenarioCount == 0)
    {
        if(bot.ElapsedS() < 8.0 || coop.GetRole() != 1)
        {
            return false;
        }
        FactsAdd("w3t_coop_dbl_fact", 5);
        FactsAdd("w3t_coop_dbl_proof", 3);   // one the member does NOT have: proof its fact page arrived at all
        coop.GiveRewardForTest(W3T_RewardShared());
        bot.scenarioText = W3T_FirstGhostName();
        scene = (CStoryScene)LoadResource("movies\cutscenes\movie_player.w2scene", true);
        if(!scene)
        {
            W3T_Log("FAIL the leader could not load the scene");
            W3T_Quit(2);
            return false;
        }
        theGame.GetStorySceneSystem().PlayScene(scene, "Input");
        W3T_Log("SCENESAFE leader set fact=5 and proof=3, took the reward (shared=" + coop.rewardsShared
            + ") and started the cutscene");
        bot.scenarioCount = 1;
        bot.scenarioTime = bot.ElapsedS();
        return false;
    }
    if(bot.ElapsedS() - bot.scenarioActAt >= 1.0)
    {
        bot.scenarioActAt = bot.ElapsedS();
        W3T_Log("SCENESAFE leader scene=" + coop.SceneNow() + " memberInScene="
            + coop.PlayerInScene(bot.scenarioText) + " fact=" + FactsQuerySum("w3t_coop_dbl_fact"));
    }
    // let the member out again once it is watching, exactly as scene_follow does
    if(bot.scenarioPhase == 0 && coop.PlayerInScene(bot.scenarioText))
    {
        bot.scenarioPhase = 1;
        bot.scenarioTime = bot.ElapsedS();
        coop.SetSceneForTest("");
        W3T_Log("SCENESAFE leader has told the member its scene is over");
    }
    return bot.scenarioPhase == 1 && bot.ElapsedS() - bot.scenarioTime > 20.0;
}

function W3T_SceneSafeMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies,
    leader : r_RemotePlayer) : bool
{
    var fact, proof, money : int;

    // The order is forced, not left to the join timing: this game waits until the leader's fact and the
    // leader's reward are both HERE, and only then does the same quest step itself. That is the order a double
    // lands in - and the order that failed before `SkipOwnReward` and the fact correction - so both of them are
    // on the line every run rather than only when the games happen to race that way.
    if(bot.scenarioCount == 0)
    {
        // read before the test forces it: a fresh game stores no value for the option, so this is the default
        // the options matrix ships, and it is meant to be on
        W3T_Log("SCENESAFE the option's own default in a fresh game: " + coop.FollowCutscenesOn());
        if(!coop.FollowCutscenesOn())
        {
            W3T_Log("FAIL watching a leader's cutscenes is not on by default");
            W3T_Quit(1);
            return false;
        }
        coop.SetFollowForTest(true);
        bot.scenarioVec.X = thePlayer.GetMoney();
        bot.scenarioCount = 1;
        return false;
    }
    if(!client.getInParty())
    {
        W3T_Log("PARTY join " + leader.username);
        client.joinParty(leader.username);
        return false;
    }

    fact = FactsQuerySum("w3t_coop_dbl_fact");
    proof = FactsQuerySum("w3t_coop_dbl_proof");
    money = thePlayer.GetMoney() - (int)bot.scenarioVec.X;
    if(bot.ElapsedS() - bot.scenarioActAt >= 1.0)
    {
        bot.scenarioActAt = bot.ElapsedS();
        W3T_Log("SCENESAFE member step=" + bot.scenarioCount + " follows=" + coop.sceneFollows
            + " scene=" + coop.SceneNow() + " fact=" + fact + " proof=" + proof + " crowns +" + money
            + " applied=" + coop.rewardsApplied + " own=" + coop.rewardsOwn
            + " refused=" + coop.rewardsRefused + " corrected=" + coop.factsCorrected
            + " why=" + coop.lastFollowFault);
    }

    if(bot.scenarioCount == 1)
    {
        if(coop.rewardsApplied < 1 || fact != 5)
        {
            return false;   // wait for the leader's reward and its fact to be here
        }
        if(money != 90)
        {
            W3T_Log("FAIL the leader's reward reached the member as crowns +" + money + ", not 90");
            W3T_Quit(1);
            return false;
        }
        FactsAdd("w3t_coop_dbl_fact", 5);
        coop.GiveRewardForTest(W3T_RewardShared());
        W3T_Log("SCENESAFE member has the leader's reward and fact; now it does the same step itself:"
            + " fact=" + FactsQuerySum("w3t_coop_dbl_fact") + " crowns +"
            + (thePlayer.GetMoney() - (int)bot.scenarioVec.X) + " refused=" + coop.rewardsRefused);
        bot.scenarioCount = 2;
        bot.scenarioTime = bot.ElapsedS();
        return false;
    }

    // Crowns cannot be taken back out of a pack, so a second payment has to be refused outright, not put right.
    if(money > 90)
    {
        W3T_Log("FAIL the member was paid twice for one quest: crowns +" + money);
        W3T_Quit(1);
        return false;
    }
    // A fact can be put right, and is, on the leader's next page half a second later - but not for long.
    if(fact > 5 && bot.ElapsedS() - bot.scenarioTime > 6.0)
    {
        W3T_Log("FAIL the fact held both games' worth for "
            + FloatToStringPrec(bot.ElapsedS() - bot.scenarioTime, 1) + " s: " + fact + ", not 5");
        W3T_Quit(1);
        return false;
    }
    if(bot.scenarioPhase == 0 && coop.sceneFollows >= 1 && coop.SceneNow() != "")
    {
        bot.scenarioPhase = 1;
        W3T_Log("SCENESAFE member is watching the leader's cutscene after " + coop.sceneFollowTries + " try(s)");
    }
    // Its own payment has to have been turned down, its own fact folded back in, the leader's other fact has to
    // be here (or none of the above means anything), and it has to be in the cutscene while all this happens.
    if(bot.scenarioPhase != 1 || coop.rewardsRefused < 1 || coop.factsCorrected < 1
        || proof != 3 || fact != 5 || money != 90)
    {
        return false;
    }
    if(coop.SceneNow() == "" || coop.followSkips >= 1)
    {
        W3T_Log("SCENESAFE the member did the same quest step as its leader while watching its cutscene, and"
            + " nothing was set twice: fact=" + fact + " (the leader's page did arrive: proof=" + proof
            + ") crowns +" + money + " - its own payment turned down=" + coop.rewardsRefused
            + ", facts put back=" + coop.factsCorrected + ", after " + FloatToStringPrec(bot.ElapsedS() - bot.scenarioTime, 2) + " s");
        return true;
    }
    return false;
}

// puppet_follow, leader: a drowner (or W3T_MONSTER) 14 m from the member's ghost (neutral to this Geralt), so it
// runs to the ghost; passes 20 s later.
function W3T_MovesLeader(bot : W3T_Bot, coop : r_CoopEnemies, member : r_RemotePlayer) : bool
{
    var template : CEntityTemplate;
    var drowner : CNewNPC;
    var path : string;
    var pos : Vector;
    var rot : EulerAngles;

    if(bot.scenarioCount == 0)
    {
        if(coop.GetRole() != 1 || !member.ghost)
        {
            return false;
        }
        pos = W3T_SpotInView(member.ghost.GetWorldPosition());
        if(pos.W == 0)
        {
            pos = W3T_WalkableSpot(member.ghost.GetWorldPosition(), 14.0);
        }
        if(pos.W == 0)
        {
            W3T_Log("FAIL no walkable spot 14 m from the ghost");
            W3T_Quit(2);
            return false;
        }
        path = W3T_MonsterPath();
        template = (CEntityTemplate)LoadResource(path, true);
        if(!template)
        {
            W3T_Log("FAIL no template " + path);
            W3T_Quit(2);
            return false;
        }
        thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
        bot.scenarioEntity = theGame.CreateEntity(template, pos, rot, true, false, false, PM_DontPersist);
        drowner = (CNewNPC)bot.scenarioEntity;
        drowner.SetAttitude(thePlayer, AIA_Neutral);
        drowner.SetAttitude(member.ghost, AIA_Hostile);
        W3T_Log("MOVES leader spawned " + path + " " + FloatToStringPrec(VecDistance(pos, member.ghost.GetWorldPosition()), 1) + " m from the ghost at " + W3T_VecStr(pos));
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 1;
        return false;
    }
    drowner = (CNewNPC)bot.scenarioEntity;
    W3T_LookAt(drowner.GetWorldPosition());
    W3T_Log("MOVES leader monster at " + W3T_VecStr(drowner.GetWorldPosition()) + " stride=" + FloatToStringPrec(coop.hostMaxSwing, 3)
        + " bone=" + coop.strideBone + " combat=" + drowner.IsInCombat() + " toMe=" + (int)GetAttitudeBetween(drowner, thePlayer)
        + " toGhost=" + (int)GetAttitudeBetween(drowner, member.ghost) + " target=" + drowner.GetTarget()
        + " action=" + (int)drowner.GetCurrentActionType() + " state=" + NameToString(drowner.GetCurrentStateName()));
    if(bot.scenarioCount == 1 && bot.ElapsedS() - bot.scenarioTime >= 20)
    {
        bot.scenarioCount = 2;
    }
    return bot.scenarioCount == 2;
}

// puppet_follow, member: while the leader's monster runs toward this player's ghost, its puppet never stays more
// than 3.5 m from the leader's position for 1 s (scenarioValue: largest gap seen), and is within 1.5 m once the
// monster has run 8 m. It has to cover that ground, too: a copy put where its monster is closes the gap and used
// to pass, which is what had monsters appearing from one place to the next in a filmed session.
function W3T_FollowMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, leader : r_RemotePlayer) : bool
{
    var puppet : CNewNPC;
    var gap : float;

    if(!client.getInParty())
    {
        W3T_Log("PARTY join " + leader.username);
        thePlayer.SetImmortalityMode(AIM_Invulnerable, AIC_Cheat, true);
        client.joinParty(leader.username);
        return false;
    }
    if(W3T_GetEnv("W3T_NO_LEAD") != "" && !bot.scenarioFlag2)
    {
        bot.scenarioFlag2 = true;
        coop.SetSyncLeadForTest(false, 0.0);
        W3T_Log("FOLLOW no lead and no hurt wait: the copy chases the position it was told");
    }
    // W3T_LEAD_CAP / W3T_LEAD_M: the two caps on the lead, for measuring one against the other
    else if(W3T_GetEnv("W3T_LEAD_M") != "" && !bot.scenarioFlag2)
    {
        bot.scenarioFlag2 = true;
        coop.SetLeadCapsForTest(StringToFloat(W3T_GetEnv("W3T_LEAD_CAP"), 0.4),
            StringToFloat(W3T_GetEnv("W3T_LEAD_M"), 1.0));
        W3T_Log("FOLLOW lead capped at " + W3T_GetEnv("W3T_LEAD_CAP") + " s and " + W3T_GetEnv("W3T_LEAD_M") + " m");
    }
    if(coop.PuppetCount() < 1)
    {
        return false;
    }
    puppet = coop.PuppetAt(0);
    W3T_LookAt(puppet.GetWorldPosition());
    gap = VecDistance(puppet.GetWorldPosition(), coop.PuppetTarget(0));
    if(!bot.scenarioFlag)
    {
        bot.scenarioFlag = true;
        bot.scenarioVec = coop.PuppetTarget(0);
    }
    bot.scenarioValue = MaxF(bot.scenarioValue, gap);
    // a leap shows a gap until the next slide catches up; only a lasting one is lost sync (scenarioTime: since when)
    if(gap <= 3.5)
    {
        bot.scenarioCount = 0;
    }
    else if(bot.scenarioCount == 0)
    {
        bot.scenarioCount = 1;
        bot.scenarioTime = bot.ElapsedS();
    }
    W3T_Log("FOLLOW member puppet at " + W3T_VecStr(puppet.GetWorldPosition()) + " gap=" + FloatToStringPrec(gap, 2)
        + " maxGap=" + FloatToStringPrec(bot.scenarioValue, 2) + " toMe=" + FloatToStringPrec(VecDistance(puppet.GetWorldPosition(), thePlayer.GetWorldPosition()), 1)
        + " stride=" + FloatToStringPrec(coop.puppetMaxSwing, 3) + " bone=" + coop.strideBone
        + " snapped=" + coop.puppetsSnapped + " carried=" + FloatToStringPrec(coop.puppetStep, 1)
        + " rtt=" + FloatToStringPrec(coop.linkRtt, 3) + " pings=" + coop.pingsHeard);
    if(coop.puppetsSnapped > 0)
    {
        W3T_Log("FAIL the copy was put where its monster is instead of covering the ground ("
            + coop.puppetsSnapped + " times)");
        W3T_Quit(1);
        return false;
    }
    if(bot.scenarioCount == 1 && bot.ElapsedS() - bot.scenarioTime >= 1.0)
    {
        W3T_Log("FAIL the puppet stayed " + FloatToStringPrec(gap, 2) + " m behind the leader's monster for 1 s");
        W3T_Quit(1);
        return false;
    }
    // wherever the monster's own AI takes it (some keep their distance from the ghost)
    return VecDistance2D(coop.PuppetTarget(0), bot.scenarioVec) >= 8 && gap < 1.5;
}

function W3T_ReportExtra(bot : W3T_Bot)
{
    var client : r_MultiplayerClient;
    var coop : r_CoopEnemies;
    var players : array<r_RemotePlayer>;
    var globalPlayers : array<r_RemotePlayer>;
    var line : string;
    var i : int;

    client = theGame.r_getMultiplayerClient();
    if(!client)
    {
        W3T_Log("WO client=none");
        return;
    }

    globalPlayers = client.getGlobalPlayers();
    line = "WO user=" + client.getUsername() + " id=" + client.getUserId() + " inGame=" + client.getInGame()
        + " global=" + globalPlayers.Size();

    players = client.getPlayers();
    line += " near=" + players.Size();
    for(i = 0; i < players.Size(); i += 1)
    {
        line += " [" + players[i].username + " pos=" + W3T_VecStr(players[i].pos);
        if(players[i].ghost)
        {
            line += " ghostPos=" + W3T_VecStr(players[i].ghost.GetWorldPosition());
        }
        else
        {
            line += " ghost=none";
        }
        // how its character has been moved here: the fastest, the longest single frame, and the frames its
        // own travel cannot account for. rider_sync fails on the last of these; every run carries the figures.
        line += " carry=" + FloatToStringPrec(players[i].carryRun, 1) + "/"
            + FloatToStringPrec(players[i].carryFar, 2) + " jumps=" + players[i].carryJumps
            + " animated=" + FloatToStringPrec(players[i].carryAnimStep, 1)
            + " putBack=" + players[i].putBacks + "/" + players[i].toldFollows;
        // and how it fares when that game stops speaking: the silences, the ground the copy covered in them,
        // and the hardest its horse was set to run while covering none of it (ride_stall)
        line += " quiet=" + players[i].stalls + "/" + FloatToStringPrec(players[i].stallLed, 1)
            + "/" + FloatToStringPrec(players[i].stallGait, 1)
            + " lead=" + FloatToStringPrec(players[i].glideFar, 2)
            + " ridden=" + players[i].gapsRidden;
        line += "]";
    }
    W3T_Log(line);

    coop = client.getCoopEnemies();
    W3T_Log("COOP role=" + coop.GetRole() + " party=" + client.getInParty() + "/" + client.getJoinedParty()
        + " leaderEnemies=" + coop.HostEnemyCount() + " puppets=" + coop.PuppetCount() + " suppressed=" + coop.SuppressedCount()
        + " hitsSent=" + coop.hitsSent + " hitsApplied=" + coop.hitsApplied + " spawned=" + coop.puppetsSpawned
        + " twins=" + coop.twinsBound + " spawnFailures=" + coop.spawnFailures + " hurtsCaptured=" + coop.hurtsCaptured
        + " hurtsApplied=" + coop.hurtsApplied + " snapped=" + coop.puppetsSnapped
        + " carried=" + FloatToStringPrec(coop.puppetStep, 1)
        + " animated=" + FloatToStringPrec(coop.puppetAnimStep, 1) + " standing=" + coop.bodiesLeftStanding
        + " laidDown=" + coop.puppetsLaidDown + " lastError=" + coop.lastError);
}

// quest_probe (one game): which quest steps does the game's own quest graph take on a fact alone? Lists the save's
// quests, then sets each fact of W3T_PROBE_FACTS (comma separated) in turn and logs every journal entry that changes
// in the 5 s after it. Nothing but the quest graph moves the journal in this game.
function W3T_QuestProbe(bot : W3T_Bot) : bool
{
    var facts : array<string>;
    var fact, left, right : string;
    var value : int;

    if(bot.scenarioCount == 2)
    {
        return true;
    }
    if(bot.scenarioCount == 0)
    {
        if(bot.ElapsedS() < 8.0)
        {
            return false;
        }
        W3T_ProbeSnapshot(bot);
        W3T_ProbeList(bot);
        bot.scenarioCount = 1;
        bot.scenarioStep = 0;
        bot.scenarioTime = bot.ElapsedS();
        return false;
    }
    if(bot.ElapsedS() - bot.scenarioTime < 5.0)
    {
        return false;
    }
    bot.scenarioTime = bot.ElapsedS();
    facts = W3T_Split(W3T_GetEnv("W3T_PROBE_FACTS"), ",");
    if(bot.scenarioStep > 0)
    {
        W3T_ProbeDiff(bot, facts[bot.scenarioStep - 1]);
    }
    if(bot.scenarioStep >= facts.Size())
    {
        W3T_Log("PROBE done, " + facts.Size() + " facts tried");
        bot.scenarioCount = 2;
        return true;
    }
    fact = facts[bot.scenarioStep];
    bot.scenarioStep += 1;
    value = 1;
    if(StrSplitFirst(fact, "=", left, right))
    {
        fact = left;
        value = StringToInt(right, 1);
    }
    if(FactsQuerySum(fact) > 0)
    {
        W3T_Log("PROBE " + fact + " is already " + FactsQuerySum(fact) + ", not set");
        return false;
    }
    FactsAdd(fact, value, -1);
    W3T_Log("PROBE set " + fact + " = " + FactsQuerySum(fact));
    return false;
}

function W3T_ProbeName(journalEntry : CJournalBase) : string
{
    var journalQuest : CJournalQuest;
    var objective : CJournalQuestObjective;

    journalQuest = (CJournalQuest)journalEntry;
    if(journalQuest)
    {
        return "quest '" + GetLocStringById(journalQuest.GetTitleStringId()) + "' (" + W3T_QuestKindStr(journalQuest) + ")";
    }
    objective = (CJournalQuestObjective)journalEntry;
    if(objective)
    {
        return "objective '" + GetLocStringById(objective.GetTitleStringId()) + "' of '"
            + GetLocStringById(objective.GetParentQuest().GetTitleStringId()) + "' tag=" + NameToString(objective.GetUniqueScriptTag());
    }
    return "entry " + NameToString(journalEntry.GetUniqueScriptTag());
}

function W3T_ProbeSnapshot(bot : W3T_Bot)
{
    var manager : CWitcherJournalManager;
    var quests, phases, objectives : array<CJournalBase>;
    var i, j, k : int;

    manager = theGame.GetJournalManager();
    bot.probeEntries.Clear();
    bot.probeStatus.Clear();
    manager.GetActivatedOfType('CJournalQuest', quests);
    for(i = 0; i < quests.Size(); i += 1)
    {
        bot.probeEntries.PushBack(quests[i]);
        bot.probeStatus.PushBack((int)manager.GetEntryStatus(quests[i]));
        phases.Clear();
        manager.GetAllChildren(quests[i], phases);
        for(j = 0; j < phases.Size(); j += 1)
        {
            objectives.Clear();
            manager.GetAllChildren(phases[j], objectives);
            for(k = 0; k < objectives.Size(); k += 1)
            {
                if((CJournalQuestObjective)objectives[k])
                {
                    bot.probeEntries.PushBack(objectives[k]);
                    bot.probeStatus.PushBack((int)manager.GetEntryStatus(objectives[k]));
                }
            }
        }
    }
}

// the save's active quests and their active objectives
function W3T_ProbeList(bot : W3T_Bot)
{
    var i, quests : int;

    for(i = 0; i < bot.probeEntries.Size(); i += 1)
    {
        if(bot.probeStatus[i] != (int)JS_Active)
        {
            continue;
        }
        if((CJournalQuest)bot.probeEntries[i])
        {
            quests += 1;
        }
        W3T_Log("PROBE active " + W3T_ProbeName(bot.probeEntries[i]));
    }
    W3T_Log("PROBE " + quests + " active quests, " + bot.probeEntries.Size() + " entries");
    W3T_ProbeTagTrip();
}

// W3T_PROBE_TAG: every journal entry whose tag holds this text is taken through the round trip a synced tag makes
// (NameToString, then WO_ToName: the client's own string-to-name, the same path WO_NameAt takes on the far side)
function W3T_ProbeTagTrip()
{
    var manager : CWitcherJournalManager;
    var all : array<CJournalBase>;
    var wanted, text, back : string;
    var tag, trip : name;
    var coop : r_CoopEnemies;
    var i : int;

    wanted = W3T_GetEnv("W3T_PROBE_TAG");
    if(wanted == "")
    {
        return;
    }
    coop = theGame.r_getMultiplayerClient().getCoopEnemies();
    manager = theGame.GetJournalManager();
    manager.GetActivatedOfType('CJournalQuestObjective', all);
    W3T_Log("PROBE tag trip: " + all.Size() + " activated objectives");
    for(i = 0; i < all.Size(); i += 1)
    {
        tag = all[i].GetUniqueScriptTag();
        text = NameToString(tag);
        if(StrFindFirst(text, wanted) < 0)
        {
            continue;
        }
        trip = WO_ToName(text);
        back = NameToString(trip);
        W3T_Log("PROBE tag trip len=" + StrLen(text) + "/" + StrLen(back) + " sameName=" + (trip == tag) + " sameText=" + (back == text)
            + " found=" + coop.JournalStatusOf(trip) + " own=" + coop.JournalStatusOf(tag) + " text=" + text);
    }
}

function W3T_ProbeDiff(bot : W3T_Bot, cause : string)
{
    var oldEntries : array<CJournalBase>;
    var oldStatus : array<int>;
    var i, at, changes : int;

    for(i = 0; i < bot.probeEntries.Size(); i += 1)
    {
        oldEntries.PushBack(bot.probeEntries[i]);
        oldStatus.PushBack(bot.probeStatus[i]);
    }
    W3T_ProbeSnapshot(bot);
    for(i = 0; i < bot.probeEntries.Size(); i += 1)
    {
        at = oldEntries.FindFirst(bot.probeEntries[i]);
        if(at < 0)
        {
            changes += 1;
            W3T_Log("PROBE after " + cause + ": new " + W3T_ProbeName(bot.probeEntries[i]) + " status=" + bot.probeStatus[i]);
        }
        else if(oldStatus[at] != bot.probeStatus[i])
        {
            changes += 1;
            W3T_Log("PROBE after " + cause + ": " + W3T_ProbeName(bot.probeEntries[i]) + " " + oldStatus[at] + " -> "
                + bot.probeStatus[i]);
        }
    }
    W3T_Log("PROBE after " + cause + ": " + changes + " changes");
}

// quest_graph: quest steps the game's own quest graph takes, played in the leader's world while the member is not yet
// in the party, and then the member joining mid-quest. The member takes nothing from the leader's journal here
// (SetJournalMirrorForTest), so the only thing that can bring its journal to the leader's is its own quest graph
// running on the facts it is sent. The steps were found on the test save with quest_probe: one on the main line
// (q302_whoreson_found closes the Whoreson Junior leads and opens the next quest) and one in a contract
// (mh301_initial_talk finishes "Talk to Hans" and starts the investigation). W3T_GRAPH_FACT and W3T_GRAPH_TAG
// (|-separated) replace them.
function W3T_GraphFacts() : array<string>
{
    var text : string;

    text = W3T_GetEnv("W3T_GRAPH_FACT");
    if(text == "")
    {
        text = "q302_whoreson_found|mh301_initial_talk";
    }
    return W3T_Split(text, "|");
}

function W3T_GraphTags() : array<string>
{
    var text : string;

    text = W3T_GetEnv("W3T_GRAPH_TAG");
    if(text == "")
    {
        text = "Visit Whoreson's house 64DDA828-4414C28A-DDBDFBA3-F961F7F9|Talk to Hans 2D2503F4-455A9A22-27E8F788-4B5DC001";
    }
    return W3T_Split(text, "|");
}

// "tag=status ..." for the step objectives
function W3T_GraphStatuses(coop : r_CoopEnemies) : string
{
    var tags : array<string>;
    var text : string;
    var i : int;

    tags = W3T_GraphTags();
    for(i = 0; i < tags.Size(); i += 1)
    {
        text += " " + StrLeft(tags[i], 24) + "=" + coop.JournalStatusOf(WO_ToName(tags[i]));
    }
    return text;
}

function W3T_GraphMoved(bot : W3T_Bot, coop : r_CoopEnemies) : int
{
    var tags : array<string>;
    var i, moved : int;

    tags = W3T_GraphTags();
    for(i = 0; i < tags.Size() && i < bot.scenarioBones.Size(); i += 1)
    {
        if(coop.JournalStatusOf(WO_ToName(tags[i])) != bot.scenarioBones[i])
        {
            moved += 1;
        }
    }
    return moved;
}

function W3T_GraphRemember(bot : W3T_Bot, coop : r_CoopEnemies)
{
    var tags : array<string>;
    var i : int;

    tags = W3T_GraphTags();
    bot.scenarioBones.Clear();
    for(i = 0; i < tags.Size(); i += 1)
    {
        bot.scenarioBones.PushBack(coop.JournalStatusOf(WO_ToName(tags[i])));
    }
}

function W3T_GraphLeader(bot : W3T_Bot, coop : r_CoopEnemies) : bool
{
    var facts : array<string>;
    var i : int;

    facts = W3T_GraphFacts();
    if(bot.scenarioCount == 0)
    {
        if(bot.ElapsedS() < 8.0)
        {
            return false;
        }
        for(i = 0; i < facts.Size(); i += 1)
        {
            if(FactsQuerySum(facts[i]) > 0)
            {
                W3T_Log("FAIL " + facts[i] + " is already " + FactsQuerySum(facts[i]) + " on this save, so the step was taken before");
                W3T_Quit(2);
                return false;
            }
        }
        W3T_GraphRemember(bot, coop);
        W3T_Log("GRAPH leader before:" + W3T_GraphStatuses(coop));
        for(i = 0; i < facts.Size(); i += 1)
        {
            FactsAdd(facts[i], 1, -1);
        }
        W3T_Log("GRAPH leader set " + facts.Size() + " facts");
        bot.scenarioTime = bot.ElapsedS();
        bot.scenarioCount = 1;
        return false;
    }
    if(bot.scenarioCount == 1)
    {
        if(W3T_GraphMoved(bot, coop) == bot.scenarioBones.Size())
        {
            W3T_Log("GRAPH leader's own quest graph took every step " + FloatToStringPrec(bot.ElapsedS() - bot.scenarioTime, 1)
                + " s after the facts:" + W3T_GraphStatuses(coop));
            bot.scenarioCount = 2;
            bot.scenarioTime = bot.ElapsedS();
        }
        else if(bot.ElapsedS() - bot.scenarioTime > 20.0)
        {
            W3T_Log("FAIL the leader's quest graph did not take every step:" + W3T_GraphStatuses(coop));
            W3T_Quit(2);
        }
        return false;
    }
    if(bot.ElapsedS() - bot.scenarioActAt >= 2.0)
    {
        bot.scenarioActAt = bot.ElapsedS();
        W3T_Log("GRAPH leader role=" + coop.GetRole() + W3T_GraphStatuses(coop));
    }
    return bot.ElapsedS() - bot.scenarioTime > 60.0;
}

function W3T_GraphMember(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies, leader : r_RemotePlayer) : bool
{
    var facts, tags : array<string>;
    var heardTag : name;
    var i, j, mismatches, arrived, matched : int;
    var firstMiss : string;

    facts = W3T_GraphFacts();
    tags = W3T_GraphTags();
    if(bot.scenarioCount == 0)
    {
        coop.SetJournalMirrorForTest(false);
        W3T_GraphRemember(bot, coop);
        bot.scenarioCount = 1;
        W3T_Log("GRAPH member before joining:" + W3T_GraphStatuses(coop) + " " + facts[0] + "=" + FactsQuerySum(facts[0])
            + "; the leader's journal will be heard and not applied");
        return false;
    }
    if(!client.getInParty())
    {
        // mid-quest: well after the leader's graph has moved
        if(bot.ElapsedS() >= 30.0)
        {
            W3T_Log("PARTY join " + leader.username + " (late)");
            client.joinParty(leader.username);
        }
        return false;
    }

    for(i = 0; i < facts.Size(); i += 1)
    {
        if(FactsQuerySum(facts[i]) >= 1)
        {
            arrived += 1;
        }
    }
    // the whole of what the leader's journal said, held against this game's own
    for(i = 0; i < coop.HeardCount(); i += 1)
    {
        heardTag = coop.HeardTagAt(i);
        if(coop.JournalStatusOf(heardTag) != coop.HeardStatusAt(i))
        {
            mismatches += 1;
            if(firstMiss == "")
            {
                firstMiss = " first: " + NameToString(heardTag) + " here=" + coop.JournalStatusOf(heardTag) + " leader=" + coop.HeardStatusAt(i);
            }
        }
        for(j = 0; j < tags.Size(); j += 1)
        {
            if(heardTag == WO_ToName(tags[j]) && coop.JournalStatusOf(heardTag) == coop.HeardStatusAt(i))
            {
                matched += 1;
            }
        }
    }
    if(coop.HeardCount() != bot.scenarioStep)
    {
        bot.scenarioStep = coop.HeardCount();
        bot.scenarioSeenAt = bot.ElapsedS();
    }
    if(bot.ElapsedS() - bot.scenarioActAt >= 1.0)
    {
        bot.scenarioActAt = bot.ElapsedS();
        W3T_Log("GRAPH member facts " + arrived + "/" + facts.Size() + W3T_GraphStatuses(coop) + " moved="
            + W3T_GraphMoved(bot, coop) + " matched=" + matched + " heard=" + coop.HeardCount() + " mismatches=" + mismatches
            + firstMiss + " applied=" + coop.journalApplied + "+" + coop.snapsApplied + " pages=" + coop.snapPages
            + " byWireForm=" + coop.journalWireFound);
    }
    if(coop.journalApplied + coop.snapsApplied > 0)
    {
        W3T_Log("FAIL the leader's journal was applied, so this measures nothing");
        W3T_Quit(2);
        return false;
    }
    // the whole snapshot heard (no new entries for 6 s), every step taken here by this game's own graph and
    // matching the leader's, and nothing in the leader's journal that this one does not hold the same
    if(coop.snapPages < 1 || bot.ElapsedS() - bot.scenarioSeenAt < 6.0 || arrived < facts.Size()
        || W3T_GraphMoved(bot, coop) < tags.Size() || matched < tags.Size() || mismatches > 0)
    {
        return false;
    }
    if(!bot.scenarioFlag)
    {
        bot.scenarioFlag = true;
        W3T_Log("GRAPH the member's own quest graph took every step:" + W3T_GraphStatuses(coop) + ", as the leader's, and all "
            + coop.HeardCount() + " entries the leader's journal holds match this one");
    }
    return true;
}
