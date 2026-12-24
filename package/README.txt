WITCHER 3 CO-OP (Witcher Online for The Witcher 3 Remastered)
=============================================================

See your friends in your world and travel together. Each player keeps their own save.

In a party (walk up to a friend's character, press the interact key and answer "Yes" to
"Join ...'s party?"), the party leader's world is the one that counts:
- Monsters are shared: everyone fights the leader's monsters. They walk, run, attack, cast,
  dodge, taunt and shoot along with the leader's monsters (the same attack or spell, with the
  same animation), described thirty times a second so their copies move as yours do.
  A member's fight is the leader's fight too: the leader's own game goes into combat for it. Your hits count in the leader's world, their attacks reach
  you (dodge them as usual), and they die for everyone. Your Axii and Yrden hold them in the
  leader's world too. A monster that burns, is frozen,
  knocked down, blinded or dazed by Axii looks that way for everyone.
- Quest progress is shared through the journal: objectives the leader reaches show up in your
  journal too (only forward; nothing you finished is undone). The quest the leader tracks becomes
  your tracked quest when the leader switches it. Joining an hour into someone's session is fine:
  the leader keeps sending its whole journal in the background, active quests first, so you catch
  up on what it did before you arrived and not only on what happens next.
- What the leader's quests pay reaches you too: the experience your own level earns, the crowns,
  and the items in your own pack. Rewards from before you joined are not paid out.
- Cutscenes and dialogues play in each player's own game when their quest gets there; stay near
  the leader (within 8 m) to share them. The leader's dialogue choices are picked for everyone
  in the same dialogue (also if you get there a few seconds later), and when the leader skips a
  line or cutscene, it is skipped for you too.
- Watch Leader's Cutscenes (on by default, in the mod's options) plays the cutscene your leader
  has just entered in your own game, so you watch it together instead of standing around. It
  needs the people of that scene to be in your world, which they are when you are both at the
  same point of the same quest; when they are not, nothing happens and you are told about the
  cutscene as before. Turn it off if you would rather your own save was untouched: the scene
  runs in your game as well, so whatever it sets there is set for you too.
- You see each other's signs, not only the casting gesture: Igni's fire, Aard's wave, Axii,
  Yrden's trap on the ground and Quen's shield, and the sign gathering in the caster's hand.
  Bombs and crossbow bolts fly and explode for everyone too.
- A monster you kill leaves you its loot: what it dropped in the leader's world is on its body in
  yours, for you to loot as usual, often with a few items of your own game's as well. The leader's own body is untouched - neither of
  you takes the other's drop.
- Hits land with the sound they would have in your own game, on the copies as on your own monsters.
- While you watch a cutscene the leader's monsters leave your character alone, and they pick their
  fights again when it ends. Your friends are asked whether to wait for you; whoever says yes stands
  still until your scene is over (the world around them keeps running, and anything that attacks
  them ends the wait).
- People the leader can talk to and your world has not got - a smith at his anvil, a merchant - are
  named for you and stood where the leader sees them, as a sight: you cannot talk to them, but you
  can see who the leader means.
- If the leader has not got as far as you on a quest, your game says so once, with the quest's name:
  their world is the one you are both in, so what you finished may still be standing there.
- Farther than about 60 m from the leader, your own world's monsters take over again.
- If you die, load your save as usual: you stay in the party, and the leader's monsters leave
  your character alone until you are back. If you load a save from before one of the leader's quest
  rewards, you get that reward again.
- Everyone sees each other's horse: ridden, and standing where its rider left it.
- In a party, your party members' names and health show under your own health bar ("Hide Party
  HUD" in the mod's options turns that off). The name carries the round trip to that player in
  milliseconds - the same figure the shared monsters are smoothed by, so it says what the fight
  will feel like. It counts both games' own waiting, so it reads a little above a network ping.
- When the leader fast-travels (to another region, or far away at once), you are asked whether
  to follow; "Yes" takes you to the leader.
- Leaving the party: interact with the leader again and answer "Yes".
- If a friend near you runs another W3Coop version, both of you get a message: install the same
  version (other versions work only in part). A message that someone "sends no W3Coop updates"
  means an older W3Coop on their side, or an older server on the host's.
- A player who burns, is frozen, poisoned or knocked down looks that way to the others too.
- The hidden quest facts the leader's game sets during the session are shared too (also only
  forward), so your quests can follow the leader's progress. What is in your bags stays yours.
