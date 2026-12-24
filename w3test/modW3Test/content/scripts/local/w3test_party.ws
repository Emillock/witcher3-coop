// party_rules, trade and gwent_bet: what two players agree on.

// the other bot (party_rules has players of the harness's own around as well, all called something else)
function W3T_OtherBot(client : r_MultiplayerClient) : r_RemotePlayer
{
    var globals : array<r_RemotePlayer>;
    var i : int;

    globals = client.getGlobalPlayers();
    for(i = 0; i < globals.Size(); i += 1)
    {
        if(StrBeginsWith(globals[i].username, "Bot"))
        {
            return globals[i];
        }
    }
    return NULL;
}

// party_rules, both bots. 1: they join each other in the same instant (the next full 5 s of the clock both games
// read), which leaves each a member of the other; one of them has to become the host. 2: the harness's five fake
// members ping that host, and once each of them has had an answer the harness lets another player, Lone, appear.
// 3: the host joins Lone; the member behind it has to go along. scenarioFlag: the ring was seen.
function W3T_PartyRules(bot : W3T_Bot, client : r_MultiplayerClient, coop : r_CoopEnemies) : bool
{
    var other : r_RemotePlayer;
    var now : float;
    var host : bool;

    now = bot.ElapsedS();
    other = W3T_OtherBot(client);
    host = W3T_GetEnv("W3T_ROLE") == "mover";
    if(!other || now < 8)
    {
        return false;
    }
    if(now - bot.scenarioActAt >= 1.0)
    {
        bot.scenarioActAt = now;
        W3T_Log("RULES step=" + bot.scenarioCount + " role=" + coop.GetRole() + " mine=" + client.getJoinedParty() + " theirs="
            + other.joinedParty + " ring=" + bot.scenarioFlag + " tries=" + bot.scenarioStep);
    }
    if(bot.scenarioCount == 0)
    {
        // the first full 5 s of the shared clock after both are here
        if(bot.scenarioMark == 0)
        {
            bot.scenarioMark = W3T_TimeMs() / 5000 + 1;
        }
        if(W3T_TimeMs() / 5000 <= bot.scenarioMark)
        {
            return false;
        }
        bot.scenarioStep += 1;
        W3T_Log("PARTY join " + other.username);
        client.joinParty(other.username);
        bot.scenarioTime = now;
        bot.scenarioCount = 1;
        return false;
    }
    if(bot.scenarioCount == 1)
    {
        if(client.getInParty() && other.inParty && other.joinedParty == W3T_GetEnv("WO_USERNAME"))
        {
            bot.scenarioFlag = true;
        }
        if(now - bot.scenarioTime < 6.0)
        {
            return false;
        }
        if(client.getInParty() == other.inParty || (host && coop.GetRole() != 1) || (!host && coop.GetRole() != 2))
        {
            W3T_FailNow("6 s after joining each other: role " + coop.GetRole() + ", in a party " + client.getInParty() + ", the other "
                + other.inParty);
            return false;
        }
        W3T_Log("RULES one host, one member; ring seen=" + bot.scenarioFlag);
        bot.scenarioTime = now;
        bot.scenarioCount = 2;
        return false;
    }
    if(bot.scenarioCount == 2)
    {
        if(W3T_KnowsPlayer(client, "Lone"))
        {
            W3T_Log("RULES Lone is here: the host has answered every member's ping");
            if(host)
            {
                client.joinParty("Lone");
            }
            bot.scenarioTime = now;
            bot.scenarioCount = 3;
        }
        else if(now - bot.scenarioTime > 30.0)
        {
            W3T_FailNow("the host does not answer the pings of all its members");
        }
        return false;
    }
    if(client.getJoinedParty() == "Lone" && other.joinedParty == "Lone")
    {
        return true;
    }
    if(now - bot.scenarioTime > 8.0)
    {
        W3T_FailNow("the host joined Lone and the member stayed with '" + client.getJoinedParty() + "'");
    }
    return false;
}

function W3T_KnowsPlayer(client : r_MultiplayerClient, user : string) : bool
{
    var globals : array<r_RemotePlayer>;
    var i : int;

    globals = client.getGlobalPlayers();
    for(i = 0; i < globals.Size(); i += 1)
    {
        if(globals[i].username == user)
        {
            return true;
        }
    }
    return false;
}

