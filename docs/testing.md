# The test harness

Two game copies on one PC, driven by an in-game bot. Pass `--save <part of a save name>`:
without it a run copies whichever save is newest, so a run after anyone has played the game is not comparable
with an earlier one.

| Command | What it does |
|---|---|
| `python relay\selftest.py` | Two relays and a mock Steam, no game. Checks traffic in both directions, a client that arrives late, and that a non-member can't reach the server. |
| `python relay\multi_peer_test.py` | One host and two join relays over mock Steam, no game. Checks simultaneous traffic, distinct server-side UDP endpoints, reply isolation, guest timeout and rejoining without disrupting the other players. Use `--check-port-retry` to deliberately occupy the first guest's candidate port and verify recovery. |
| `python relay\lobby_test.py [w3relay.exe]` | The friends list's side of the relay over mock Steam, no game: "Join" must pass over a friend whose lobby is another game's (relay and Spacewar share an app id), and closing the host's window must tell the friends at once. |
| `./compile.sh <tag>` (Git Bash) | Deploys the port and the test bot into the game folder and runs only the game's script compiler. It also fails when the game *refused* the mods: on a script fault the game can disable each one (`Enabled=false` in the sandbox's `mods.settings`), write no error report and exit as though all were well. That read here as a pass, and every run after it then sat at the startup movies with no bot and nothing saying why. `mods_refused()` in `sandbox.py` is the check; `run_test.py` says the same thing per bot at the end of a run. |
| `python run_test.py see_each_other` | Starts a local server and two games driven by the bot. They must spawn each other. |
| `python run_test.py movement [--relay]` | One bot walks while the other checks that its copy follows. `--relay` sends the second bot through w3relay over mock Steam. |
| `python run_test.py horse_ride` | One bot calls its horse, mounts it and rides, then gets off and walks away; the other checks that its copy sits on Witcher Online's horse for remote riders, that the horse follows, and that it stays in sight where it was left. `W3T_HORSE_PARTY=1`: in a party. |
| `python run_test.py ride_along` | A passenger climbs onto the rider's horse the way the player menu does, and must still be on it after the rider has ridden away twice. `ride_broken` is the same ride with the attachment broken on purpose, which must re-attach. Both look for somewhere to ride with `W3T_WalkableSpot`, which **puts its origin on the navigation mesh first**: a mounted player teleported about lands a little off it, and from there all sixteen directions fail their line test, which reads exactly like a place with nowhere to ride to. That cost `ride_broken` 331 s and a false failure in every suite session until 11-19. |
| `python run_test.py rider_sync` | One bot really rides - mounts, spurs to a gallop and rides out and back, with no teleport in it (`W3T_DriveHorseTowards(..., fast)`); the other stands by the way and judges the ride it is shown. It fails the moment the copy is carried faster than its rider's own speed explains (twice it, floor 6 m/s), and needs 40 m of travel before it will pass, so a scenario where nothing moved passes nothing. `W3T_CARRY_REACH` / `W3T_CARRY_SLIDE` set the two numbers the carry is bounded by, for measuring one setting against another. |
| `python run_test.py ride_stall` | The same ride, with the rider's game going quiet mid-gallop four times, in the two ways a real one does: a hitch (0.8 s, its world keeps moving, so the first word afterwards is a step of all that ground) and a loading screen (1.8 s, its world frozen, so it comes back where it went quiet - the bot teleports itself back before it speaks again). The watcher judges what its copy does in there: it must cover ground rather than stop dead (`stallLed`), its horse must not be set to a gallop while covering none (`stallGait`), a hitch must be ridden out rather than appeared at the end of (`gapsRidden`), and no frame anywhere may be carried faster than the ride explains. `W3T_LEAD=off` turns the lead off, which is the complaint itself. |
| `python run_test.py social` | One bot chats and makes two emotes (wave, bow); the other checks that the line shows over its copy and each emote plays on it. |
| `python run_test.py shared_enemy` | Shared enemies ([design](docs/true-coop-design.md)). The second bot joins the first one's party. The first spawns a drowner; the second hits its copy three times. Both must agree on its health, and the copy must die when the first bot kills it. |
| `python run_test.py enemy_attacks [--monster PATH]` | The leader's drowner attacks the member's ghost: its puppet attacks too and the hits land on the member, after the member's own armor. `W3T_DIRECT_EFFECTS=N` also waits for N effects its attacks apply without a hit (the member is then hit but never killed). |
| `python run_test.py attack_view [--monster PATH]` | The leader's drowner attacks only the leader. On the member, its copy's attacks must really play (the copy's own hit windows fire), each at the leader's character, none at the member, none of its own. Also logs how often the copy played the same animation (on its slot), and every attack's timing on both sides (`SYNC` lines). |
| `python attack_sync.py <run folder> [scenario]` | From a run's `SYNC` lines: per attack, whether the copy played the leader's animation, how long after the leader's monster it started (median, p90), how far behind its hit window came, and whether hits that cut the leader's swing short cut the copy's too; for attacks raised on the copy's graph, how close the copy's pose is to the leader's monster's. `attack_view` settings: `W3T_VIEW_ATTACKS=N` (the leader passes after N attacks, 4), `W3T_VIEW_KEEP=N` (the leader steps back to N m: throws, charges), `W3T_VIEW_MORTAL=1` (the leader can be hit: wolves and ghouls ignore an invulnerable one), `W3T_VIEW_RIDE=1` (the leader fights from its horse), `W3T_VIEW_PROVOKE=1` (a light hit every 3 s while it stays out of combat), `W3T_COUNTER=N` (every N s the monster is told to counter-attack, as after a few hits: a fugas' vomit, a werewolf's charge; also in `enemy_attacks`), `W3T_MONSTER_HP=0.4` (its health first), `W3T_VIEW_HIT=1` (with `W3T_TICK=0.1`) hits the monster as each attack starts, `W3T_SLOT_ATTACKS=0` turns the slot animations off, `W3T_POSE=0` naming by pose, `W3T_VIEW_HIDE=N` (every N s the monster turns invisible for 1.5 s and reappears 4 m aside, as an invisible teleport does; it attacks less, so lower `W3T_VIEW_ATTACKS`). |
| `python run_test.py enemy_spells [--monster PATH]` | The leader fights a spell caster (a leshen by default), close for 6 s and 11 m off for 6 s. The copy must make the leader's attack tasks (two thirds the same task) and cast its spell (the leshen's roots spawn on the member's side) at the leader, never at the member. |
| `python run_test.py real_encounter` | Both bots go to the nearest active monster nest (from the map pins). The member's own encounter monsters there must become copies of the leader's, never fight beside them, and die when the leader kills its monsters. `W3T_PIN_TYPE=BanditCamp` (or another map pin kind): a bandit camp instead. |
| `python run_test.py enemy_effects` | The leader burns, knocks down, freezes, blinds and confuses its (immortal) drowner one after another; the member checks that its copy gets each effect and loses it when it ends on the leader's drowner. |
| `python run_test.py encounter_mismatch` | The member's world has a nekker where the leader's has a drowner: the member's nekker must stay hidden (not a copy) and the leader's drowner come as a spawned copy. |
| `python run_test.py party_hud` | The member's health goes to 60% and then 30%: Witcher Online's party HUD (the companion bars) must show the member with each on the leader's side; the member's shows the leader. |
| `python run_test.py follow_travel` | The leader goes to the nearest signpost at least 300 m away: the member must be asked once whether to follow, travel there on yes, and stand within 15 m of the leader. |
| `python run_test.py version_check` | Both run the same version for 10 s and are told nothing; then the leader says it runs 0.0.9 and both must be told once; then it sends no presence messages (as an older W3Coop or server) and the member must be told that too. |
| `python run_test.py party_rules` | Both bots join each other in the same instant, which leaves each a member of the other: 6 s later one of them must be the host and the other its member. Then five fake members (`FakeParty` in run_test.py) ping the host, and only when each has had an answer does the harness let another player, Lone, appear; the host joins Lone and the member behind it has to go along. |
| `python run_test.py gwent_bet` | The leader challenges the member to Gwent for more crowns than the member has. The member says yes; its game must turn that down, and no duel may begin. (No board needed.) |
| `python run_test.py trade` | The leader sells the member a Dwarven spirit for 10 crowns, three times, through Witcher Online's trade popups (the bots answer them). The first goes as it should; the second's spirit is gone by the time the member says yes, so nothing may change hands; the third is offered over one still open, which has to be taken back first. Both check their sums 8 s after each, so a trade settled twice shows. With a slow link (`--delay 800 --jitter 300 --loss 10`) set `W3T_TRADE_SLACK=8`. |
| `python run_test.py enemy_crowd` | The leader shares 40 drowners around the member (it shares up to 48); the member must copy every one. `W3T_CROWD=N` for another number. |
| `python run_test.py player_effects` | The member burns, is knocked down, frozen and poisoned in turn; the leader checks that its character shows each and loses it again. |
| `python run_test.py mounted_fight` | The member rides its horse while the leader's drowner fights it: the drowner must attack (it goes for the horse) and its hits reach the riding member, each swing once. |
| `python run_test.py member_death` | The member (little health, mortal) is killed by the leader's drowner and respawns from its save as the death screen does: it must be back in the party with its copy of the drowner, without the hits that were aimed at its character meanwhile. |
| `python run_test.py leader_death` | The leader dies and respawns from its save: the member lets go of its monsters meanwhile, stays in the party and copies the leader's new drowner. |
| `python run_test.py leader_stall` | The leader shares a drowner, then its whole game falls silent for 12 s (movement, snapshots and presence muted, as a frozen game): the member keeps its copy throughout (`leaderSilences` 1, nothing timed out) - past the member's own 8 s rule for a leader that sends no snapshot, which has to wait for a leader it knows is frozen. Then the leader moves again but names no monster: that copy has to go within the usual 5 s, with no second silence counted - the one quiet is not the other. |
| `python run_test.py member_combat` | The member fights the leader's (immortal) drowner's copy with real sword swings, Igni, Aard, Axii, Yrden, a bomb and a crossbow bolt: the leader applies the hits and the effects they carry (Axii's confusion and Yrden's slowdown, put on without a hit, too), and throws harmless copies of the bomb and bolt from the member's character. |
| `python run_test.py sign_visuals` | The member fights the leader's drowner and casts all five signs (after two rounds only Quen, so that the drowner, dazed and slowed by the others, gets to hit the shield): its own Igni and Aard play their effects, and the leader shows each sign at the member's character (Igni's fire, Aard's wave, Axii, Yrden's trap, Quen's shield), with the member's own Yrden range and duration and its Quen's hit bursts. `W3T_OLD_SIGNS=1` ignores the sign fields of the member's snapshots, as from an older version. |
| `python run_test.py sign_check --bots 1` | One game, no co-op needed: the game's effect definitions and what Igni/Aard do to a drowner (a diagnostic: with a mod that replaces the game's effect list, no status effect takes hold). |
| `python run_test.py gwent_vanilla` | One game (one bot by default): a vanilla Gwent match against the AI deck in `W3T_GWENT_DECKS` (first entry, default `North`) with the 5.01 board built in WitcherOnline's `gwent/` (deploy it with `--extra <WitcherOnline>\gwent\out\modWitcherOnline\content=mods\modWitcherOnline\content`). The bot log gets the board's lines (`GwentDuel: ...`) and `GWENT RESULT won` or `lost`; for now the bot surrenders once the board is up (`W3T_GWENT_HOLD` seconds later, default 1). Fails if the board logged any duel line (`DUEL ...`) during this single-player match. |
| `python run_test.py gwent_selftest` | As `gwent_vanilla`, with the board's self-test on (the bot sets `CR4GwintManager.duelSelfTest`, Witcher Online's script then sets the board's `gwint.game.debug.selfTest`): the board replays the duel test vectors of `gwent/tests/vectors.json` through its AS3 duel classes and logs `GwentDuel: DUEL SELFTEST pass=<n> fail=<m>` (plus `DUEL SELFTEST FAIL ...` lines). Passes only if that line came with `fail=0`; no line within `W3T_GWENT_SELFTEST_WAIT` seconds (default 30) is a FAIL. |
| `python run_test.py gwent_duel` | Two games: a Gwent duel between the bots on the 5.01 board, through Witcher Online's challenge (bot 0 hosts and is seat A, bot 1 accepts in the popup). `W3T_GWENT_DECKS=<deck A>,<deck B>`: built-in deck names (`North`, `NilfEasy` hold cards; `Nilf`, `nml`, `scotial`, `ske` are starter decks without cards), inline decks `leader+card+card+...`, or names from `w3test/gwent_decks.txt` (run_test.py expands them); default `North,North`. Both boards play themselves (`gwint.game.debug.autoplay`; `W3T_GWENT_MULLIGAN=1` redraws two cards at the mulligan; `W3T_GWENT_LEADER_FIRST=1` plays a usable leader before anything else, which reaches the leader decisions the vanilla AI never picks, for example with the `bin_nml`, `view_nilf` and `weather_nml` decks). `W3T_GWENT_BET` (default 10), `W3T_GWENT_SEED` (the host's seed), `W3T_GWENT_TIMED=1` (Timed mode: 60 s turns; a duel without it must log no `DUEL TIMER` line), `W3T_GWENT_BREAK_TEMPLATES=1` (bot 0's board sends a wrong card table hash in Hello), `W3T_GWENT_CORRUPT_AT=<seq>` (bot 0's board adds 1 to one card's power right before it sends that seq: both boards must log `DUEL DESYNC` and end with `reason=desync`; `end`: right before its end of game message E, the last message of a match, so neither side pays), `W3T_GWENT_FORCE_DRAW=1` (game 0 ends as a draw on both boards), `W3T_GWENT_REPLAY` (on a draw `1`: both bots press Replay, expected `DUEL END result=draw reason=replay game=0`, then another shuffle and a later game with win or loss; `0`: bot 0 replays and bot 1 closes the end screen, both `result=draw` without money; unset: both close), `W3T_GWENT_SURRENDER_AT=<seq>` or `<game>:<n>` (bot 1 presses the board's close button and accepts the surrender popup once its board sent that seq, or its n-th message of that game: bot 0 `result=win`, bot 1 `result=loss`, both `reason=surrender`), `W3T_GWENT_EXIT_AT=<seq>` (bot 1 quits its game process once its board sent that seq, after logging its own pass line: after 30 s without the opponent's packets bot 0 must end `result=nocontest reason=opponent_left`, so set `W3T_GWENT_EXPECT=nocontest`; the harness then takes bot 1's result as none, and in a `--matrix` session the next entry gets fresh games), `W3T_GWENT_IDLE_AT=<seq>` (bot 1 turns its board's autoplay off once its board sent that seq, so the board waits for a player who never acts: after the 120 s stuck-wait limit both end `result=nocontest reason=stuck_wait`, bot 1 through bot 0's Y; `end`: once its board sent its end of game message, so with `W3T_GWENT_FORCE_DRAW=1 W3T_GWENT_REPLAY=0` bot 1 never answers the end screen and bot 0 ends `draw reason=replay_timeout`, bot 1 `draw reason=opponent_leave`, no money), `W3T_GWENT_IDLE_SEAT=<A|B>` (that seat's autoplay is off from the start of the duel, the mulligan included, so with `W3T_GWENT_TIMED=1` only its board's 60 s timer acts for it: the mulligan ends as done and each turn as a pass; once its board sent its end of game message the bot turns autoplay on again so the end screen closes; expected: the idle seat `result=loss reason=match` with at least one `DUEL TIMER expired` line, the other `result=win`; not combined with `W3T_GWENT_IDLE_AT`), `W3T_GWENT_NO_BOARD=1` (bot 1's board runs as the vanilla board, as on a client without the built duel board: Witcher Online's `CR4GwintManager.duelDebugNoBoard` sends it seed 0 while the script stays in the duel; `W3T_GWENT_HOLD` seconds after its board is up the bot ends that match against the AI as a win and closes the menu; with `W3T_GWENT_EXPECT=nocontest` bot 1 must end `reason=board` and bot 0 `reason=hello_timeout`, after its 120 s Hello wait, and no money moves on either side). Each bot logs its money before and after and passes on `W3T_GWENT_EXPECT`: `result` (default: `DUEL HELLO ok` with its seat, a `DUEL ROUND`, `DUEL END result=win|loss|draw`, money +bet, -bet or 0) or `nocontest` (`DUEL END result=nocontest`, reason `W3T_GWENT_REASON` if set, no money change). Afterwards WitcherOnline's `gwent/tools/duel_logdiff.py` compares both bot logs and fails the run on a divergence (with `W3T_GWENT_CORRUPT_AT=<seq>` it must report its first divergence at exactly that seq, with `end` at an E message; `W3T_GWENT_LOGDIFF=report`: print only), and the run also fails unless the two bots' last `DUEL END` results fit together (win with loss, draw with draw, no contest with no contest). 600 s by default. |
| `python run_test.py enemy_projectiles [--monster PATH]` | The leader's archer (a Baron's bandit with a bow by default) shoots at the member's ghost: copies of its arrows fly on the member's side, and a hit lands on the member. |
| `python run_test.py enemy_moves [--monster PATH]` | The leader swings at its monster (a sword bandit by default, made to dodge every swing and taunt every 6 s), which dodges, parries or taunts; the puppet must show the same dodges and parries (the leader's animation on its slot; with `W3T_SLOT_MOVES=0` made by its own AI) for 3 of 4 of at least 8. Taunts and moves of its own are logged. |
| `python run_test.py enemy_summons [--monster PATH]` | The leader fights a summoner (a noonwraith by default), swinging at it and standing off in turn; passes once a monster it summoned has a copy on the member. A leshen (`--monster characters\npc_entities\monsters\lessog_lvl1.w2ent`) summoned wolves after about 3 minutes; a noonwraith never did, so it is not in the suite. |
| `python run_test.py reactions` | The leader's hits replay on the member's puppet; a bleeding hit reaches the member with its effect. `W3T_REACT_HITS=N`: N hits (light and heavy in turn); `attack_sync.py` then compares the copy's flinches with the leader's monster's. |
| `python run_test.py kill_wound` | The leader kills its shared monster the way a limb-taking blow does (the wound, the kill, then the game's own delayed dismemberment) and the member's copy has to die showing the same wound, read back off its own dismemberment component, instead of falling over whole. The body must also be on the ground 2.5 s later: the copy is dropped from the member's list about 2 s after it dies, so the mod watches the body on its own (`bodiesSettled`, `bodiesLeftStanding`). |
| `python run_test.py link_ping` | Both sides have to measure the round trip to each other within 15 s (each stamps a ping with its own clock and the other hands the stamp back), because that is what the copies' lead is built on and what the party HUD shows. `W3T_EXPECT_RTT=<ms>` also demands the figure be near what the harness imposed. |
| `python run_test.py axii_puppet` | The leader charms its shared bandit the way Axii's puppet skill does (`EET_AxiiGuardMe`). The monster has to stay shared although it is now hostile to nobody, the member's copy has to carry the charm, and nothing the charmed monster swings at may reach the member. Without the fix the member takes its friend's ally's hits and its copy is never charmed. |
| `python run_test.py twin_match` | A drowner exists in both worlds: the member's own becomes the puppet, with no duplicate. |
| `python run_test.py handoff` | The member goes 120 m away (its world runs its own monsters again) and comes back (shared again). |
| `python run_test.py quest_sync` | The leader advances a quest objective before the member joins; after joining, the member has it in its journal. |
| `python run_test.py quest_catchup` | The leader advances an objective and then forgets that it did (`ClearJournalChangesForTest`), which is the state a member joining an hour in finds it in: only the journal snapshot can carry the objective across, and the member has to end up with it. |
| `python run_test.py quest_graph` | A member that joins mid-quest ends up with its own quest graph where the leader's is - measured, not argued. The leader takes two real steps the game's own graph makes on a fact, one on the main line (`q302_whoreson_found`: the Whoreson Junior leads close and the next quest opens) and one in a contract (`mh301_initial_talk`: "Talk to Hans" finishes and the investigation starts), before the member is in the party. The member joins 30 s in with its journal mirror switched off (`SetJournalMirrorForTest`): it hears everything the leader's journal says and applies none of it, so only its own graph can move its journal. It must end with both steps taken, each at the leader's status, every one of the leader's journal entries (792 on the test save) matching its own, and nothing applied. W3T_GRAPH_FACT and W3T_GRAPH_TAG (`|`-separated) swap the steps. |
| `python run_test.py quest_probe --bots 1` | A tool, not in the suite: lists the save's active quests and objectives, then sets each fact of `W3T_PROBE_FACTS` (comma-separated, `name=value` allowed) in turn and logs every journal entry the game's own quest graph changes in the 5 s after it. That is how `quest_graph`'s steps were found (the fact names come from the quest phases: `bundle_extract.py` on `startup.bundle`, then the strings of the `.w2phase`). `W3T_PROBE_TAG` takes every objective whose tag holds that text through the round trip a synced tag makes. |
| `python run_test.py scene_follow` | The leader plays a cutscene (the game's own movie player scene, the one that needs no quest and no other actors) and the member has to end up watching that same scene - the leader's scene line, the input table the client serves and the member's own PlayScene. Before it the leader names a scene the member cannot follow and then becomes a game started anew (`NewRunForTest`), whose first scene has the number the member has just dealt with. Then the leader says its scene is over and the member must work its way out of the one it followed rather than sit in it. |
| `python run_test.py dialog_sync` | The member follows the leader's tracked quest and skips, and gets the leader's dialogue pick when it reaches the choices late. Before that it is asked something else that looks the same (two plain choices), which the pick may not answer; and its own list has one choice more in front, so the pick has to be found by its words. |
| `python run_test.py facts_sync` | Quest facts the leader's game sets (before and after the member joins) reach the member with the same values. Two more hold for only 5 s, as many quest facts do: they must reach the member and go again, one of them entirely and the other down to what the member's own game had put there. |
| `python run_test.py party_rejoin` | The member joins, leaves, tracks a quest of its own and joins again. The leader's quest must be the tracked one again, the reward the leader was paid in between must not reach the member, and the one paid afterwards must. |
| `python run_test.py save_reload` | A save loaded on either side. The member gets the leader's reward and objective, dies and wakes in a save from before both: it must have the 90 crowns again, once, and the objective. Then the leader dies too, and within 5 s must be sending again, without an objective its save has not reached; a quest fact it had then must go from the member as well. After its own reload the member must know the leader's Gwent version again, or every challenge is refused. (The engine's clock goes back to the save's when one is loaded, so every timer of the mod runs on `WO_Now()`, which does not; before, a leader who had reloaded was silent for as long as it had played since that save.) |
| `python run_test.py server_restart` | The harness stops the server for 10 s once both bots are in a party, and starts it again with a stranger who takes the leader's player id first. Both bots must hear each other again, still in the party, and the member its leader's quest lines. |
| `python run_test.py quest_far` | Quest progress must not depend on standing together. The member teleports 120 m away **before** joining - outside the 60 m the worlds share monsters within, which is where the leader's run used to be identified - and the leader is then paid a reward and sets a quest fact, both of which have to reach it out there. It fails outright if the member is within 70 m, so it cannot pass by standing too close. With the old order the member got nothing for the rest of the run; now the reward and the fact arrive 0.61 s later. |
| `python run_test.py quest_side` | A whole quest step on a quest that is **not** the main line, which is what "optional quests sync too" rested on reading the code rather than playing one. The leader walks its journal for an active quest whose `GetType()` is Side, MonsterHunt (a witcher contract) or TreasureHunt, and does to it the four things a playthrough does: focuses it, starts an objective, finishes that objective, takes the reward. The member joins 10 s in and must end up with all four - the same quest focused and optional on its side too, an objective inside it at `JS_Success` rather than merely started, and the 90 crowns. Measured 0.93 s after the leader, on the test save's "CG: Innkeepers". It fails outright if the save has no optional quest to use, naming the kinds it did find, so it cannot pass by quietly testing a main quest. |
| `python run_test.py talk_probe` (one game) | A tool, not in the suite: lists the quest map pins of the save's world (`W3T_TALK_PIN` picks one by its tag), goes there, talks to whoever holds `W3T_TALK_NPC` in a tag (else the nearest who will talk) through `PlayDialog` - the call the game's own Talk interaction makes - and logs the conversation: its scene, each set of choices, money and experience, and every journal entry it changed. `W3T_TALK_PICK` lists the choice to take at each set. On the test save `priscilla` is the main quest's step ("I have news about Dandelion" finishes "Report to Priscilla" and the quest "Count Reuven's Treasure") and `sq306_contest_scribe` a side quest's ("I want to take part in the tournament" finishes "Talk to the scribe" and opens "Gather a strong deck"); `triss` is only her small talk. `W3T_TALK_SCENE="path|input;path|input"` plays scenes instead (up to 15 s each) and logs whether the mod calls them a film: `q105_00_cs105_sweets.w2scene` is one from start to end, a talk with Priscilla never is. |
| `python run_test.py scene_safe` | Why watching a friend's cutscene used to be off by default, measured - and it turned out not to be about cutscenes. The member does the same quest step its leader has just done while watching the leader's cutscene, and the order is forced rather than left to the join timing: it waits until the leader's fact and the leader's reward are both in its own game, then does the step itself. On the build before the fix that gave a fact holding 10 where both games held 5, and a second payment for one quest. Now the member's own payment is refused outright (crowns cannot be taken back out of a pack) and the fact is folded back to one game's worth, both of which the test requires - along with a second fact the member never had, so that "nothing was doubled" cannot pass by nothing arriving. |
| `python run_test.py quest_reward` | What the leader's quests pay reaches the member, and only what should. Three rewards out of the game's own `rewards.xml`, all level 0 so no level scales them and only the middle one pays crowns: one paid before the member joins, which it must not be paid for; one paid while it is in the party, which must reach it whole (50 experience, 90 crowns and the item); and one the member pays itself first and the leader pays later, which must not be paid twice. The leader also haggles the shared one to double before taking it, as a dialogue choice does, so its 90 crowns must become 180 on both sides. Measured leader to member: 0.76 s. |
| `python run_test.py puppet_follow` | The leader's drowner runs 14 m; its copy is never more than 3.5 m behind it for a second, and is within 1.5 m of it once it has run 8 m. It must cover that ground, too: a copy put where its monster is (`puppetsSnapped`) fails, since being carried there closes the gap just as well and is what looked like monsters teleporting. |
| `python run_test.py puppet_walk [--monster PATH]` | As `puppet_follow`, and the copy must run on its legs: its foot swings at least half as far as the leader's real monster's (a slide alone swings it about 0.1 m). `--monster` takes another template's depot path. `puppet_glide` is the same run with copies only sliding, as a baseline. |
| `run_test.py <scenario> --delay <ms> [--jitter <ms>] [--loss <pct>]` | Over an imitated link: the test server holds every broadcast that long (plus up to jitter, so packets overtake each other) and throws that percentage away. A run on one PC otherwise has none of this, which is why faults a friend sees over the internet cannot appear in it. The server's log says what it was asked for. |
| `W3T_LEAD_CAP=<s> W3T_LEAD_M=<m> run_test.py puppet_follow` | The two caps on a copy's lead, for measuring one against the other (`SetLeadCapsForTest`); the shipped pair is 0.15 s and 2.5 m. |
| `python montage.py <out.mp4> <run folder>[:chapter,...][+skip] ...` | Cuts filmed runs into one captioned reel of what co-op does. `video.json`, which the recorder writes beside the recording, says on which clock the first frame was taken, so a mark in a bot's log maps straight onto a place in the video and a re-filmed run needs no new figures. Chapters are the bots' own marks: `FILM chapter <name>` in a filmed session, `SCENARIO <name> start` in a run of scenarios. `:a,b` picks chapters out of a run, `+30` starts that run later (only for runs older than `video.json`). CAPTIONS in the script says what each chapter is there to show, and each segment is labelled the host / their friend; a bot's `FILM note <text>` lines are shown for 3.5 s on its own half. |
| `python sync_error.py <run folder>` | How far a copy really was from the monster it copies, out of a `puppet_follow` run's two logs (the member alone can only see itself against the position it was told). Run the scenario with `W3T_TICK=0.1` for enough samples, and `W3T_NO_LEAD=1` to measure what a copy did before it was led. |
| `run_test.py <scenario> --shots S` | Also saves both bots' windows as PNG every S seconds (in the run folder). |
| `run_test.py a,b,c` | A session: several scenarios in one pair of games, which load only once. After each scenario the bots clean up (its monsters die and go, counters reset, back to the start) when the harness says so (a control file), and each scenario gets its own `RESULT` line. |
| `run_test.py --matrix FILE` | A session whose entries carry their own settings. `FILE` is JSON, a list of entries `{"scenario": "gwent_duel", "label": "pirate-s1", "env": {"W3T_GWENT_DECKS": "pirate_ske,pirate_ske", "W3T_GWENT_SEED": "1"}, "duration": 600}` (only `scenario` is required; `env` takes the per-duel settings `W3T_GWENT_DECKS`, `_SEED`, `_MULLIGAN`, `_LEADER_FIRST`, `_CORRUPT_AT`, `_BREAK_TEMPLATES`, `_EXPECT`, `_REASON`, `_BET`, `_TIMED`, `_FORCE_DRAW`, `_REPLAY`, `_SURRENDER_AT`, `_EXIT_AT`, `_IDLE_AT`, `_IDLE_SEAT`, `_NO_BOARD` and `_LOGDIFF`; a setting an entry leaves out comes from the environment, else it is empty; `duration` is the seconds the entry gets, default its scenario's). The control file line that starts an entry carries its settings, and the bots set them right before it starts. Between duels each bot's Gwent state starts over, it goes back to its start point and reads its money again. Each entry gets its own `RESULT <label>` line and, for `gwent_duel`, its own duel_logdiff and result check on its part of the logs (kept in `entries\<NN>-<label>\` of the run folder). If an entry hangs (no verdict within its time) or a game ends during it (unless it is bot 1 quitting on purpose with `W3T_GWENT_EXIT_AT`, which ends the launch after that entry), it fails and the harness starts fresh games (`launch2\` and so on) for the next entry; a failed entry is not retried, but an entry that never started (a game ended or hung before it began) gets one more try in fresh games. Before a duel in a `--matrix` session, a bot in combat removes the hostile monsters near it (Witcher Online shows no challenge to a player in combat). All entries play on the deployed board: a rebuilt board needs a fresh deploy and a new run. |
| `run_test.py showcase --size 960x540 --record 240 --record-from "SHOWCASE start"` (with `W3T_TICK=0.25`) | A representative co-op session to film: the bots meet, form a party, run together and fight two waves side by side with swords and all five signs. `--record` films both windows side by side with ffmpeg (`video.mp4` in the run folder); `--size` sets the window and render resolution. |
| `run_test.py film --size 960x540 --record 340 --record-from "FILM ready"` (with `W3T_TICK=0.25`) | One unbroken co-op session, played rather than staged, for the feature reel. It opens where the save starts, with both players already standing together: the leader is on its horse (it got on before the filming - see the horse notes below), the member runs to it and climbs on behind, they ride, get off, greet each other with chat and an emote, and only then travel to the nearest monster nest, where they fight drowners side by side with swords and signs, shoot the crossbow, take a limb off one with a killing blow, loot what a shared kill leaves, charm another with Axii, and open the player menu. Each chapter logs `FILM chapter <name>`, which is where `montage.py` cuts. The only teleport after `FILM ready` is the travel to the nest, which has a chapter of its own (`travel`) so the reel can leave it out; anything else closed outright says so in the log. Filming starts only once the marker is in EVERY bot's log plus `--record-settle` seconds, since a bot logs its first lines while its game is still on the loading screen, and a window something covers is drawn with PrintWindow instead of copied from the screen, so no other window's picture can reach the film. A run of a single scenario writes no `SCENARIO x start` line, so film those from `"LOADING screen finished"` with a longer `--record-settle`. |
| `run_test.py horse_drive --bots 1 --duration 260` (with `W3T_TICK=0.25`) | Can a ridden horse be driven from script? It mounts and tries six ways towards a spot 40 m off, 10 s each, and logs how far each one moved it - the rider's own move action, the horse's own, the horse's with manual control taken away, the gallop speed the player's input would set, vanilla's follow-another-horse with a loose horse sent ahead as the control, and the stick the rider's input would have given it, put in where the horse reads it. On 5.0.0.1090142 the first five move it 0 m and the sixth 28 m, so it passes on that one; `W3T_HORSE_AT_NEST=1` runs it where the film rides instead of where the save starts. |
| `run_test.py film_quest --save ManualSave_5258b --size 1248x702 --duration 420 --record 240 --record-from "FILM ready"` (with `W3T_TICK=0.25`) | A quest played together, filmed. Both stand by Priscilla in the Kingfisher; the host focuses three quests in turn (`focus`), talks her through the main quest's step while the friend's game follows the scene, stands at the same choices and takes the host's two picks (`main_quest`), then both go to the Passiflora (`travel`) and do the same with the High Stakes scribe (`side_quest`), and the host is paid a quest reward (`reward`). The friend never picks: what its game does by itself is logged as `FILM note <text>`, which `montage.py` puts on screen, on the half of whoever logged it. 1248x702 is the largest 16:9 size whose two windows fit side by side on a 2560-wide screen: at 1280x720 the second window wraps to a row below and its bottom runs off the screen, which the recording shows as a black band. Reel: `MONTAGE_SIZE=2496x702 montage.py work/dist/quest-sync.mp4 <run>:focus,main_quest,side_quest,reward` (`MONTAGE_TITLE` sets the opening card, lines split by `|`). |
| `python fluency.py <video.mp4> [--half left|right|both|all]` | How a recording moves, from ffmpeg's frame-to-frame difference: how many frames really change (new pictures a second), where a window stood still (`--freeze`), and where the picture jumped (`--jump`, which is what a teleport looks like). `--half` judges one game's window or each in turn. |
| `python run_suite.py [--steam-box <box> [--all]] [--no-session]` | The scenarios above with a summary table. Those that can share a game run as one session; the rest get fresh games - quest_sync, quest_catchup, quest_reward, quest_far, quest_side, scene_follow, scene_safe, dialog_sync, facts_sync and real_encounter because they need a settled save of their own (scene_follow and scene_safe end inside a cutscene that ignores a skip, so nothing can follow them in the same game), party_rules and gwent_bet because they leave another party and an empty purse behind, and rider_sync, ride_stall, mounted_fight and enemy_spells because a session that has already mounted a horse cannot mount again and a leshen that has cast will not cast to order. Over Steam only 4 scenarios run by default (only the transport differs): movement, shared_enemy, member_combat, sign_visuals. `python run_suite.py gwent_duel` runs the Gwent duel deck/seed matrix instead (`GWENT_DUEL_MATRIX`: one gwent_duel per deck pair, seed and switches; not part of the default), as `run_test.py --matrix` sessions of several duels per game launch (`--no-session`: fresh games for every duel). |
| `python server_coop_test.py` | The server's co-op channel with two fake clients, no game. |
| `run_test.py <scenario> --steam-box <box>` | Over real Steam between two accounts on one PC. The host relay uses this PC's Steam; the joiner relay runs in a [Sandboxie-Plus](https://sandboxie-plus.com) box whose Steam is logged in to a second account. |
| `python arrange_windows.py` | Places all open Witcher 3 windows side by side (the harness does this for its bots). |
| `python deploy.py uninstall` | Removes exactly the files deploy installed (`<root>\work\deploy-manifest.json`), restoring anything it replaced or hid. Deploys never install Witcher Online's 4.04 Gwent files (`gwintManager.ws`, `gwintGameMenu.ws`, its 4.04 `blob0.bundle`); copies of them already in the game folder (an older install) are hidden until uninstall. |

### Horses, as far as a bot can take them

What the filming found on 5.0.0.1090142. The first three still stand; the fourth (that a horse moves only for a
real keystroke, so an unattended ride was impossible) was **wrong**, and what replaced it is below.

- **No move action will drive a ridden horse.** `horse_drive` tries five of them and every one moves it 0 m: the
  rider's own, the horse's own, the horse's with manual control taken away, the gallop speed the player's input
  would set, and vanilla's follow-another-horse. A horse nobody rides ignores a move action too. Players on foot
  do run (`ActionMoveToAsync`).
- **Getting on a horse a second time is refused.** After a mount and an instant dismount, `InstantMountPlayer`
  does nothing from any distance; `ActionCancelAll` before it is worse, since it kills the mount the previous
  call started. Mount once and stay on.
- **An attack pulls a rider off.** Near a monster nest a bot waiting on horseback is on foot within seconds.
- **But a horse can be ridden with no keyboard at all.** The sixth way moves it: not by simulating a keystroke
  better, but by putting the value the keystroke would have produced where the horse actually reads it. A key
  goes to whichever window holds the keyboard focus and a test game will not take it (`SetForegroundWindow`
  reports success and leaves the desktop with no foreground window; `SwitchToThisWindow`, `--window normal` and
  posted key messages all change nothing, because the engine reads raw input). None of that matters, because the
  key's whole effect on a ridden horse is one pair of numbers - the stick the rider's input gives it, which
  `W3HorseComponentStateExploration` reads once a frame and hands to its own `ProcessControlInput`. The test bot
  wraps that function and supplies the pair (`W3T_DriveHorse`, `W3T_DriveHorseTowards` in `w3test.ws`), steering
  by heading against the camera's, or the horse's own where it is controlled in local space. Measured: 28 m in
  10 s at the save, steered to within 14 m of a spot 40 m off, and 48 m in a filmed session - with both games
  unfocused and nobody at the machine.
- **A horse only goes where its navigation can carry it.** Asked to walk into ground the navigation mesh does not
  cover, its own state still reports a trot (`dest=1 curr=2`) while the body stays put: the first filmed ride at
  the nest covered 3 m for exactly that reason. The ride is aimed at a spot from `W3T_WalkableSpot` now, and
  covers its 48 m. `W3T_HORSE_AT_NEST=1` runs the probe where the film rides, for telling a place that will not
  carry a horse from a way of driving that does not work.

Under the test bot (`w3test.asi`, which runs only when the harness sets `W3T_DOCUMENTS`), each game uses a
throwaway Documents folder. That folder holds copies of your settings and of your newest save (or `--save SUBSTR`),
so tests never write your saves or settings. The bot also:

- applies the lowest graphics preset at 640x360 (or `--size`) and 30 FPS, with ray tracing off;
- mutes the game;
- lets two copies start at once and keeps both running unfocused;
- never takes your focus: the harness starts each game minimized (`--window noactivate`: shown but not
  activated; the default with `--shots` and `--record`, which capture nothing from a minimized window), and the
  bot turns the game's own attempts to show, activate or focus its window into their no-activate forms. The
  harness samples the foreground window ten times a second and prints how often a game window was it
  (`--- focus:`);
- skips the intro movies, answers start-up dialogs and loads the save.

`W3T_DISABLE_MODS=modA,modB` switches those mods off in the test games' sandboxed `mods.settings` only (e.g. a Workshop mod, to see whether it causes a problem).

Both games load at once (`--serial` loads one after the other, as before). Two copies of the game still need a fair
amount of GPU memory: about 10.6 GB of 12 GB here, loading at once or not.

### What a copy of a monster is judged on

Two faults the owner saw in the reel that no scenario could have caught, because the suite judged a copy only on
where it was, never on how it got there or on what it left behind. Every run now prints both in its `COOP` line
(`snapped`, `carried`, `animated`, `standing`, `laidDown`).

- **A copy that died kept its feet.** The ragdoll is turned on by an animation event inside a monster's own death
  animation, and that animation is played by the plain `CBTTaskPlayAnimationEventDecorator` - which this mod
  refuses on a puppet, so the mirroring can drive the body instead. The refusal outlived the puppet: the copy
  died, dropped its loot (`isDead` went true) and then stood there rising to full height while the leader's own
  monster lay on the ground. A dead copy is allowed its animations again, and `kill_wound` now fails on a body
  still upright 2.5 s after it died. The copy is dropped from the member's list about 2 s after its death - the
  leader stops naming it and the next snapshot erases it - so the body is watched on its own list, which also
  puts down anything the animation misses (`LayBodyDown`).
- **Copies appeared from one place to the next.** A copy was slid to wherever its monster was in one movement
  adjustment of at most 0.3 s, so a gap of several metres was crossed in a frame; and a monster that leaps or is
  teleported on the leader was read here as enormous speed, which then licensed its copy to travel that fast. A
  copy is now asked to go no further in one tick than a run would carry it (`CatchUpSpeed`, 6-14 m/s), a jump on
  the leader no longer counts towards the speed it is given, and the hard snap that remains for a gap no run
  could close is counted (`puppetsSnapped`) and logged (`SYNC PJ`). `puppet_follow` fails on any of them, since
  being carried closes the gap just as well as walking and used to score better.

### What a copy of a *player* is judged on

A remote player's character is moved the same way a copy of a monster is, and had the same two faults. The
figures are on `r_RemotePlayer`, and every run carries them: each player's bracket in the `WO` line prints
`carry=<fastest m/s>/<longest frame m> jumps=<n> putBack=<n>`, so a regression shows up in any log, while
`rider_sync` is the scenario that fails on it. `carryRun` is the fastest it was carried over a quarter of a
second and the figure that is judged, `carryStep` the fastest single frame, `carryFar` the longest single frame
in metres, `carryJumps` the counted jumps, and `putBacks`/`toldFollows` how often it was put where its player
stands and how many of those followed its player's own travel.

Which body is measured follows what the mod actually slides: the polymorph if one is active, else the boat
while sailing, else the horse while mounted, else the character on foot. A **passenger on another player's
horse** is the one case left out - it is carried by that horse and steered nowhere by this code, and measuring
it scored a ghost 12 m out of place for riding where its driver took it. A boat's and a polymorph's *movement*
is still the old unbounded slide: nothing here can exercise it, because a boat's gear is changed by the engine
from input and `CBoatComponent` exposes only getters, so a bot cannot sail. The figures are collected anyway,
for a real session to answer with.

An **animation of the player's own** moving its character here - a dodge or a roll covers metres by root motion
- is that player's movement, so while one plays the allowance rises to what root motion accounts for
(`carryAnimStep`). Not a blanket excuse: the ghost is nearly always playing something, idle loops included, and
taking every animated frame as the animation's work hid a 20 m put-back behind a reading of 590 m/s.

A **frame** is not what an eye catches, and the per-frame step swings by its own width for reasons that are not
this world's doing: positions arrive every 40 ms while frames come every 31, so some frames get none and the
next gets two, and the body's own gallop animation moves it in strides. So a jump is either an outright
appearance - no horse covers a metre in one frame - or a quarter of a second of being carried faster than the
ride explains. Judging single frames against a smoothed speed reported a copy that was tracking its own
position to within 3 cm. `SYNC RJ` logs each jump with the frame, the allowance, the gap and how long ago its own game last
put it somewhere else.

- **The horse appeared further along.** Its copy was slid to the last position heard in one adjustment of
  0.4 s, re-issued every frame: a gap of a metre or two - all that jitter or one lost packet costs - was closed
  in a single frame. Measured over a 150 ms + 60 ms link with 5% loss, a galloping rider's copy was carried
  0.53 m in 23 ms, 22.8 m/s, while the horse itself was doing 6.4 and the position this world was told had not
  moved at all. It is now asked to go no further in one frame than its own riding would carry it
  (`withinReach`, three quarters of what the tests forgive).
- **A bounded slide then crept.** Bounding the aim alone made it worse, not better: the adjustor lands only
  part of a slide before the next frame cancels it and asks again, so a slide given 0.4 s to cover one frame's
  worth of ground delivered about a fifth of it, and the copy fell 25 m behind a galloping rider. The slide is
  given the frame it was bounded for (`carryDuration`), and the two together are what work.
- **A quiet game froze its rider's copy.** While the other game is loading, or hitching - which a gallop across
  Velen does often - it sends nothing, and its copy here stood at the last position it was told while its horse
  ran a full gallop on the spot, then made the ground up when the words came back. That is what was watched and
  reported as a freeze. A copy is now led by the travel its own game last reported (`aimAhead`): a steady lead
  of half the smoothed gap between words plus half the measured round trip, as the shared monsters are led, and
  on top of that the seconds nobody has spoken for, which grow at the player's own pace and ease to a halt
  within `leadStall` (0.3 s of travel, 6 m at most). The gait follows what the copy is really covering, so a
  horse with the lead spent stands instead of galloping on the spot, and the lead is given up by travelling
  slower than the player rather than by being pulled back over ground it has crossed. The staleness counts only
  beyond two words of silence, so ordinary jitter adds no lead and the aim does not jitter with the gaps. `WO`
  prints `quiet=<silences>/<m covered in them>/<gait on the spot> lead=<furthest m>`; `ride_stall` is the
  scenario, and `W3T_LEAD=off` puts the old behaviour back to measure one against the other.
- **A hitch was answered like a fast travel.** A game that hitches rather than loads keeps moving while it is
  quiet, so the first word afterwards is a step of everything it covered in there - half a second of gallop is
  already past the 4.5 m that marks a game putting its player somewhere else, and the copy was made to appear
  further along for what was only a gap in the talking. Such a step is the player's own travel and says so: it
  goes the way that player was already going (`VecDot` over 0.8 with the smoothed `toldVel`), no faster than it
  was going, and no further than about a second of it (8 m). Those are ridden out instead (`gapsRidden`); a
  fast travel, a quest or a lift still appears, because its step is hundreds of metres or lands in a single
  word at a speed no horse makes. A copy's horse now counts its own put-backs as the character on foot does,
  so a teleport of one shows up as `putBack=` in any log instead of only in the carry figures.
- **The allowance has to follow the ride, not the instant.** A horse reined in drops from a gallop to a trot
  between one frame and the next while its copy still has the gallop's ground to make up, so what counts as its
  own speed falls off no faster than a horse pulls up (6 m/s per second).
- **A player whose own game put them somewhere else** - fast travel, a quest, a test lifting a wedged horse out
  - has to appear here too, and no count of jumps may include that. A step is compared with how far the
  position this world was told moved, over a moment rather than within one frame, since the body follows a
  frame or two behind the word of it.
- **A monster in the water is the commonest flake there is.** Four scenarios put their monster blindly six or
  three metres in front of the leader, so whenever the leader happened to be facing water it landed in it -
  measured at 3.76 m under the surface, where it sits at full health for ever while the scenario waits out its
  whole duration for a fight that cannot start. Every `hp=1 start=1` in a log was this (`hp` there is a
  *fraction*, so 1 is full health, not one hit point). `W3T_DrySpotAhead` looks for navigable ground above the
  water line, straight ahead first and then wider to either side; `W3T_Submersion` names the figure. That then
  exposed the other half of it, which `igni_damage`'s own diagnostic stated outright - 149 casts at 7.1 m with
  the leader never in combat - since Igni's cone falls short of seven metres and the dry search can place a
  monster further out than the fixed six metres did. The caster steps to 3.5 m first: 5 casts, burning, in
  combat, health falling.
- **Three scenarios failed in a suite and passed on their own, and none of the three was the mod.** In the
  2026-12-05 suite `mounted_fight`, `rider_sync` and `enemy_spells` failed and all three passed in fresh games
  straight afterwards (3/3). Calling that "flaky" and re-running was the wrong answer: the three had three
  different causes, and two of them are now fixed rather than tolerated.
  - `mounted_fight` failed inside the long shared session with "the rider never got onto a horse within a
    minute". The engine refuses to put a player on a horse again after a mount and a dismount, so a session
    that has already run `horse_ride` leaves later horse scenarios with no way up. It is in `FRESH` now, which
    is where `rider_sync` and `ride_stall` already were for the same reason.
  - `enemy_spells` waits for a leshen to decide to cast - 122 s on its own - and in a session it had not done
    so inside the 330 s limit. Also in `FRESH` now.
  - `rider_sync` was not the game at all, and this is the one worth remembering. Its `server.log` begins
    `java.net.BindException: Address already in use` - the previous session's server still held UDP 41000, the
    new one died at startup, and the scenario ran its full 109 s with **no server**, which looks exactly like
    the mod dropping every message. `run_test.py` now waits for the port, moves to the next free one in steps
    of 1000 if it stays held, and - if the server dies anyway - says so and stops instead of running the
    scenario blind, so this can never again be read as a sync failure. Same shape of fault as the compile
    check that passed a build the game had refused: **the harness must never let infrastructure failure wear
    the mod's clothes.** (Its sibling in the same change: `end = "failed"` already meant "a bot exited
    non-zero", so reusing it for the dead server made two real horse failures print the server's message. The
    dead server has its own reason, `"noserver"`, now.)

  Both moves were confirmed on the next full suite (2026-12-05, **53/59**): `mounted_fight` and `enemy_spells`
  passed in fresh games, and `igni_damage` - which failed in the long session the same way - passed in one too,
  so it is a candidate for `FRESH` the next time it bites. The horse pair stayed intermittent in that run and
  each failed its own way, then **both passed on a re-run** (`rider_sync` 96 s, `ride_stall` 111 s). That is
  the engine, not the mod, and the two signatures are worth knowing apart:
  - **The rider's game hangs at the mount.** `rider_sync`: BotA logged 56 lines, ending on `RIDE mount`, and
    then nothing for the remaining 274 s while its process sat alive at a fixed 7159 MB. Meanwhile BotB ran
    normally and watched a ghost frozen on one spot (`animated=0 ridden=0`). A log that stops dead on one line
    with the process still up is a hung game, not a sync failure; look for it before reading anything else.
  - **The engine refuses a second mounting.** `ride_stall`: 351 `RIDE` lines and then `the rider never got
    onto a horse within a minute`. That scenario dismounts and remounts by design, which is exactly what the
    engine will not do twice in one game, so it carries this risk even in a fresh game.

  The same run turned up a third signature, in both death scenarios at once, worth knowing because it reads
  like a sync failure and is not one:

- **Where the engine puts a player after death decides whether the death scenarios can finish.** Both
  `member_death` and `leader_death` stalled with `enemies=0`, `puppets=0` and - the giveaway - `ghost=none` in
  the other game's view. Nothing was wrong with the dying or the letting go: the leader's log shows the member's
  ghost dying (`alive=false`) exactly as it should. What went wrong is the respawn. Comparing the same scenario
  three hours apart on the same pinned save: the run that passed came back at `502.25,1714.95`, where it
  started and where its partner was standing; the run that failed came back at `703.49,1813.51`, **227 m
  away**. At that distance the partner's ghost is not spawned at all, and both scenarios need it - one to
  spawn a fresh drowner (`players[0].ghost`), the other to see the member alive in the party again. Read
  `ghost=none` plus a distant respawn position before reading anything into a death scenario's failure.

  **The cause (2026-12-07): the death screen's reload was the one load that was never pinned.** The test
  answered it as the game's own button does, `LoadLastGameInit(true)`, which loads whatever the engine takes as
  the last save. `703.49,1813.51` is not a respawn point: it is, to the centimetre, where the 11-09 suite runs
  spawned when they loaded "the newest save" before saves were pinned - the owner's own checkpoint. So the
  reload reached past the sandbox, which held only the pinned save, to a save outside it. How the engine finds
  it from a sandbox is not known, nor why it sometimes picked the pin instead (the afternoon run that passed);
  neither matters now, because `W3T_RespawnFromDeath` in `w3test.ws` reloads the pinned save by name, as the
  main menu does, and only falls back to the button's behaviour on an unpinned run. Afterwards: both
  scenarios PASS (94 s, 107 s), the member back at `500.68,1714.47`, beside where it died.

  It was worth ruling out the mod before believing that, because the correlation looked damning: every run
  before that afternoon's changes came back at ~502,1715 and passed, every run after came back at 703,1813 and
  failed. Two experiments settled it, and the first was wrong:
  - `W3T_FACTFIX=off` leaves an overshot fact alone instead of putting it back (`SetFactCorrectForTest`),
    because `FactsSet` is a remove and an add and that was the obvious suspect for disturbing engine state.
    It respawned at 703,1813 and failed anyway.
  - So both working trees were put back to the state before the change - the mod at `bf5ce21~1`, the test
    scripts stashed - and `member_death` failed there too, at the same coordinates. Not the mod. (Right, but
    the note that first stood here, "the engine's own choice of where to put a player back", was not: the
    sandbox holding one save made the unpinned-save trap look ruled out, and it was that trap by another door.)

  Keep `W3T_FACTFIX` for next time: being able to run any scenario with one half of a change switched off is
  what turns "it correlates with my change" into an answer in six minutes.
- **The first suite after that fix: 56/59 (2026-12-07), every quest, cutscene, dialogue, reward and death
  scenario passing.** The three that did not, each passed in a fresh game straight after, and why:
  - `kill_loot` (session): the first drowner's loot roll came out empty, so the test sent for a second, and in
    the long session the member's hits took about 10% each instead of about 50%; the clock ran out at 8%.
    The forwarded damage was faithful (both games read 0.90, 0.79, ...): the member's own game hit softer.
    Forced in a fresh game, the second drowner has the same 882 health and dies in the same 2 hits, so it is
    not how a second copy is made. **It was the member's fists** (found the same day). The bot swung without
    drawing anything, and the game draws for it with `GetMostConvenientMeleeWeapon` (`playerWeaponHolster.ws`),
    which answers `PW_Fists` whenever it has no target to draw against - so whether the member punched or cut
    came down to whether the game had picked the copy as its target yet. Measured with `W3T_WEAPON` forcing
    the weapon on the same drowner: fists took it to 0.90, 0.79, 0.69, 0.58 - the failing session's numbers to
    the hundredth, 10.5% a hit - while the silver sword the game itself picks against a drowner took 61% in
    one hit and killed it in two. `W3T_SwingAt` now draws what the game would draw against the monster it is
    swinging at, as a player does, and the member's LOOT line names the weapon (`weapon=`, `held=`).
  - `enemy_moves` (session): the leader's sword bandit dodged 5 times in 5.5 minutes of swings; the member
    needs 8 mirrored and saw 2. Fresh: PASS in 81 s. A monster's tree in a long session, the same family as
    the leshen that will not cast twice; not pinned down further.
  - `rider_sync` (fresh, in the suite): one 6.60 m step in a single frame as the ride ended. Not the ride: the
    rider's own STATE lines show the scenario's ending moving it by teleport - 44 m, then 9.4 m, then 7.8 m.
    Once done it got off and passed, but the scenario keeps calling it until both bots pass, and an unmounted
    rider asks for its horse: every 5 s it was mounted again (an instant mount puts the player where the
    horse is) and teleported home again. The first trip home did nothing either, a mounted player not being
    moved by a teleport. Now it gets off first, goes home once, and stays off. The copy followed each of those
    moves as it should; it was charged for one because the mod kept only the LAST jump its player's game
    reported, and a teleport followed a frame later by the 1.5 m step off the horse left `told=1.50` against
    a 6.6 m follow. `remotePlayer.ws` now keeps the largest jump heard within half a second (and its time, so
    `toldGapRide` still reads a gap correctly). After both: `jumps 0, longest frame 0.15 m, put back 0`.
- **A friend's game freezing let the member's monsters loose (2026-12-07).** The second full suite of the day
  stopped after `link_ping`: in `axii_puppet` the leader's game froze for 6.5 s (nothing in its log between two
  lines, the scenario's own clock jumping 2.0 -> 9.5, memory and GPU steady), the member's copy of the charmed
  bandit timed out at 5 s, and the scenario failed and took the session with it. A copy times out so a leader
  that stopped naming a monster does not leave it standing; a leader whose whole game has stopped is a
  different thing, like the cutscene that already holds a copy's clock. Telling the two apart took three tries,
  and `leader_stall` is what showed each of the first two was wrong:
  - `lastUpdate` keeps moving for a frozen game: the server's periodic full update (opcode 2) sets it on every
    relay, whatever the player's game is doing.
  - The movement number keeps moving too: the native client resends the last movement once a second, with a new
    number, whenever its scripts have been quiet for 750 ms (`SendTransportKeepaliveIfDue`, on its own thread),
    so a paused or frozen player stays on the server.
  - What does stop is the rate: a game's own scripts send movement about thirty times a second, standing still or
    not. `liveAt` is the last time two movement packets came less than 0.3 s apart, and a second without that is
    a silent leader, whose copies are held (capped at 30 s, as for a scene).
  - And a fourth thing let them go, found when the same scenario failed in the next full suite: the member's
    older rule that any 8 s without a monster snapshot releases every copy (`ReleaseAll`, for a leader sitting
    in a menu) ran before the copies' own hold got a say. The test's silence was exactly 8 s, so it raced that
    rule: the passing runs had last looked at 7.24 and 7.27 s of quiet, the failing one at 8.17 s, with
    `timedOut=0` - no copy timed out, they were all dropped at once. The same rule cut every cutscene hold
    short at 8 s. It now waits for the same 30 s while the leader is in a scene or its game has stopped
    (`LeaderHeld`), and the test's silence is 12 s, so every run crosses the 8 s line instead of racing it.
- **The suite after that: 60/61, and the one was the river** (2026-12-07). `ride_stall`'s imitated loading screen
  puts the rider back where its silence began; this time that was the riverbank at 479,1719, the pair landed
  1.6 m further north and the horse slid in (height 4.4 to -2.7 in 2.5 s, hardly moving sideways) and threw its
  rider. The rider is in no party in that scenario (`role=0`), so nothing of the mod moved it. What followed was
  the harness: each "mount" from the water called the horse from somewhere far off and an instant mount puts the
  rider where its horse is - -492,1968, then -1464,2200, then -1023,1306 - until the minute ran out. A rider off
  its horse in the water or 40 m from home is now put back home first, as a player would swim ashore, and the
  minute counts from when it last rode rather than from the scenario's start. Rerunning the ride scenarios then
  showed `rider_sync` had a race of its own, made by the morning's teardown fix: its watcher needs three passing
  checks in a row and only checks a rider on a horse, and a run of short legs crossed the 40 m two checks before
  the rider got off for good (45.8 m, 47.6 m, then off). The watcher now keeps a pass it has measured.
- **A scenario that does not tidy up hands the next one its mess.** `rider_sync` rode on for as long as it
  ran, leaving a leader mounted forty metres away, and `kill_loot` after it spent its whole duration swinging
  at a copy it could never reach (`hits=0 sent=0`). It returns home, dismounts and stands still after four
  legs.
- **And it followed a second late.** Measuring that turned up 366 carries of one shape over a suite run: the
  position told moved 16.7 m, 1.07 s earlier, and the body arrived exactly on it now. That second is the
  off-place timer - a slide cannot climb out of the water under a pier, so after a second the character is
  simply put where its player stands - and a player who fast-travels is not stuck, so a friend watched their
  character stand still and then snap. Its own game putting it somewhere else is now followed as soon as it is
  clear (`toldJumped`), on foot and on a horse: the ghost is at the new place in the same report, and
  `toldFollows` counts it.

Over the same imitated link, the same ride: the copy's lag behind the position it was told fell from 1.57 m to
0.56 m, the longest frame from 0.53 m to 0.45 m, and carries its rider's own speed cannot explain from one or
more per ride to none. A boat and a polymorph still slide the old way - nothing here measures either of them.

The measurements that go with the monsters, over a nest fight on 5.0.0.1090142: the longest a copy was carried
in one frame fell from 4.4 m to 1.2 m, hard snaps from one or more per fight to none (and none at all over a whole
filmed session), and bodies left standing from every one of them to none. `carried` and `animated` are m/s over
whole frames; ticks shorter than a frame are left out, since the engine has not moved the body since the last
look and counting them turns one frame's step into several times the figure. The two are kept apart because an
attack of its monster's playing here moves the body by its own root motion, which is the monster's movement and
not this world carrying the copy about.