The mod's own section of the game's options (Options, Mods, Witcher Online) is labelled
in English whatever language the game runs in: its twelve rows are Hide all players,
Show players in cutscenes, Show your own player, Players always look invisible, Hide join and leave
messages, Hide the party HUD, Nametag render distance, Horse appearance, Auto-decline trade
requests, Auto-decline Gwent duels, Local enemies only (play without shared monsters), and Watch
Leader's Cutscenes.
Gwent duels between players need a Gwent board this package does not include: each player
builds it from their own game (WitcherOnline's gwent/README.md). What has to match is the
board, the game's own file, and not the version of the game: the board of build 5.0.0.1048522
and of Steam's update of 2026-10-29 is the same file, and the build says which one it found.
Without it a duel is played against the AI and cancelled when it closes; no bet is paid.

What you need
-------------
- The Witcher 3: Wild Hunt Remastered (patch 5.01, also its update of 2026-10-29, build 5.0.0.1090142)
  on Steam, and Steam running. Earlier versions of this package crash at startup on that update.
- Your friends in your Steam friends list.
- The host only: Java 21 or newer (https://adoptium.net). Joining players don't need it.

Install (everyone)
------------------
1. Close the game.
2. Copy everything in this folder (bin, dlc, mods, W3Coop) into your Witcher 3 folder,
   the one that already has "bin" and "content" in it
   (Steam: right-click the game > Manage > Browse local files).
3. Don't install "Custom Player Characters" or "Chill Out" next to this; they clash with it.
4. If you subscribed to the Steam Workshop mod "Fast travel from anywhere", unsubscribe:
   it was made for the old version and stops every mod from loading on Remastered.

Play
----
Host:  run bin\w3coop\Host co-op.cmd, type your name, keep the window open.
       Steam opens an invite window; invite your friends.
Join:  run bin\w3coop\Join co-op.cmd, type your name, keep the window open.
       It finds your hosting friend by itself.
Everyone needs a different name (2 to 16 letters, digits or _).
Then everyone starts The Witcher 3 from Steam and loads a save. Meet up in the same region.
While the window runs, Steam shows you as "Playing Spacewar": that's Valve's free test app
the connection uses. Nothing to buy.

If something goes wrong
-----------------------
- "Steam is not running": start Steam, log in, run the .cmd again.
- The joiner keeps "Looking for a friend": the host's window must be open, and you must be
  Steam friends. Or ask the host for the lobby number shown in their window and run
  Join co-op.cmd --lobby NUMBER from a command prompt in bin\w3coop.
- A "Script Compilation Errors" window at startup: another mod clashes; remove it and retry.
  If the errors name WO_ functions (WO_Send, WO_Str, ...) and a "WitcherNativeBridge" message
  came first: a game update changed what the mod needs. Look for a newer W3Coop release; until
  then, uninstall it (below) to play without it.
- The round player menu (trading, emotes) is built again for Remastered in this version. If it
  still comes up empty for you, start the game with -debugscripts (Steam: Properties > General >
  Launch options), press ~ in game and use cooptrade() to trade with the player next to you,
  coopjoin(Name) and coopleave() for the party. Witcher Online's own commands work there too:
  chat("..."), teleport(Name) and the emotes (wave(), bow(), dance(), ...).
- The game crashes right at startup after a game update: the same; an older W3Coop than 0.3.1
  crashes this way on the update of 2026-10-29.
- Igni never sets anything on fire, nothing bleeds or gets knocked down: another mod replaced
  the game's effect list. The Steam Workshop mod "Consumables Balanced" does; unsubscribe from it
  (this happens without co-op too).

Uninstall
---------
Delete mods\modWitcherOnline, mods\modWitcherOnlineCompat, dlc\dlcWitcherOnline, bin\w3coop,
bin\WitcherOnline, the three files bin\x64_dx12\dinput8.dll, WitcherNativeBridge.asi and
WitcherOnlineClient.asi, bin\config\r4game\user_config_matrix\pc\modWitcherOnline.xml,
bin\config\base\modWitcherOnline.ini and W3Coop.

Credits and licenses
--------------------
Witcher Online by rejuvenate7 and contributors (GPL-3.0), ported to Remastered here.
WitcherNativeBridge by Flawkee and rejuvenate7 (MIT). Ultimate ASI Loader by ThirteenAG (MIT).
Licenses and the full source of the modified parts are in W3Coop\licenses and W3Coop\source.
Status: tested with automated bots, two game copies on one PC, also through real Steam between
two accounts. Covered: seeing each other, movement, riding, chat, emotes and trading; shared
monsters (hits, attacks, hit reactions, hit sounds, status effects, bombs and bolts, deaths,
summoned creatures, big fights of up to 48 monsters, leaving and coming back; their copies walk and
run like the leader's monsters); a player's death and respawn; journal progress, quest facts and
dialogue choices; the loot of a shared kill; a cutscene keeping the monsters off; the leader's
people stood in a member's world.
A session of two players on two PCs over the internet, on version 0.5.0, reported ten faults; all
ten are fixed or measured working since. This version passes all 66 automated two-player tests, but
two people on two PCs have not played it yet, so it stays a pre-release.
Not tested with three or more players, only with stand-ins for them.
Known limits: a monster's copy plays the same attacks, dodges, parries and taunts, but for a few
swings (some of the bear's, the water hag's) it starts about 0.1-0.3 s late and then catches up.
Finishers on a shared monster are not shown to the others (it just comes apart as it dies). A
cutscene plays in each game separately, and only where your world has the people it needs; when it
cannot, you are offered to wait for your friend instead. If the leader quits the game while a
temporary quest state is set, that state can stay in your game. If your games run in different
languages, a dialogue choice goes by its place in the list. The leader's people stood in your world
are a sight only - no talking, no trading.
