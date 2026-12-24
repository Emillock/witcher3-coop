# What each version added

The current release is **v0.7.2**; see
[Releases](https://github.com/Emillock/witcher3-coop/releases) for the packages themselves.

This file is the working history and carries whatever is merged but not released yet, under "Not released
yet". [CHANGELOG.md](../CHANGELOG.md) is the published history: a version is written there as it is
published, and that file changes at no other time.

## Not released yet

Nothing yet.

## New in v0.7.2

What your friend's quests pay, you earn as well. Your journal already followed theirs - an objective ticked
off, a quest finished - but only the entry moved across: the part of the quest that hands out the reward never
ran in your game, so you watched a quest complete and were paid nothing for it. Now every reward their quests
pay reaches you too, and your game works out what it is worth to you: the experience your own level earns, the
crowns, and the items in your own pack. If they talked the price up in their conversation, you are paid what
they talked it up to. Rewards from before you joined are not paid out, and a quest you had already finished
for yourself is not paid twice.

Watching your friend's cutscenes is now on from the start (Options -> Mods -> Witcher Online -> "Watch
Leader's Cutscenes" still turns it off). It was built but left switched off, because a scene plays out in your
own game as well as theirs and we were not sure what it would set twice. It would have: a quest you both
finished within a second or two of each other paid you both halves, and a quest counter ended up holding both
games' worth. Neither can happen now - your own game will not pay you a second time for something your
friend's quest has just paid you for, and a counter the two of you both raised is put back to what one of you
has actually done. That was never really about cutscenes: it was two people playing the same quest at the same
time, which is the whole point.

And quest progress no longer waits until the two of you are standing together. Your friend's journal, their
quest facts and now their rewards were only taken up once your game had seen theirs within sixty metres, in
the same region - so joining them from somewhere else, or carrying on apart after they reloaded a save, left
you with none of it until you met up again. Sixty metres is what sharing monsters needs, not what following a
quest needs.

Loading a save no longer switches co-op off for a while. The game sets its clock back to the moment the save was
made, and the mod waited for that clock to catch up: after dying and loading a save from ten minutes earlier, a
leader shared no monsters and no quest progress for the next ten minutes.

Being interrupted no longer costs you your place either. Load a save from before one of your friend's quest rewards and
you get that reward again, instead of losing it for good; if they load one, their game stops telling yours about
objectives they have not reached any more. Leave the party and join again, and you are back on the quest they are
following, without being paid for what they did while you were gone. And a quest state that only holds for a moment
in their game no longer stays switched on in yours.

If the host's server stops and comes back, everyone carries on by themselves; before, a short break could leave
you alone until you restarted the game. And two players can no longer share a name by accident: the host and join
windows ask for one instead of suggesting "Player" to everybody, and whoever picks a name that is already playing
is told so.

Trading is safe on a bad connection. A late packet could settle a trade twice, and somebody could be paid for an item
they no longer had. Your crowns are now set aside when you say yes and either become the item or come back to you. An
offer nobody has answered is taken back when you choose somebody else to trade with; it used to land on them.

Your friend's choice in a conversation is found by its words, not by its place in the list. If one of you has unlocked a
line the other has not, you still get the right one, and a question that only looks alike is left for you to answer.
(If your games run in different languages, the place in the list is still all there is to go by.)

You are no longer asked to wait for a cutscene when your friend is only talking to a shopkeeper. You are asked when a
conversation turns into a cutscene, and also for your leader's cutscenes when your own game is not showing them to you.
And after your leader restarts their game, the first cutscene is no longer skipped on your side.

Parties sort themselves out. Two players who joined each other at the same moment ended up with no host at all, and a
host who joined somebody else left their own party behind; now everyone ends up in one party. With more than four
members, the last ones never had a ping to show, and their monsters ran behind.

Gwent challenges work again after loading a save or changing region: your friend's game version was forgotten, and every
challenge was turned down as if they had another one. A bet you cannot pay is refused.

A monster whose body rolls down a hill keeps its loot for both of you, and a quest state your friend's loaded save does
not have goes away in your game as well.

When your friend's game freezes for a few seconds, the monsters you share are held where they are for up to half a
minute, as they are during a cutscene; they used to come loose in your world after five seconds. And the few objectives
whose internal name holds a Polish letter reach your journal now.

For the host: closing the window with its X now tells your friends at once, "Join" is no longer stuck on a friend who is
playing another game that uses the same Steam test id, and whitelisting somebody twice no longer stops the server's
console from answering.

## New in v0.7.1

Your friend's horse keeps riding while their game loads. A game on a loading screen - or hitching, which a
gallop across Velen does often - sends nothing at all, while its own client keeps the session alive by resending
the last position it had. So nothing times out and nothing is torn down: their character here stood exactly
where it had last been placed, with its horse still running the full gallop that game last reported, and then
made the ground up when the words came back. A copy now carries on with the travel their game last reported -
the steady lead the shared monsters already get, plus the seconds nobody has spoken for, growing at that
player's own pace and easing to a halt within about a third of a second of travel. The gait follows what the
copy really covers, so a horse with the lead spent stands instead of pedalling, and the lead is given up by
travelling slower than the player rather than by being pulled back over ground it has crossed. Measured on a
rider whose game went quiet four times mid-gallop: 1.2 m of ground covered in the silences before, 6.8 m after,
and a horse set to a gallop on the spot before against a walk at most after.

And their horse no longer appears further along after a stutter. A game that hitches rather than loads keeps
moving while it is quiet, so its first word afterwards is a step of everything it covered in there - and half a
second of gallop is already further than the mark for "their game has put them somewhere else", which is
answered with a teleport. Such a step says plainly that it is the rider's own travel: it goes the way they were
already going, no faster than they were going, and no further than about a second of it. Those are ridden out
now. In the same measurement: a 7.03 m appearance before, none after, and the longest single frame down to
0.53 m. A fast travel, a quest or anything else that really puts a player elsewhere still appears, as it must.

A rider's copy rides the ground between. Their character was slid to the last position heard in one movement
adjustment of 0.4 s, re-issued every frame, and the engine lands only part of such a slide before the next frame
cancels it and asks again - so a gap of a metre or two, which is all that jitter or one lost packet costs, came
out as a single frame of several metres. Over an imitated 150 ms link with 5% loss a galloping rider's copy was
carried 0.53 m in 23 ms, 22.8 m/s, while the horse itself was doing 6.4 and the position this world had been
told had not moved at all. A copy goes no further in one frame than its own riding would carry it, and the slide
is given the frame it was bounded for - bounding the aim alone made it creep 25 m behind instead. Measured on
the same ride: 1.57 m behind before and 0.56 m after, the longest frame 0.53 m against 0.45 m, and no
appearances at all.

A friend who fast-travels is where they went at once. Their character used to stand still for a second and then
snap there: the second is a timer meant for a copy that cannot slide out of the water under a pier, and a player
who has travelled is not stuck. 366 carries of that shape were counted in a single test run. Which way a player
is walking is read from the positions their game sends now, too, rather than from how far their character here
had fallen behind - that lag used to stand in for the travel, and with the copy keeping up there is sometimes
none of it to read, so a character was seen sliding about with no walk on it.

A monster that dies next to your friend falls over on your screen as well. A copy's death animation is played by
the plain animation task, which this mod refuses on a shared monster so the mirroring can drive the body, and
the refusal outlived the monster: the copy dropped its loot and then stood there while the leader's own monster
lay on the ground. Copies also cover their ground now - a gap of up to 12 m used to be slid in one adjustment,
and a monster that leaps on the leader was read here as enormous speed, which licensed its copy to travel that
fast.

A monster your friend charms with Axii is your ally too. The charm travels with it, so your copy of it is
charmed as well; it stays shared while the charm lasts, where it used to drop out of your world and come for you
again with its own mind back; and it cannot hurt anyone in the party any more. That last one was the worst of
it: the game lets an attack catch a charmed fighter's friends, so your friend's new ally was landing hits on you
- twenty attempts in twenty-one seconds, in the run that measured it.

Hosting and sharing, six contributions from localzet (WitcherOnline #2-#7): a player's session is no longer
removed on a timeout it has just beaten; co-op broadcasts keep their order against immediate updates; a monster
snapshot or a loot list that arrives out of order within a leader's session is ignored rather than replayed; hit
packets from a member session that has already retired are dropped; and the server's session registry is no
longer held locked while a datagram is being forwarded, so one player's slow send cannot hold up everyone
else's. Each came with a test of its own.

## New in v0.7.0

Monsters your friend is fighting stand nearer to where they really are. A copy used to be put exactly where the
leader's monster was when the news left, so over the internet it stood a trip behind - and, when a packet was
late or lost, it waited there and then jumped to catch up. It now carries the monster's velocity and aims where
the monster will be, led by half the round trip, which the mod measures for itself. Measured over an imitated
150 ms link with 5% loss: 0.47 m behind on average before, 0.39 m after, the worst tenth 1.16 m before and
1.01 m after, and the copy no longer stands still between packets. A monster that is turning is not led, so
nothing wobbles. A hit that somehow arrives before the swing it belongs to now waits a moment for it instead of
landing out of nowhere.

Each party member's name on the party HUD now carries the round trip to them, which both sides measure for
themselves. It is the same figure the copies of shared monsters are led by, so it says what your co-op will feel
like rather than what a network tool thinks: two games on one PC read about 35 ms, and an imitated 150 ms link
reads about 0.4 s.

A monster that comes apart in one world comes apart in the others. A copy of the leader's monster is killed by
script, which plays a plain death, so a drowner cut in half next to your friend used to simply fall over on your
screen. The wound the engine picked there - one of the eight a drowner carries - now rides over with it, and the
copy loses the same limb as it dies, with the same particles and the gear it drops. A finisher's own animation
stays with the player who landed it.

Three contributions to the relay, all from localzet, merged on 2026-11-14 (#6, #7, #8). A host whose Java
server fails to start no longer opens a lobby: it used to print the warning and then put a joinable lobby in
front of a server that was not there, and sit there waiting. The relay's UDP sockets are checked as they are
set up, so a failed bind says which Winsock error it was, and the join path still advises picking another port
with `--local-port`. And the Java server is handed to its job object before it is allowed to run, so killing
the relay cannot leave a server behind holding the game's port. Each came with its own test, and the relay's
build runs all of them.

## New in v0.6.1

A member can watch the cutscene its leader is watching, instead of standing around while it plays. It is off
until you turn it on (Options, Mods, Witcher Online, "Watch Leader's Cutscenes"), because the scene plays
against your own save as well as the leader's. It needs the scene's people to be in your world, which is the
case when you are both at the same point of the same quest; when they are not, nothing happens and you are
told about the cutscene as before.

A member also catches up on a leader's quest progress from before it joined: the leader pages its whole
journal out, active quests first, where it used to send only what changed during the session and only the last
48 of those. The pager waits out a fight, having nothing urgent to say.

The last two of the ten reports from the 2026-11-09 session: a player carried on another player's horse is put
back on when its attachment is lost - a destroyed horse, a scene, a teleport - instead of being left standing
where it was dropped, unable to move and invisible to the rider once it was 100 m behind; and the crossbow
half of "arbalest not shooting", which measures working on this build (the aiming flag goes out every 50 ms,
the leader's own crossbow is in its ghost's hand and the ghost plays the aiming pose), so that report went
with the orphaned copies 0.6.0 fixed.

The mod's own text, including its section of the game's options, reads in any language the game runs in.
Remastered decodes each language's string table with that language's own key and in a format of its own, so
the port's tables - the English one copied under all seventeen names - gave nothing at all outside an English
game.

A player carried on another player's horse is put back on when its attachment is lost - a destroyed horse, a
scene, a teleport - instead of being left standing where it was dropped, unable to move and invisible to the
rider once it was 100 m behind.

The mod's own text reads in any language the game runs in, its section of the game's options included, which
was blank for every player whose game was not English. Remastered reads a string table in a format of its own,
and reads each language's file with that language's own key; the port shipped its English 4.x table under all
seventeen language names, so nothing in it resolved. The eighteen tables are written from the mod's own
en.csv now (and Ukrainian, which the port never had, is among them).


Gwent duels between players, on the 5.01 Gwent board rebuilt with Witcher Online's duel code. The duel
scripts are in the release, the board is not: it is built from each player's own game (see WitcherOnline
`gwent/README.md`), so it cannot be shipped.


## New in v0.6.0

The first session on two PCs with a friend found ten faults. These are the fixes.

- A monster killed in the leader's world no longer lives on in yours. Its copy could be left standing,
  walking and unhittable: a death during the leader's cutscene was never told, because the leader's own
  code does not run while a scene plays, and the copies a member holds through such a scene were dropped
  the moment it ended. Both are fixed; a held copy now survives a scene of up to 30 seconds.
- The mod's own text reads again. Every line it shows - the party HUD's names, the round menu's sections,
  the join, trade and duel prompts, the version warnings - came from a text file Remastered cannot read, so
  it came up blank or as a row of question marks. Those 94 lines are in the scripts now. (The mod's own
  section of the game's options is still unlabelled; the package's README.txt names its rows in order.)
- A player standing still is seen standing still. Anyone whose game was paused, in a menu or in the
  inventory was seen striding on the spot by everyone else.
- You are asked whether to follow the leader's fast travel again, which is what 0.4.0 promised. The
  leader's own loading screen looked to your game like a new leader arriving, so the journey was never
  recognised as one.
- Villagers asleep in bed are no longer stood to attention in your world: only people on their feet are
  stood in it.

Shown working in that session's other two reports, and most likely the same orphaned copies as the first
fault: the leader's Igni damage mirrors exactly, and the leader's crossbow bolt is copied for members.

## New in v0.5.0

- A monster you kill leaves you its loot: what it dropped in the leader's world is on its body in yours.
- A cutscene no longer leaves you fighting blind. The leader's monsters leave your character alone while you
  watch one, and your friends are asked whether to wait for you.
- Hits on a copy sound like hits; they were silent wherever the base game plays the sound itself.
- People the leader can talk to and your world has not got are named for you and stood where the leader sees
  them, as a sight.
- You are told, once per quest, when the leader is behind you on it.
- The round player menu is built again for Remastered, so trading and emotes have their menu back.
- The fight is described thirty times a second instead of ten, and a member's fight is the leader's fight too.
- A character that drifts from where its player says it stands is put back.
- The host's server has room for more co-op channels, which is what lets the new messages through. Both
  players should use this version's `Host co-op.cmd`.


## New in v0.4.0

Joining a party works again (the menu it used shows nothing on Remastered, so interacting with a
player now asks in the game's own dialog), no copy of a monster is left standing in a member's world, and a member
left behind when the leader fast-travels is asked whether to follow.


## New in v0.3.1

(Everyone needs these too, and the host its server; 0.3.0 and older crash at startup on the game's update
of 2026-10-29):
- Runs on the game's update of 2026-10-29 (build 5.0.0.1090142): every earlier package crashed at startup there,
  because one code signature the native bridge looks for changed (fixed in the bundled bridge, which now accepts
  both forms; its source is in the package). Should a later patch break it again, the bridge says so in a message
  and the game reports the mod's missing functions, instead of crashing at startup.
- Attacks that run on the monster's animation graph alone (a fugas' vomit, a troll's rage) play their body
  animation on the copy too.
- A monster burning, frozen, knocked down, blinded or dazed by Axii looks that way on its copies (before, only its
  hit reaction showed); a burning, frozen or knocked-down player looks that way to the others.
- A player's bombs and crossbow bolts fly and explode for the other players too (harmless copies: the hit counts
  once, through the thrower).
- A member's Axii and Yrden hold the leader's monster too, not only its copy; a member who hit a shared monster gets
  the kill's experience wherever it stands.
- A member killed in a shared fight respawns from its save as usual and is back in the fight: the leader's monsters
  no longer keep hitting its character meanwhile (those hits all landed on the respawn and killed it again).
- A member on horseback can be fought: the leader's monsters went for its horse and then stood by it.
- A member's heavy blow lands heavily in the leader's world too (every member's hit was a light one there).
- Up to 48 monsters are shared at once (was 24; past that a member didn't see the rest).
- A player's horse stays in sight for the others where they left it (Witcher Online showed it only while ridden).
- Players see a message when someone near runs another W3Coop version (other versions work only in part).


## New in v0.3.0

Monster copies play the leader's monsters' exact attack and move animations, a few dozen
milliseconds behind (the same swing, throw, charge, spell or sign, so spells' area effects show for members too), and
dodge, taunt, jump back and parry when they do. Effects a monster's attack plays from its script show on the copy, and
effects it applies without a hit (a fugas' burning vomit, a wraith's blinding aura) reach members.


## Before that

v0.1.0 was presence only: players saw each other, with nothing shared.

How the shared world works, and what a truly shared one would take: [true-coop-design.md](true-coop-design.md).
