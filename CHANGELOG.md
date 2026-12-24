# Changelog

Every published version of W3Coop, newest first.

**This file changes when a version is published, and at no other time.** Work that is merged but not yet in
anyone's hands belongs in [docs/versions.md](docs/versions.md) under "Not released yet"; it moves here on the
day it is released. `gh_release.py` refuses to publish a tag that has no section here, and takes the release
notes from that section when it is not given a notes file.

Each heading is `## [<version>] - <date> - <what the release is about>`. Every release so far is a
pre-release: two players on two PCs have played on it, but it has not had wide testing.

## [0.7.2] - 2026-12-24 - your friend's quests pay you too, and co-op survives a loaded save

**Both players need 0.7.2.** Trades and dialogue choices are sent differently from 0.7.1.

Quests and cutscenes

- What your friend's quests pay, you earn as well: the experience your own level earns, the crowns, and the items in
  your own pack. Your journal already followed theirs, but the reward never came with it. If they talked the price up,
  you are paid that price. Rewards from before you joined are not paid out, and a quest you both finish pays you once.
- Watching your friend's cutscenes is on from the start. Options -> Mods -> Witcher Online -> "Watch Leader's
  Cutscenes" turns it off.
- Quest progress reaches you wherever you are. You used to have to come within sixty metres of your friend first.
- Your friend's choice in a conversation is found by its words, not by its place in the list, so you get the right one
  even if one of you has a line the other has not.
- You are no longer asked to wait for a cutscene when your friend is only talking to somebody.
- A few objectives never reached you because of a Polish letter in their internal name. They do now.

Loading, leaving and coming back

- Loading a save no longer switches co-op off. After dying and loading a save from ten minutes earlier, a leader
  shared no monsters and no quest progress for the next ten minutes.
- If you load a save from before one of your friend's quest rewards, you get that reward again instead of losing it.
- If your friend loads an earlier save, the objectives and temporary quest states it does not have stop being sent,
  and those temporary states go away in your game too.
- Leave the party and join again, and you are back on the quest your friend is following.
- If the host's server stops and comes back, everyone carries on without restarting the game.
- When your friend's game freezes for a few seconds, the monsters you share stay as they are for up to half a minute
  instead of coming loose in your world.

Parties, trading and Gwent

- Two players who joined each other at the same moment ended up with no host. Now everyone ends up in one party.
- With more than four members, every one of them has a ping, and their monsters no longer run behind.
- A late packet can no longer settle a trade twice. Your crowns are set aside when you say yes, and either become the
  item or come back. An offer nobody has answered is taken back when you trade with somebody else.
- Gwent challenges are no longer refused after loading a save or changing region, and a bet you cannot pay is refused.
  (Duels still need the board each player builds; it is not in this package.)
- A monster whose body rolls down a hill keeps its loot for both of you.

Hosting and joining

- The host and join windows ask everybody for a name of their own. Two players called "Player" kept throwing each
  other out; whoever picks a name that is already playing is told so now.
- Closing the host window with its X tells your friends at once.
- Joining no longer gets stuck on a friend who is playing another game that uses the same Steam test id.
- Whitelisting an address twice no longer stops the server's console from answering.

Known limits

- If your friend quits the game while a temporary quest state is set, that state can stay in yours.
- If your games run in different languages, a dialogue choice still goes by its place in the list.
- A shared monster's body often holds a second set of items in a member's game: what the leader's monster dropped, and
  what the member's own copy of it dropped as well. 0.7.1 does this too.

Tested with two automated players on one PC: all 66 co-op scenarios, and 34 Gwent runs with the board installed.
Parties of more than two were tested with stand-in members, and the changes to hosting and joining with a stand-in for
Steam. Two people on two PCs have not played this version yet.

## [0.7.1] - 2026-11-29 - your friend's horse keeps riding while their game loads

- Your friend's horse no longer freezes when their game is loading. A game on a loading screen - or hitching,
  which a gallop across Velen does often - sends nothing at all, so their character here stood at the last
  position it had been told while its horse ran a full gallop on the spot, and then made the ground up when
  the words came back. A copy now carries on with the travel their game last reported, at that player's own
  pace, easing to a halt within about a third of a second of it; a horse with that spent stands rather than
  pedals. Measured on a rider whose game went quiet four times mid-gallop: 1.2 m of ground covered in the
  silences before, 6.8 m after, and a horse set to a gallop on the spot before against a walk at most after.
- And their horse no longer appears further along after a stutter. A game that hitches rather than loads keeps
  moving while it is quiet, so its first word afterwards is a step of all that ground - and half a second of
  gallop is already further than the mark for "their game has put them somewhere else", which is answered with
  a teleport. A step that is plainly the rider's own travel, the way they were already going, no faster, and
  under eight metres, is ridden out instead. In the same measurement: a 7.03 m appearance before, none after,
  and the longest single frame down to 0.53 m. A real fast travel still appears, as it must.