// trade, leader: sells the member a Dwarven spirit for 10 crowns, three times (Witcher Online's trade: the bot answers
// its popups, see w3test.ws). The first goes as it should. The second's spirit is gone by the time the member says yes
// (w3test.ws takes it away), so nothing may change hands. The third is offered over an offer still open, which has to
// be taken back first. Both sides check their sums 8 s after each, so a trade settled twice shows. scenarioPhase: the
// trade; scenarioVec.X, scenarioValue: spirits and crowns it should end with.
function W3T_TradeSeller(bot : W3T_Bot, client : r_MultiplayerClient, buyer : r_RemotePlayer) : bool
{
    var spirits, money : int;
    var now : float;

    now = bot.ElapsedS();
    if(bot.scenarioPhase == 3)
    {
        return true;   // the bot goes on asking after a pass
    }
    if(!buyer.ghost)
    {
        return false;
    }
    spirits = thePlayer.inv.GetItemQuantityByName('Dwarven spirit');
    money = thePlayer.GetMoney();
    W3T_Log("TRADE seller trade=" + bot.scenarioPhase + " step=" + bot.scenarioCount + " spirits=" + spirits + "/" + (int)bot.scenarioVec.X
        + " money=" + money + "/" + (int)bot.scenarioValue + " flag=" + client.getOutgoingTradeFlag() + " price=" + client.getOutgoingTradePrice());
    if(bot.scenarioCount == 0)
    {
        thePlayer.inv.AddAnItem('Dwarven spirit', 1);
        bot.scenarioVec.X = spirits;
        bot.scenarioValue = money + 10;
        if(bot.scenarioPhase == 1)
        {
            bot.scenarioVec.X = 0;
            bot.scenarioValue = money;
        }
        bot.scenarioTime = now;
        bot.scenarioCount = 1;
        return false;
    }
    if(bot.scenarioCount == 1 && now - bot.scenarioTime >= 5 && client.getOutgoingTradeFlag() == -1)
    {
        W3T_Log("TRADE seller offers a Dwarven spirit to " + buyer.username);
        client.tradeWithPlayer(buyer.ghost);
        if(bot.scenarioPhase == 2 && !bot.scenarioFlag)
        {
            bot.scenarioFlag = true;
            client.setTradeAmount(7);
            client.tradeWithPlayer(buyer.ghost);
            if(client.getOutgoingTradeFlag() == 0)
            {
                W3T_FailNow("choosing another player to trade with handed them the offer still open");
                return false;
            }
        }
        bot.scenarioTime = now;
        bot.scenarioCount = 2;
        return false;
    }
    if(bot.scenarioCount < 2 || now - bot.scenarioTime < 8.0 + W3T_TradeSlack())
    {
        return false;
    }
    if(spirits != (int)bot.scenarioVec.X || money != (int)bot.scenarioValue || client.getOutgoingTradeFlag() != -1)
    {
        W3T_FailNow("the seller has " + spirits + " spirits and " + money + " crowns after trade " + bot.scenarioPhase + ", not "
            + (int)bot.scenarioVec.X + " and " + (int)bot.scenarioValue + " (flag " + client.getOutgoingTradeFlag() + ")");
        return false;
    }
    bot.scenarioPhase += 1;
    bot.scenarioCount = 0;
    return bot.scenarioPhase == 3;
}

// a slow link (run_test.py --delay) gives every trade that much longer, in seconds
function W3T_TradeSlack() : float
{
    return StringToFloat(W3T_GetEnv("W3T_TRADE_SLACK"), 0);
}

// trade, member: accepts each offer (w3test.ws answers the popup). Two of the three come through: two more spirits and
// 20 crowns less, still so 8 s after the last.
function W3T_TradeBuyer(bot : W3T_Bot, client : r_MultiplayerClient, seller : r_RemotePlayer) : bool
{
    var spirits, money : int;
    var now : float;

    now = bot.ElapsedS();
    spirits = thePlayer.inv.GetItemQuantityByName('Dwarven spirit');
    money = thePlayer.GetMoney();
    if(bot.scenarioCount == 0)
    {
        bot.scenarioValue = money;
        bot.scenarioVec.X = spirits;
        bot.scenarioCount = 1;
    }
    W3T_Log("TRADE buyer spirits=" + spirits + "/" + (int)bot.scenarioVec.X + " money=" + money + "/" + (int)bot.scenarioValue
        + " flag=" + client.getOutgoingTradeFlag() + " answered=" + bot.scenarioStep);
    if(spirits > (int)bot.scenarioVec.X + 2 || money < (int)bot.scenarioValue - 30)
    {
        W3T_FailNow("the buyer has " + (spirits - (int)bot.scenarioVec.X) + " more spirits for " + ((int)bot.scenarioValue - money) + " crowns");
        return false;
    }
    if(bot.scenarioStep < 3)
    {
        bot.scenarioTime = now;
        return false;
    }
    if(now - bot.scenarioTime < 8.0 + W3T_TradeSlack())
    {
        return false;
    }
    if(spirits != (int)bot.scenarioVec.X + 2 || money != (int)bot.scenarioValue - 20 || client.getOutgoingTradeFlag() != -1)
    {
        W3T_FailNow("the buyer has " + (spirits - (int)bot.scenarioVec.X) + " more spirits for " + ((int)bot.scenarioValue - money)
            + " crowns after three trades, one of them cancelled (flag " + client.getOutgoingTradeFlag() + ")");
        return false;
    }
    return true;
}

// gwent_bet, leader: challenges the member for more crowns than it has. The member says yes (w3test.ws); its game has to
// turn that into a no, or the loser of the duel could not pay.
function W3T_GwentBet(bot : W3T_Bot, client : r_MultiplayerClient, other : r_RemotePlayer) : bool
{
    var gwent : W3T_Gwent;
    var noItem : SItemUniqueId;
    var now : float;
    var host : bool;

    now = bot.ElapsedS();
    host = W3T_GetEnv("W3T_ROLE") == "mover";
    gwent = theGame.W3T_GwentState();
    W3T_Log("BET step=" + bot.scenarioCount + " money=" + thePlayer.GetMoney() + " theirBet=" + other.outgoingGwentBet + " theirRequest="
        + (int)other.outgoingGwentRequest + " inGame=" + client.getInGwentGame() + " versions match=" + client.gwentProtocolMatches(other));
    if(client.getInGwentGame())
    {
        W3T_FailNow("a duel began for a bet one of the two cannot pay");
        return false;
    }
    if(bot.scenarioCount == 0)
    {
        if(now < 8 || !client.gwentProtocolMatches(other))
        {
            return false;
        }
        bot.scenarioCount = 1;
        bot.scenarioTime = now;
        if(!host)
        {
            thePlayer.RemoveMoney(thePlayer.GetMoney() - 5);
        }
        return false;
    }
    if(bot.scenarioCount == 1 && now - bot.scenarioTime > 4)
    {
        bot.scenarioCount = 2;
        bot.scenarioTime = now;
        if(host)
        {
            client.W3T_GwentChallenge(other.id, false, 50, 1);
        }
        return false;
    }
    if(host)
    {
        // (the member's no is up for a moment only: what stays is that this game asks for nothing any more)
        if(bot.scenarioCount == 2 && now - bot.scenarioTime > 1 && client.getOutgoingGwentRequest() != E_RequestNormal)
        {
            W3T_Log("BET leader was turned down");
            bot.scenarioCount = 3;
            bot.scenarioTime = now;
        }
        return bot.scenarioCount == 3 && now - bot.scenarioTime > 6;
    }
    if(bot.scenarioCount == 2 && gwent.challengePopup)
    {
        // accepted a step after it opened, as gwent_duel does: Witcher Online counts it as shown only then
        W3T_Log("BET member says yes");
        gwent.challengePopup.OnCallSelectItem(noItem);
        gwent.challengePopup = NULL;
        bot.scenarioCount = 3;
        bot.scenarioTime = now;
    }
    return bot.scenarioCount == 3 && now - bot.scenarioTime > 6;
}