- A rider's copy rides the ground between. Their character was slid to the last position heard in one movement
  adjustment of 0.4 s, re-issued every frame, and the engine lands only part of such a slide before the next
  frame cancels it - so a gap of a metre or two, which is all that jitter or one lost packet costs, came out as
  a single frame of several metres. Over an imitated 150 ms link with 5% loss a galloping rider's copy was
  carried 0.53 m in 23 ms while the horse itself was doing 6.4 m/s. Measured on the same ride afterwards: 1.57
  m behind before and 0.56 m after, the longest frame 0.53 m against 0.45 m, and no appearances at all.
- A friend who fast-travels is where they went at once. Their character used to stand still for a second
  before snapping there, because the second is a timer meant for a copy stuck under a pier; 366 of those were
  counted in one test run. Which way a player is walking is also read from what their game sends now, rather
  than from how far their character here had fallen behind - that lag used to stand in for the travel, and
  with the copy keeping up there was sometimes none of it to read, so a character slid about with no walk on
  it.
- A monster that dies next to your friend falls over on your screen too. A copy's death animation is played by
  the plain animation task, which this mod refuses on a shared monster so the mirroring can drive the body, and
  the refusal outlived the monster: the copy dropped its loot and then stood there. Copies also cover their
  ground now - a gap of up to 12 m used to be slid in one adjustment, and a monster that leaps on the leader
  was read here as enormous speed, which licensed its copy to travel that fast.
- A monster your friend charms with Axii is your ally too. The charm travels with it, so your copy of it is
  charmed as well; it stays shared while the charm lasts, where it used to drop out of your world and come for
  you again with its own mind back; and it cannot hurt anyone in the party any more. That last one was the
  worst of it - the game lets an attack catch a charmed fighter's friends on purpose, so your friend's new ally
  was landing hits on you: twenty attempts in twenty-one seconds, in the run that measured it.
- Hosting and sharing, six contributions from localzet (WitcherOnline #2-#7): a player's session is no longer
  removed on a timeout it has just beaten; co-op broadcasts keep their order against immediate updates; a
  monster snapshot or a loot list that arrives out of order within a leader's session is ignored rather than
  replayed; hit packets from a member session that has already retired are dropped; and the server's session
  registry is no longer locked while a datagram is being forwarded, so one player's slow send cannot hold up
  everyone else's. Each came with a test of its own, and all four server tests pass on this build.
## [0.7.0] - 2026-11-18 - monsters where they really are, and what a limb-taking blow leaves

- Monsters your friend is fighting stand nearer to where they really are. A copy used to be placed exactly
  where the leader's monster was when the news left, so over the internet it stood a trip behind, and when a
  packet was late or lost it waited there and then jumped. It now carries the monster's velocity and aims
  where the monster will be, led by half the round trip the mod measures for itself. Measured over an imitated
  150 ms link with 5% loss: 0.53 m behind on average before, 0.36 m after; the worst tenth 1.39 m against
  0.93 m; and no more standing still between packets. A monster that is turning is not led, so nothing wobbles.
- Your ping is on the party HUD, next to each party member's name. It is the same figure the shared monsters
  are smoothed by, so it says what the fight will feel like; it counts both games' own waiting, so it reads a
  little above a network ping.
- A monster that comes apart in one world comes apart in the others. A copy is killed by script, which plays a
  plain death, so a drowner cut in half next to your friend used to fall over whole on your screen. The wound
  the engine chose - one of the eight a drowner carries - now rides over with it, and the copy loses the same
  limb as it dies, with the same particles and the gear it drops. A finisher's own animation stays with the
  player who landed it.
- A hit that arrives before the swing it belongs to waits a moment for it, instead of landing out of nowhere.
- Hosting: the relay no longer opens a joinable lobby when the Witcher Online server failed to start, says
  which Winsock error a port failure was while still advising `--local-port`, and can no longer leave a Java
  server behind holding the game's port when it is killed. Three contributions from localzet (#6, #7, #8).

## [0.6.1] - 2026-11-12 - watch your friend's cutscenes

- A member can watch the cutscene its leader is watching, in its own world, instead of standing around while
  it plays. Off until you turn it on (Options, Mods, Witcher Online, "Watch Leader's Cutscenes"): it needs the
  people of that scene to be in your world, and the scene runs against your own save as well as the leader's.
  Dialogues are unchanged - they stay each player's own, and the leader's choices and skips already carry.
- Joining late catches you up: the leader sends its whole journal in the background, active quests first,
  where it used to send only what changed while you were connected, and only the last 48 of those.
- A player carried on another's horse is put back on when a destroyed horse, a scene or a teleport tears the
  attachment away, instead of being left standing where it was dropped.
- The mod's own text, its section of the game's options included, reads in every language the game runs in.
- With this, all ten reports from the two-player session of 2026-11-09 are accounted for.

## [0.6.0] - 2026-11-11 - the fixes from the first real session on two PCs

- A monster killed in the leader's world no longer lives on in yours, left standing, walking and unhittable.
- The mod's own text reads again: the party HUD's names, the round menu, the join, trade and duel prompts.
- A player standing still is seen standing still: anyone paused or in a menu was seen striding on the spot.
- You are asked whether to follow the leader's fast travel again, which is what 0.4.0 promised.
- Villagers asleep in bed are no longer stood to attention in your world.

## [0.5.0] - 2026-11-09 - shared kills leave you their loot; cutscenes no longer leave you fighting blind

- A monster you kill leaves you its loot: what it dropped in the leader's world is on its body in yours.
- While you watch a cutscene the leader's monsters leave your character alone, and your friends are asked
  whether to wait for you.
- Hits on a copy sound like hits; they were silent wherever the base game plays the sound itself.
- People the leader can talk to and your world has not got are named for you and stood where the leader sees
  them, as a sight.
- You are told, once per quest, when the leader is behind you on it.
- The round player menu is built again for Remastered, so trading and emotes have their menu back.
- The fight is described thirty times a second instead of ten, and a member's fight is the leader's fight too.
- The host's server has room for more co-op channels; both players need this version's `Host co-op.cmd`.

## [0.4.0] - 2026-11-01 - joining a party works again; no monsters left standing

- Joining a party works again: the menu it used shows nothing on Remastered, so interacting with a player
  asks in the game's own dialog.
- No copy of a monster is left standing in a member's world.
- A member left behind when the leader fast-travels is asked whether to follow.

## [0.3.1] - 2026-10-30 - works with the game update; effects, bombs, horses

- Runs on the game's update of 2026-10-29 (build 5.0.0.1090142), where every earlier package crashed at
  startup. Should a later patch break it again, the native bridge says so instead of crashing.
- Attacks that run on the monster's animation graph alone (a fugas' vomit, a troll's rage) play on the copy.
- Burning, freezing, knockdown, blinding and Axii show on copies, and on players, not only hit reactions.
- Bombs and crossbow bolts fly and explode for the other players too.
- A member's Axii and Yrden hold the leader's monster itself; a member who hit a shared monster gets the
  kill's experience wherever it stands.
- A member killed in a shared fight respawns and is back in the fight instead of being killed again at once.
- A member on horseback can be fought; a member's heavy blow lands heavily in the leader's world too.
- Up to 48 monsters are shared at once, was 24. A player's horse stays in sight where it was left.
- Players are told when someone near them runs another W3Coop version.

## [0.3.0] - 2026-10-27 - copies move like the leader's monsters

- Monster copies play the leader's monsters' exact attack and move animations a few dozen milliseconds
  behind, and dodge, taunt, jump back and parry when they do.
- Effects a monster's attack plays from its script show on the copy, and effects it applies without a hit
  (a fugas' burning vomit, a wraith's blinding aura) reach members.

## [0.2.0] - 2026-10-21 - true co-op

- Shared monsters: in a party, everyone fights the leader's monsters. Members' sword hits and signs count in
  the leader's world, the monsters' hits land on members, and monsters die for everyone. More than about 60 m
  from the leader, your own world's monsters take over again.
- Shared quest progress: journal objectives and the game's hidden quest facts follow the leader (only
  forward), and members follow the leader's tracked quest.

## [0.1.0] - 2026-10-18 - presence

- The first public build of Witcher Online for The Witcher 3 Remastered (patch 5.01), with a Steam relay so
  friends can join without opening ports.
- Players see each other in their own worlds and can travel together. Each player keeps their own save;
  monsters, quests and loot are not shared yet.

[0.7.0]: https://github.com/Emillock/witcher3-coop/releases/tag/v0.7.0
[0.6.1]: https://github.com/Emillock/witcher3-coop/releases/tag/v0.6.1
[0.6.0]: https://github.com/Emillock/witcher3-coop/releases/tag/v0.6.0
[0.5.0]: https://github.com/Emillock/witcher3-coop/releases/tag/v0.5.0
[0.4.0]: https://github.com/Emillock/witcher3-coop/releases/tag/v0.4.0
[0.3.1]: https://github.com/Emillock/witcher3-coop/releases/tag/v0.3.1
[0.3.0]: https://github.com/Emillock/witcher3-coop/releases/tag/v0.3.0
[0.2.0]: https://github.com/Emillock/witcher3-coop/releases/tag/v0.2.0
[0.1.0]: https://github.com/Emillock/witcher3-coop/releases/tag/v0.1.0
