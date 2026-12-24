# True co-op for The Witcher 3 (Remastered): shared enemies, then quests

Witcher Online gives presence (players see each other) but every player has a separate world: their own
enemies, quests and loot. This plan adds host authority on top of Witcher Online's transport, in the order
the coop-anything playbook recommends (authority, then world/quest state, then transitions).

## Model

- **Party host is the authority** for hostile NPCs near party members. Other players mirror the host's
  enemies and send "I hit enemy N for X" claims; the host applies them and broadcasts results.
- **Each player keeps their own save.** Story state is mirrored from the host's facts (below), never pushed
  back. Leaving the party returns a player to their own world unchanged.
- **Network ids**: the host numbers enemies it shares (`netId`, per session). Messages reference netIds,
  never engine handles.

## Milestone 1: one shared enemy (vertical slice)

1. Host: every 100 ms, collect hostile NPCs within 40 m of any party member (`FindGameplayEntitiesInRange`
   around each player's position, filter `GetAttitude(thePlayer) == AIA_Hostile`, alive). For each: netId,
   template path (`GetReadableName` of the entity template), appearance, position, heading, health
   percentage, alive flag, current target (player name or none).
2. Client: for each netId, find a local twin (same template within 5 m of the host position) or spawn one
   from the template. Turn the twin into a puppet: AI off (no target, no attack), immortal locally,
   position/heading driven from host state (teleport if far, otherwise MoveTo), health bar from host state.
   Despawn puppets the host no longer reports; kill the puppet when the host reports death.
3. Client attacks on a puppet: wrap the damage pipeline (`W3DamageManagerProcessor` /
   `CActor.ReduceHealth*`) so damage to a puppet is not applied locally but sent to the host
   (`hit netId amount type`). Host applies it to the real NPC as a damage action from the remote player's
   ghost, so aggro and reactions happen on the host.
4. Host enemies attacking a ghost: give Witcher Online ghosts the player's attitude group so host AI targets
   them; damage dealt to a ghost is sent to its player (`hurt amount`) and applied to their real Geralt.

Exit test (`shared_enemy`, 2 bots): host bot spawns a drowner 6 m ahead; both bots see it (client via a
puppet); client bot applies 3 hits through the normal damage path; both log the same health after each hit
(within 2 %); host kills it; client's puppet dies within 2 s; no duplicate drowner on the client.

Kill switch: `MPGhosts_SharedEnemies` menu option; when off, everything below is inactive.

### As built (steps 1-4; exit tests pass)

Code: `scripts/local/coopEnemies.ws` in the Witcher Online fork, plus a `COOP` opcode in the client ASI and the
server.

- **Transport.** `COOP` packets carry a channel name and fields. The server keeps each player's latest value per
  channel (at most 4) and forwards it on arrival (since 2026-10-22; before, only on its 100 ms broadcast tick, which
  held a monster's attack back 0-100 ms). The tick repeats a channel nothing new came on for 100 ms, so a lost
  packet is repaired. The client passes a channel's value to scripts only when it changed.
  - `en` (leader): `epoch seq area`, hit acknowledgements `user session lastSeq`, a template table, then per
    enemy `netId template appearance x y z yaw health alive`. At most 24 enemies.
  - `hit` (member): `leader epoch session hurtAck`, then every hit not yet acknowledged as `seq netId fraction`.
  - `hurt` (leader): `epoch`, then every hit on a member's ghost not yet acknowledged, as
    `user seq netId hitReaction` plus raw damage `type value` pairs.
- **Roles.** Witcher Online's party decides: the leader of a party with members is the authority; a member
  mirrors its leader in the same area. Not in a party: nothing changes.
- **Puppets.** Twin search: same `GetReadableName()` within 10 m, else spawn from that path with `LoadResource`.
  AI is pre-empted with `CAIDoNothingAction` at `BTAP_AboveCombat` (the pattern `DogNPC.ws` uses) and given back
  on release. Movement uses the movement adjustor like Witcher Online's ghosts; health uses `SetHealthPerc`.
- **Hits.** `CNewNPC.OnTakeDamage` is wrapped. For a puppet, the damage this game computed (own stats, skills,
  crits, the monster's resistances) is sent as a fraction of max health and zeroed locally. The leader applies
  the fraction as direct damage, with the member's ghost as attacker. Fractions keep level-scaled health
  consistent between worlds. The damage processor multiplies an NPC attacker's damage by
  `damage_final_multiplier` (difficulty; 3.3x on the test save), so the leader divides it back out.
- **Monsters hurting members (step 4).** On the leader, party members' ghosts join the player's attitude group
  and become gameplay-visible, since attack tickets skip invisible non-player targets (`btTicket.ws`). They stay
  invulnerable. A `W3DamageManagerProcessor.ProcessAction` wrap records a shared monster's hit on a ghost: its
  raw damage types and values and its hit reaction, before the ghost's invulnerability zeroes them. The member
  applies them to its own Geralt with the monster's puppet as attacker, so the member's armor, Quen and
  difficulty count; a hit that lands mid-dodge misses. The same wrap stops ghosts' own AI from damaging the
  leader's monsters, since members' hits arrive as claims. The leader also collects NPCs hostile to a member's
  ghost, not only to its own Geralt. Ghost hits register even though Witcher Online disables ghost collisions.
- **Duplicates.** Hostile NPCs within 30 m of a member that match nothing in the leader's world are hidden and
  idled while the member mirrors the leader, and restored when the member leaves.
- **Kill switch.** The menu toggle is `MPGhosts_LocalEnemiesOnly`; off (the default) means shared. A new label in
  the mod's `.w3strings` is still needed.
- **Confirmed in game:** `GetReadableName()` returns the depot path (`characters\npc_entities\monsters\
  drowner_lvl1.w2ent`), and `LoadResource` spawns from it.
- **Still open:** whether `BTAP_AboveCombat` keeps every monster's combat tree idle (the drowner puppet
  followed the leader's positions); how forced-idle monsters look when hit; twin matching on real encounter
  spawns (the test spawns by script, so the member had no twin).

Tests (2026-10-18):
- `server_coop_test.py` (server channel, no game): PASS.
- `run_test.py shared_enemy`, 2 clients on one PC: PASS. The member sent three hits of 4 % after its own
  stats. Both games agreed on 0.96, 0.92 and 0.88. The puppet died about 0.6 s after the leader's kill,
  within 0.6 m of the real drowner, with no duplicate.
- `run_test.py enemy_attacks`, 2 clients: PASS. The leader's drowner, neutral to the leader, attacked the
  member's ghost. Five hits were captured and acknowledged, and the member took 560 and 588 damage from the
  first two after its own armor.
- Over real Steam between two accounts (2026-10-19; the joiner's relay in a Sandboxie box logged in to a second
  account): `movement` PASS and `shared_enemy` PASS (0.96, 0.92 and 0.88 on both sides; the puppet died with the
  leader's drowner).
- Earlier runs failed and found three bugs:
  - the NPC difficulty multiplier was applied to members' hits;
  - the leader only tracked monsters hostile to its own Geralt;
  - the test leader's invulnerability was reset on the default channel (now `AIC_Cheat`).

## Milestone 2: combat feel

Animation mirroring for puppets (attack, hit reaction, death) from host behavior events; aggro on the
nearest player; hand-off when the host leaves the area (enemies revert to local AI after 1.5 s, the OOT
True Co-op rule).

### As built (tests pass)

- **Attacks.** On the leader, a `CNewNPC.OnPreAttackEvent` wrap catches a shared monster's hit window:
  - At `AET_DurationStart` it records the animation name (`GetAnimNameFromEventAnimInfo`) under a new attack
    number, and the snapshot goes out at once.
  - At `AET_DurationEnd`, where the hit is processed, it records the animation time of the hit.
  - It also records whom the monster attacks: its target as a player's username (the leader, or the member whose
    character it is). If the target is momentarily unset, the last player it went for is kept.

  On the member, the puppet's own AI plays the attack:
  - Its idle tree is lifted for 1.1 s: long enough to start an attack, short enough not to start a second.
  - It notices the attacked player (this Geralt, or the leader's character here). If its AI holds on to another
    target, it forgets everyone first. During the window it is pointed back each tick if its perception picks this
    player again.
  - The leader's character is armed on the member's side too (player attitude group, gameplay-visible), so puppets
    can attack it. Before, it stayed `friendly_to_player` and puppets ignored it.
  - The puppet's own hits do no damage (`OnBeforeDamage`); the hit itself comes as the leader's hurt.
  - So the attack lands at the same moment and on the same player. Since later on 2026-10-21 it is also the same
    attack (next point), and since 2026-10-22 the same animation (below).

  Until 2026-10-21 the puppet was given the leader's animation through a forced `CAIPlayAnimationSlotAction`. The
  action was accepted, so `attacksPlayed` counted it, but the animation never played. The owner saw the copies
  stand still. Investigation:
  - A monster's graph (e.g. `monster_drowner_combat.w2beh`) plays attacks from its Combat state; the idle puppet is
    never there.
  - Its 'Attack' event (the AI tree's `eventStateName`) is refused there too, as are 'MonsterEnterCombat' and
    `CAIExecuteAttackAction`.
  - `attack_view` now checks what really plays: the puppet's own `OnPreAttackEvent` hit windows, each at the
    attacked player, none of its own.
- **The same attack, and spells** (2026-10-21, later the same day):
  - The leader now sends an attack when its attack task starts (a `CBTTaskAttack.OnActivate` wrap; every kind
    calls it: swings, charges, spells, signs, summons, projectiles), not at its first hit window. It carries which
    task it is, `CoopAttackId`: the task's class and attack type (its animation set), the same in every copy of a
    monster, e.g. `CBTTaskLeshyRootAttack:0`. The hit window adds the animation later. An attack without a task (a
    counter from the parry task) still goes at its hit window. The attack field becomes `task|anim`; a 0.2.0 member
    takes it as an animation name, which it doesn't use, and attacks as before.
  - The puppet may start only that task for the first 0.6 s of the window, then any (the same can be out of reach).
    It never starts a summon: what the leader's monster summons is shared. Sixteen attack task kinds decide their
    availability without `CBTTaskAttack.IsAvailable` (signs, magic, projectiles, summons, bombs, charges, ...), so
    each has its own gate wrap. A task already running isn't stopped by the gate (the tree asks again while it
    runs), and the idle tree waits until it ends (up to 6 s) with the puppet standing: a spell's loop outlasts the
    1.1 s window, and its effect comes late.
  - Aiming: the puppet's combat target selection (`CBTTaskCombatTargetSelection`) is told whom to attack with the
    game's 'ForceTarget' event, as quests do ('UnforceTarget' when a twin is released). Forgetting the others
    (`ForgetAllActors`, and per tick `ForgetActor` on this player) restarted its combat tree each time: in
    `enemy_spells` 26 of its attack tasks ended within 0.5 s for 16 mirrored attacks, and the leshen's roots never
    came. With 'ForceTarget': 1-4, and the roots come.
  - So a spell is the puppet's own: it spawns its area entity in the member's world itself, at the player the
    leader's monster attacks. Damage stays single: a projectile-like spell (roots, rocks: `Init(npc)`) names the
    monster as attacker, so the leader forwards its hits on the member's character and the member drops its
    puppet's; an area entity that is itself the attacker (`CDamageAreaEntity`, `W3DamageAreaTrigger`) is neither
    forwarded nor dropped, so each world's own area hurts the player standing in it.
  - A puppet's own `W3AdvancedProjectile` doesn't fly on a member (it goes at once): the leader's projectiles
    come as copies, and the puppet now makes projectile attacks too.
  - `attack_view` (drowner): the same task 7 of 7, the same animation 4 of 7 (the attack type is the same; the
    graph picks the variant, `monster_drowner_attack_dynamic1-3`), no attack at the wrong player. (Before the slot
    animations below.)
  - `enemy_spells` (a leshen, immortal; the leader swings at it for 6 s, then stands 11 m off for 6 s, since up
    close monsters only swing): its roots came on the member as often as on the leader (4 and 4, 3 and 3, within
    0.1-0.4 s), aimed at the leader every time, and the puppet took the same task 14-15 times of 16.
  - Which monsters cast, and where their spells are: the AI trees (`.w2behtree`, most in
    `content0\bundles\startup.bundle`) name the task classes they use.
    - The ice giant has no spell at all (plain attacks, a charge, taunts).
    - The golem tree (golems, earth and fire elementals) gates the stone smash, fire throw, projectile throws and a
      pillar arena behind abilities, distance, a clean shot and (the arena) low health. A fire golem 20 m off at 40%
      health threw fire and fireballs; an earth elemental never cast in 3-4 minutes.
    - `CBTTaskSpawnFXEntity` (effect entities, not attack tasks) is in 33 trees: Blood and Wine monsters and mages'
      specials. They sit in the branch of an attack task, so the puppet runs them with the same attack.
    - The bombardment is only the fairytale witch's, the drop from above only Shaelmaar's (`sharley`);
      `BTTaskFrostAreaAttack` is in no tree.
  - Puppets' AI stays free while their monster fights (a mirrored attack in the last 6 s), no longer only for each
    window: big monsters (golems, giants, the scolopendromorph) spend a window turning and stepping into range, and
    the idle tree at its end restarted that, so their puppets hardly attacked (a fire golem's: none in 86 windows; its
    tree asked for an attack 4 times). The gates keep the free AI to the leader's monster's attacks and moves: a
    puppet's plain animation tasks (`CBTTaskPlayAnimationEventDecorator` itself: native dodges, slams) only while a
    mirrored move waits or plays. A window lasts up to 2.5 s until the puppet starts an attack, then 1.1 s.
  - The attack a puppet may make: the leader's monster's task; for a plain swing any plain swing (the tree picks its
    attack type itself, and refusing it often meant no attack at all); after 0.6 s a plain swing as a fallback. Never
    a spell or special attack the leader's monster didn't make (a mage's puppet cast twice as many spells before).
  - Projectiles dropped from above (Shaelmaar's boulders) get no caster (`Init(NULL)`): the monster whose task spawns
    them stands in (`projectileSpawner`), so the leader mirrors them and a member mutes its puppet's own.
  - `enemy_spells` with each caster (2026-10-22, puppets' AI free; the leader's spawns / the puppet's):
    | Monster | Spells | Spawns |
    |---|---|---|
    | leshen | roots | 21 / 18 |
    | Hearts of Stone mage (`hakland_mage`) | tornado, magic coil, wind, sand cage | 2 / 3 |
    | spriggan | `CBTTaskSpawnMultipleEntities3StateAttack`, projectile | 12 / 11 |
    | scolopendromorph | effect entities, spit | 12 / 11 |
    | bruxa | scream (`CBTTaskSpawnFXEntity`) | 3 / 2 |
    | fire golem | fire throw, fireballs (attacks: 67 for 48 mirrored) | - |
    | water hag, echinops | projectile attacks (the puppet's own muted, the leader's copied) | - |
    | Shaelmaar | boulders, projectiles, dust | 5 / 0: its puppet barely acts (asked for an attack 5 times in 228 windows; since 2026-10-22 its swings play on the slot) |
    The fairytale witch (bombardment) and the base game's black mage never fought in the test spot.
  - `enemy_spells` settings: `W3T_KITE` (stand-off, 11 m), `W3T_MONSTER_HP` (its health first),
    `W3T_SPELL_ATTACKS` (the leader passes after that many, 16), `W3T_AI_FREE=0` (the old idle-between-windows).
- **The same animation, about 30 ms behind** (2026-10-22):
  - Before, the puppet's own AI picked the swing within the leader's task (a drowner's `CBTTaskAttack:1` is one of
    `monster_drowner_attack_dynamic1-3`, picked at random by its graph): 1 of 7 matched, and it started a median
    297 ms (p90 789 ms) after the leader's. The time went to the server's 100 ms tick, the hit window that named the
    animation, and the puppet's tree picking an attack.
  - Leader: an attack counts once it plays (`CommitAttack`): at its first animation event, at its hit window, or
    still running two frames later. A task the graph refuses ends at once and starts again every frame (a bear
    between its attacks made 1454 "attacks" in 150 s). The first animation event ('SyncBlend', 'SlideToTarget', ...)
    names the animation, and the snapshot goes out from that event (`HostSend`), not on the next frame. The attack
    field becomes `task|anim|time|cut`: the animation's own time when sent, and "1" once a hit cut the attack short.
  - Server: co-op state is forwarded on arrival (Transport).
  - Member: a plain swing, or an attack without a task, plays the leader's animation straight on the puppet's
    `NPC_ANIM_SLOT` through its animated component (`PlaySlotAnimationAsync`; the name comes from the new native
    `WO_ToName`). Unlike the AI slot action of 2026-10-21 this plays, in the Exploration graph too. Meanwhile the
    gate holds its own swings, also at `OnActivate`: human trees start attack tasks without asking `IsAvailable`.
    A spell stays the puppet's own task, since its effect comes from it (since 2026-10-26 throws, spits, the
    arachas' pull and charges play on the slot too, below). Any slot animation still playing stops first, and before
    a mirrored move: it would hide them (a leshen's roots came 1 time in 4).
  - Some animations have no event before the hit window (hag, arachas, endrega, bear, troll, some human swings).
    They are named only there, 0.1-0.65 s in. The puppet's own swing waits up to 0.7 s for the name. The slot
    animation then plays faster, at most twice as fast, until it has caught up (`CatchUp`), so the hit lands closer
    to the leader's. Later parts of an attack (a drowner's counter: dodge, then lunge) play on the slot as they come.
  - A hit that ends the leader's attack within 0.5 s sets the cut flag. The puppet's slot animation then stops
    (playing no animation on the slot ends the one there), so its own hit reaction shows. An attack that goes on
    through a hit goes on on the puppet too. With a hit at each attack's start, all 10 swings that were cut short
    after starting on a slot stopped on the puppet as well. The actor-action form of the slot was refused 6 times in
    7, and `GAMEPLAY_SLOT` isn't in the Exploration graph, so neither could be stopped that way.
  - If a slot attack's hit window never comes twice in a row (a graph without the slot), that monster's puppets swing
    with their own AI again (`SlotAttackCheck`).
  - Naming more swings as they start (later on 2026-10-22). What reaches scripts before a hit window was read from
    the game's animation sets (CR2W `.w2anims` in the bundles: each `CSkeletalAnimationSetEntry` holds its events
    inline). Sound, footstep and effect events, often the earliest, never reach scripts, not even through entity
    callbacks (`AddAnimEventCallback`); the attack task gets duration and generic events ('SyncBlend',
    'SlideToTarget'); enum events ('RotateEvent': at once in human swings, 0.2 s into an arachas' or a troll's) come
    only to `CActor.OnEnumAnimEvent`, now wrapped. Over 18 animation sets, the attack animations named later than
    0.15 s fell from 123 of 220 to 81 (the ice giant's 40 of them; humans', harpies' and wraiths' none).
    - A name counts only from an animation that started with the attack (its own time at most the attack's age plus
      0.35 s: some graphs start a swing before its task, a katakan's by 0.2 s; and not the animation that played
      before, still blending out), within 0.6 s, and only an attack animation (a task can start with a run). The hit
      window still names an attack nothing named.
    - Bookkeeping: a hit window belongs to the attack while its task runs, or after it if it is still its animation
      (a bear's task can end before its hit window: two attacks were counted, and the copy swung twice). Once a
      leader names animations, a copy never stands in its own swing (it swung where a bear only started a task).
    - The troll's attack task (`CBTTaskTrollAttack`: its own events only pick targets) plays on the slot too.
    - Special attacks (2026-10-26): throws and spits (`CBTTaskProjectileAttack`, `...WithPrepare`: their projectile
      comes as a copy anyway), the arachas' tongue pull and charges play on the slot too (`CoopSlotSwing`); before,
      the puppet's own AI rarely started them, so its copy stood still while the leader's monster threw or spat. Their
      animations can be named later: within 2 s (a troll's throw has no event before 1.1 s, a cyclops' ground slam
      before 1 s), from anything but moving about (no "run", "walk", "strafe", "turn", "idle", "move" unless an
      "attack"), and a late one catches up from up to 1.6 s behind. Only swings are checked for a hit window (a spit or
      a pull has none: two such checks in a row had switched the arachas' puppets back to their own AI). Names from
      events also teach pose naming, so a monster's second throw can be named by its pose.
    - Attacks in phases (3-state attacks: a troll's rage; charges): each phase that starts while the task runs (its
      animation's own time under 0.35 s) is named and sent, and a loop's restart too ("anim#n"), so the puppet plays
      start, loop and end in turn (`NextPhase`). The loop's effect (`playFXOnLoopStart`) comes with the script effects
      (below).
    - Verified with `attack_view` and `W3T_VIEW_KEEP=10` (the leader steps back to 10 m: a troll throws at 5-16 m,
      from its tree): a troll's throws named first at 1.1 s ('Prepare'), then by pose at 0.24-0.31 s, the puppet
      starting them 0.25-0.33 s in; every rock came as a copy (6 of 6); its rage played start, loop and end on the
      slot. Charges (5 m and more, facing the target, a clear line) never came in that test: monsters closed in and
      swung. An armored arachas (`arachas_lvl2__armored`: its tree charges within 5 m, every 5 s at most) charged on
      2026-10-27: its puppet started the same jump 30 ms after the leader's monster, its hit window 28 ms behind. A
      werewolf charges only as a counter-attack, after its counter dodge left it 4-12 m away (`W3T_COUNTER=4`, the
      leader hit but never killed; standing off made it circle and taunt instead): its puppet started the same charge
      104 ms behind (named 77 ms in, then caught up), its hit window 45 ms behind.
    - Script effects (2026-10-27). Effects a task plays from script never showed on a puppet that plays the leader's
      animation on its slot: a fugas' vomit (`playFXOnLoopStart`), a bite's blood as it lands (`fxOnDamageInstigated`),
      a wraith's vanishing and reappearing (the teleport tasks' `disappearfxName`, `appearFXName`,
      `additionalAppearFXName`), and whatever the generic `CBTTaskPlayEffect` plays on its monster (in 54 trees:
      Shaelmaar's digging, a bruxa, Dettlaff, the giant). The leader learns those names from each attack task that
      starts, each teleport task asked whether it may start and each effect task that plays one on its own monster,
      checks every frame which of them play on its monster (`IsEffectActive`), and
      sends that set with the attack (`task|anim|time|cut|fx`), with `!hidden` while its monster is invisible
      (`GetVisibility`: a wraith between vanishing and reappearing). The member plays them on the puppet (again when
      one ended there first: the fugas replays its vomit every 0.25 s), stops those gone, and hides the puppet
      meanwhile, moving it straight to the leader's spot. `attack_view` and `enemy_attacks` with a fugas and
      `W3T_COUNTER=4` (its vomit is a counter-attack): 5 of 5 vomits on the puppet, 14-44 ms behind. A wraith
      (`wraith_lvl1`, the leader standing off at 14 m) teleported twice: its vanishing and reappearing effects played on
      the puppet, 4 of 4, 42 ms behind; it never turned invisible. Teleports with `forceInvisible` do (the leshen's
      crows, Hym, the witches), but none came in tests, so `W3T_VIEW_HIDE=5` does what they do: every 5 s the leader's
      monster turns invisible for 1.5 s and reappears 4 m aside. A drowner's puppet hid 26 of 26 times, 13 ms after
      the leader's monster (42 ms at most), and reappeared 0-0.5 m from it (`!shown/m` in the log).
    - Attacks on the graph alone (2026-10-27): a 3-state attack whose task only raises a graph event, loops, then sets
      `AttackEnd` (a fugas' vomit; `CBTTask3StateAttack` and the subclasses that keep its `Main`) has no animation
      event scripts see before its end, so nothing could name its start or loop for the slot. The leader sends its
      event and attack type with the attack (`|event:type:0`, and `|event:endType:1` once it sees `AttackEnd` go up,
      with the end's attack type); the member sets the same behavior variables on the puppet and raises the event,
      later sets `AttackEnd` too, so the same graph plays the same start, loop and end. The puppet's graph check
      (`RaiseForceEvent`) refuses the event, also every frame for 0.3 s, yet raised unchecked
      (`RaiseForceEventWithoutTestCheck`) the graph plays it. Raised in the same frame as a swing on its slot was
      stopped, the puppet kept the swing's pose for the whole attack, so then it waits 0.1 s. To tell, both sides log
      the monster's bones 0.5, 1, 1.5 and 2 s into such an attack (`LP`, `MP`); `attack_sync.py` compares them (summed
      over 15 bones, about their centre): the puppet's against the leader's monster's at the same moment, and half a
      second apart as a yardstick. A fugas' vomit (`W3T_COUNTER=4`): 2 of 2 on the puppet, error 0.02-0.14 at all four
      moments against 0.2-0.5 for other moments, started 120 ms after the leader's task was sent (about 30 ms when no
      swing was on its slot), its end 19 ms behind. A troll's rage (`CBTTask3StateWithDistAndRot`, a 6 s loop): error
      0.24 against 2.6 half a second apart, 40 ms behind, its end 26 ms behind. Hit windows of the attack on the
      puppet's graph aren't counted as its own attacks. Charges, pulls and 3-state projectile attacks stay on the slot
      (their own `Main` moves or shoots).
    - Wolves and ghouls never fought the invulnerable test leader; with `W3T_VIEW_MORTAL=1` (hit, never killed) a
      ghoul's 8 swings and a wolf's one played with the same animation, a median 30 ms behind.
  - Pose naming, for swings with no event at all before their hit window (a bear's bite hits at 0.6 s): 0.12, 0.2
    and 0.3 s into an unnamed attack, the leader compares its monster's bones (`GetBoneWorldMatrixByIndex`, model
    space, about their centre) with each swing that monster type made before (learned from hit windows), sampled
    with `GetBoneMatrixMovementModelSpaceInAnimation` at times from 0 to 0.4 s past the attack's age. It names the
    attack when the match is clear: error under 0.5 (15 bones, metres) with the next best 2.5 times that, or the next
    best 4.5 times the best. Over 200 test snapshots of bears, trolls, arachas, endregas and katakans the rule passed
    no wrong one; a wrong one would be put right by the hit window. The bear's median start went from 604 to 257 ms,
    and its hits from 298 to 33 ms behind.
  - `attack_view` per monster, measured with `attack_sync.py`. Both games and the server ran on one PC; over the
    internet, add the network's one-way delay. Start: from the leader's attack task to the puppet's animation.
    Hit window: the puppet's first, after the leader's.
    | Monster | Same animation | Start, median (p90) | Hit window, median | Start, first slot version |
    |---|---|---|---|---|
    | drowner | 13 / 13 | 24 ms (43) | 18 ms | 25 ms |
    | nightwraith | 10 / 10 | 28 ms (46) | 24 ms | 24 ms |
    | harpy | 6 / 6 | 16 ms (28) | 24 ms | 136 ms |
    | sword bandit | 12 / 12 | 24 ms (43) | 28 ms | 56 ms |
    | alghoul | 8 / 8 | 25 ms (955) | 52 ms | 84 ms |
    | werewolf | 10 / 10 | 32 ms (163) | 47 ms | 71 ms |
    | katakan | 9 / 9 | 38 ms (165) | 67 ms | 38 ms |
    | troll | 8 / 8 | 44 ms | 22 ms | - |
    | endrega | 10 / 10 | 47 ms (177) | 176 ms | 162 ms |
    | arachas | 7 / 7 | 56 ms (135) | 96 ms | 176 ms |
    | water hag | 13 / 13 | 89 ms (160) | 108 ms | 103 ms |
    | bear | 10 / 10 | 98 ms (297) | 73 ms | 362 ms |

    The troll's row is from the run before (in the last one it stayed out of combat). The water hag's swings have no
    event before their hit window at 0.05 s, so they are named there; its catch-up keeps the hit about 0.1 s behind.
    In some runs the wolf, ghoul and troll stayed out of combat in this test (the leader's monster never attacked),
    and the cyclops lost its target.
- **Moves on the slot** (2026-10-25). Every move of the leader's monster (dodge, taunt, jump-back, parry, and the
  other animated moves of its tree: strafes, counter-attacks' first parts, fear) plays with its exact animation on the
  puppet's `NPC_ANIM_SLOT`, as attacks do: sent from the event that names it, with the animation's time (the move
  field becomes `kind:param:anim:time`), caught up if it comes late. Nothing is left for the puppet's AI to make, so an
  attack after it plays at once. A mirrored hit that dealt damage stops a move on the slot (a dodged or parried hit
  deals none), for the puppet's hit reaction. A counter-attack that came as a move first isn't started again when it
  comes as an attack at its hit window. If the slot refuses a move, the puppet's own AI makes it as before.
  `enemy_moves` (sword bandit): moves shown 7 of 12 and the same animation 3 times, a median 1182 ms late (p90 3168),
  through the puppet's AI; on the slot 26 of 26, the same animation every time, a median 18-25 ms late (p90 31-37).
- **Dodges, taunts, jump-backs, parries** (2026-10-21) were made by the puppet's own AI too, like attacks (since
  2026-10-25 only when the slot refuses the move):
  - The leader sends the kind with the move: by the task class (`CBTTaskDodge`, `CBTTaskTaunt`,
    `CBTTask3StateTaunt`, `CBTTaskJumpBack`), or else by the animation's name ("dodge", "evade", "taunt",
    "jump_back"; a nekker dodges through the plain decorator). The move field becomes `kind:param:anim`, where param
    is the dodge direction (`DodgeDirection`) or the taunt type. A 0.2.0 member takes that as an unknown animation
    name and plays nothing, as before.
  - The member lifts the idle tree as for an attack, sets the dodge direction, and repeats the game's dodge warning
    ('Time2Dodge') from 0.45 s on until the puppet dodges. Right after the idle tree goes, its `CBTTaskDodge`
    activates without the animation playing (every activation at +0.25 s failed), so it is warned again if 0.9 s
    pass without the animation. A warning while it dodges would restart the dodge (`allowDodgeOverlap`).
  - Where the move is a scripted task, wraps make it the puppet's only choice: `CBTTaskDodge.Dodge` takes the
    warning for sure, in the leader's direction, and never by itself; its counter-attack branch is off.
    `CBTTaskTaunt` and `CBTTaskJumpBack` are available only while the leader's move of that kind waits.
  - Parries (`CBTTaskPerformParry` animations with "parry" in the name; its guard and counter-attack animations
    aren't parries, and counters come as attacks): the member raises the puppet's guard, warns it ('ParryStart')
    until its parry task is up (`CanParryAttack`), then parries as `CNewNPC.OnParry` does ('parryAttackType',
    'ParryPerform'), again 0.5 s on if no parry animation started. A puppet parries only then, for sure (no chance
    roll, no counter instead). The parry task took about a second to come up, and in some tries never did.
  - Its attack tasks (`CBTTaskAttack.IsAvailable`) may start only in a mirrored attack's window, and not while a
    mirrored move waits or is under way: an attack that arrives then follows when the move is over, as on the
    leader (a parry, then the counter-attack). Dropping the move for the newer attack lost most parries, since
    the leader's bandit counters 0.8 s after parrying.
  - It stands still meanwhile: the locomotion drive took the leader's monster's dodge for a run and broke the
    puppet's dodge off.
  - A move doesn't switch the puppet's target, and neither does an attack that arrives during one (until the move
    is over): each switch (`ForgetAllActors`, or the per-tick turn back from this player) restarts its combat tree.
    In a long test session, where the puppet kept picking this player, that delayed dodges to +1.5-2.5 s and only
    30 of 53 played.
  - On a member's screen, other players' swings warn no one (a `CActor.SetAttackData` wrap): the copy dodged at
    the leader's character's replayed swings by itself. The member's own swings still warn, so a copy can dodge
    the member's blade.
  - `enemy_moves` uses a Baron's sword bandit, which dodges through `CBTTaskDodge`; the test makes it dodge every
    warning and taunt every 6 s. Each mirrored move counts once the puppet's own move animation of that kind plays
    (its `OnAnimEvent`; `IsCurrentlyDodging` is set before the animation and never for a nekker). Three runs passed,
    with 9 of 11, 7 of 8 and 8 of 8 dodges played (not counting the 0, 3 and 2 that gave way to a following
    attack), and no move of the puppet's own. In the full suite's session it passed with 5 of 6. Taunts played 3 of
    5 times in the runs that had any. With parries added the test now counts dodges only (3 of 4 of at least 8);
    parries played 2 of 4, 4 of 5, 3 of 5 and 4 of 11 in four runs.
  - A nekker (`--monster ...nekker_lvl1.w2ent`, 7 minutes): its 2 dodges played on the puppet, but the puppet also
    dodged 6 times by itself. A nekker dodges through native tree nodes under the plain decorator, which the wraps
    can't hold back; these came without any warning sent, likely as its answer to the mirrored hits.
  - Before, these moves went through the slot action and never showed. The old test missed it: a nekker never
    sets `IsCurrentlyDodging`, even when it dodges.
- **Hits in time with the swing.** Each hurt carries its attack number and hit time. The member applies it when
  its puppet's swing reaches that point (0.27-0.34 s after arrival in the test), so the member sees the wind-up
  and can dodge it. A hurt from an attack the member missed lands at once.
- **Hand-off by distance.** The leader shares only with members within 60 m; a member farther than that, or in
  another area, releases its puppets and hidden monsters immediately, and its own world's monsters take over.
  The leader's world does not simulate monsters far from the leader.
- **No finishers on puppets**, via `DisableFinishers` (killing blow) and `DisableFinisher` (living target): a
  finisher would kill the puppet outside the leader's say.
- **Hit reactions.**
  - The leader records every hit on a shared monster: who hit it and the hit reaction type. Members replay hits
    by others, since the hitter's own game already reacted.
  - The vanilla reaction needs damage dealt, so a member's own hit on a puppet keeps 0.01 damage instead of 0.
  - The forced idle tree swallows hit reactions, so a hit lifts it for 0.8 s and the monster's own AI plays the
    reaction. A puppet's own damage on a member is dropped; members are only hurt by the leader's hits.
- **Effects of monster hits** (bleeding, poison, stagger, knockdown) travel with the hurt as effect types. The
  member's own immunities and resistances decide whether they take hold.
  - Effects put straight on a target, not through a hit (2026-10-27), never reached members before: a fugas' vomit
    burns or poisons (`AddEffectCustom` in its loop), a charge staggers, many swings add a critical effect as they
    land (`ApplyCriticalEffectOnTarget`), a wraith's aura blinds anyone near it. The leader wraps
    `CActor.AddEffectCustom` and `AddEffectDefault`; one a shared monster puts on a member's ghost goes as a hurt of
    its own, `type:duration:add:mul` among its effects and no damage (the same effect on the same player at most
    once a second; a wraith's blindness lasts 3 s). The member adds it with that duration and value, unless it is
    dodging. `enemy_attacks` with a fugas: its burning reached the member twice and took hold (`EI_Pass`); a
    nightwraith's blindness aura reached the member standing 7 m away 14 times in `attack_view`.
  - A puppet's own effects on others are dropped in a member's world (`DropsPuppetEffect`: its aura, a task of its
    own), since the leader's come forwarded; its effects on itself stay.
  - Damage over time on a ghost was never sent, so that a burning member doesn't burn twice (the effect ticks in the
    member's own world). Ticks a task deals itself (Shaelmaar's tornado around its digging: `SetIsDoTDamage`, the
    causer a task, not an effect) now go as hurts too.
  - The effect a hit plays on its victim (`fxOnDamageVictim`: a fugas' fire, sand, sparks) rides with the hurt as
    `fx:name` and plays on the member's Geralt as it lands (`EventDamageInstigated`, wrapped). Not seen in a test
    yet: the fugas' fire comes with its vomit, which deals no hit.
- **Other players' signs.** Witcher Online replayed only the casting gesture on a remote player's copy, so nobody
  saw another player's signs.
  - Now each cast also creates the sign's own entity at the copy, only to play its effects: no projectile, no
    damage, no slowing trap. It appears 0.4 s in.
    - Igni: the fire cone. Aard: the wave. Axii: its cast and throw effects. All are removed after 3 s.
    - Yrden: the trap as the sign draws it (`CreateTrap`). Rune entities sit on a circle with one in the middle,
      on the ground where it was cast, at the caster's range. They fade out after the caster's trap duration or at
      their next Yrden.
    - Quen: its cast effect is empty in the game's template. What shows is the lasting shield on the copy
      (`lastingEffectUpgNone`/`Upg1-3` by the caster's `S_Magic_s13` level). It is up exactly while the caster's
      own shield is.
    - Whenever the caster's Quen plays its hit burst (`quen_lasting_shield_hit`: a hit on the shield, or the hit
      that breaks it) or the exploding shield's impulse (`lasting_shield_impulse`), the copy plays it too. A shield
      that runs out fades without a burst, as in vanilla.
  - Each player's snapshot carries what the copies need (fields 73-79):
    - 73: their Quen shield is up (`HasBuff(EET_BasicQuen)`). A Quen-absorbed hit plays no hit animation, so
      `lastHit` can't stand in for it.
    - 74: the sign of the last cast, recorded when the cast succeeded. `GetCurrentlyCastSign()` at snapshot time
      can differ: once, a cast while knocked into the water arrived as the previous sign.
    - 75-76: the last Yrden's range (with the Gryphon set's scale) and trap duration, read from the sign entity
      after `GetSignStats` (added getters, the fields are protected).
    - 77: the last Quen's shield level.
    - 78-79: how often their Quen's hit burst and impulse started. The sender polls its own effects every 50 ms.
  - From a game without these fields (an older version), the copy falls back to this game's own Geralt: Yrden's
    range and duration, Quen's level, and the shield goes down after this game's own Quen duration.
  - A cast is marked when `W3PlayerWitcher.CastSign` succeeds. Key presses (`OnCastSign`, `AltCastSign`) are no
    longer marked: they reach `CastSign` a few frames later through the combat action buffer, so each cast was
    sent twice, the first time before its sign was known. Casts started another way, like the test bot's, were
    never sent.
  - `sign_visuals` checks all five through `IsEffectActive` and the Yrden rune count (2026-10-20).
    - The member fights the leader's drowner, because out of combat Axii doesn't go off.
    - Screenshots show Igni's fire, Aard's wave and Yrden's runes at the copy, as in the caster's own window.
    - Axii's and Quen's lasting effects are faint at the test's 640x360 shots, in both windows.
- **Effects of members' hits** travel the other way (Igni's burning, Aard's knockdown, bombs):
  - The member reads them from its hit after the damage processor added them, and sends them with the claim, or
    alone when the hit did no damage (Aard).
  - The leader adds them to its applied hit, processed even without damage, so the monster's own resistances
    decide.
  - Damage over time stays in the member's world: its effect ticks with the member's skills and the ticks are
    claimed. On the leader, damage over time from a ghost is always dropped.
  - See Open questions: in the test games no status effect takes hold, so only the messages are verified.
  - A member's hit carries its hit reaction (2026-10-28; `r:<type>` among its effects, which an older leader takes
    for no effect): the leader's monster reacts as hit there, a heavy blow heavily and a burning tick not at all
    (every claim was a light hit before), and other members' copies replay that. `member_combat` swings heavily once
    a round: the leader applied 2 heavy hits.
  - Effects a member puts straight on a puppet, not through a hit (2026-10-28), stayed in the member's world: Axii
    confuses (and staggers) its target with `AddEffectCustom`, Yrden slows whoever stands in it, 0.1 s at a time.
    A member's Axii dazed only its copy, while the leader's monster went on attacking. The `AddEffectCustom` and
    `AddEffectDefault` wraps now send each one this player put on a puppet and that took hold, as an effect-only
    hit with its length (`type:seconds` among the hit's effects; the leader adds it with that length, its monster's
    resistances decide). Ones added while a damage action is processed are left out (they go with that hit). The
    same effect on the same puppet goes at most every 0.5 s, lasting at least 0.6 s, so Yrden's slowdown holds
    while the monster stands in it and ends shortly after. Axii's puppet skill (`EET_AxiiGuardMe`, a human fights
    for the caster) stays in the caster's world. `member_combat` now also casts Axii and Yrden: their confusion,
    stagger and slowdown went to the leader alone, and the leader's drowner was confused and slowed (each kind is
    recorded as it takes hold: the next hit, a burning tick too, ends Axii's confusion within a second, so a 1 s
    check missed it).
  - The leader's world decides which effects show on a copy (2026-10-28): one of the member's own on it that the
    leader's monster doesn't have, resisted or already ended there, goes after a second (not forced). The copy had
    stayed dazed by the member's Axii while the leader's monster, hit by a burning tick, fought on. Only with a leader
    that lists its effects (a newer version: it sends its own with `hz`). `member_combat`: 5 dropped.
  - A member who hit a shared monster is its killer when the copy dies (`Kill` with this player as attacker), so
    the kill's experience comes as for its own kill, wherever it stands. Before, as for anyone's kill, only within
    20 m of it (`ShouldGiveExp`). `shared_enemy` logs it.
- **Status effects on the leader's monster show on its copies** (2026-10-28). Before, a copy showed only the hit
  reaction: when the leader set its monster on fire, knocked it down with Aard or froze it, members saw it standing
  as before. The leader now lists its monsters' effects that show (`CoopShowsEffect`: burning, frozen, knockdowns,
  staggers, ragdoll, blindness, Axii's confusion and its slowdown, immobilized, paralyzed, tangled, poison, bleeding,
  Yrden's and frost slowdown, Moon Dust) with its script effects, `!e<type>:<seconds>` each (the length as applied),
  sent at once when the list changes. The member puts each on the copy with that length (`AddEffectCustom`, source
  `W3CoopShown`, the copy as its creator) and takes it off when it leaves the list, not forced, so a knockdown's
  animation finishes as it would. One the member's own hit put there already stays as it is; their damage over time
  on the copy is dropped like any not the member's, and a released twin loses them.
  - `enemy_effects`: the leader gives its immortal drowner burning, knockdown, frozen, blindness, confusion and
    bleeding, 6 s apart. All five the drowner took (it refused bleeding) were on the copy a median 23 ms later
    (max 32 ms) and were taken off 26 ms after they ended there. Screenshots show the copy burning, lying knocked
    down and frozen in ice, as the leader's drowner.
- **Other players' bombs and crossbow bolts** (2026-10-28). Witcher Online showed only the throw or aim animation
  on a remote player's character; the bomb, its explosion and the bolt were seen by the thrower alone. Each player's
  game now sends its own bombs (`W3Petard.ThrowProjectile` with this player as owner: the item, where it left the
  hand, where it goes) and shots (a projectile this player fired, caught by the projectile wraps: its template,
  start, target, angle, speed and range; a shot at a bone goes to that bone) on a channel of its own, `pt epoch n
  {seq kind what from to angle speed range}`: those of the last 1.5 s, at once. Once none is left the message goes
  out empty, so that a stale one never plays for a player who comes near later. Every other game near that player
  throws a copy from their character there: a bomb from its own inventory item (`GetDeploymentItemEntity`, the
  character its owner), a shot from the template, as for monster projectiles. A copy's hits are dropped everywhere
  (the attacker a player's character, the causer a throwable or projectile): the real ones reach the leader as the
  thrower's claims, and their effects show on the copies through the leader's monster (above). Blocked abilities
  (Moon Dust, Dimeritium) are not damage, so a copy exploding at the leader's monster blocks them there too.
  Cluster bomblets (an alchemy skill) spawn only in the thrower's world.
  - `member_combat` now also throws a Dancing Star and shoots a bodkin bolt at the copy: both hits were claimed and
    applied (the bolt for 56 of 882 health), and the leader's game threw a copy of each (6 of 6 in a longer run, none
    failed) whose damage it dropped. The leader's screenshots show the copy's fire burst at its drowner.
  - Test gotcha: an immortal monster drained to nothing lies unconscious, and bolts pass it by (`CanCollideWithVictim`);
    the burning ticks claimed in `member_combat` drained it within seconds, so its leader now heals it below half
    health. A bolt also stops at once if it starts inside its shooter.
- **Matching an encounter that exists in both worlds.** Unmatched local hostiles near a member are hidden and
  idle. When the leader's copy of one appears, the member's own monster is found (same template, within 10 m),
  shown again and made the puppet. No duplicate is spawned.
  - Real encounter (`real_encounter`, 2026-10-19). Both bots teleported to the nearest active monster nest from
    the map pins: `lw_nest_ep1_poi_31_mp`, 1 km from the save.
  - Each world's own encounter spawned 5 nekkers (`nekker_lvl5_customize_ep1`). On the member all 5 bound as
    twins: none spawned, none left visible beside them.
  - When the leader killed its 5, the 5 puppets died within half a second.
  - Test setup: after the 1 km teleport, the bots wait 6 s for the navigation mesh, then stand on a walkable spot
    near the nest. A raw offset from the pin was a cliff edge, and the member kept sliding 30 m down, so puppets
    were released and rebound each time. They also return to the spot if they fall through the ground.
- **Movement.** Puppets slide to the leader's positions with the movement adjustor (a 0.15 s slide per frame
  toward the latest 10 Hz snapshot, a teleport beyond 12 m). While sliding they walk and run on their own legs:
  - The member estimates how fast the leader's monster moves from successive snapshots.
  - It sets the puppet's gameplay move speed (`SetGameplayRelativeMoveSpeed`) and direction, as Witcher Online
    does for horses: 1 (walk) up to 2 m/s, 2 (run) up to 4.5 m/s, 3 above.
  - The speed is 0 when the monster stands, while a mirrored attack plays, and when no snapshot came for 0.5 s.
  - The monster's behavior graph picks its own walk or run animation. No engine patch was needed.

  Measured as stride: a foot's swing along the facing, relative to the pelvis (or torso) of the same pose, over
  1.5 s windows while moving. Skeletons without `l_foot`/`r_foot` use the bones nearest four points at foot height
  around the body. `puppet_walk` (2026-10-19, 2 clients on one PC; leader's monster vs member's puppet, and the
  largest momentary gap):

  | Monster | Leader's stride | Puppet's stride | Largest gap |
  |---|---|---|---|
  | drowner | 1.48 m | 1.42 m | 1.73 m |
  | wolf | 0.83 m | 0.74 m | 0.75 m |
  | nekker | 1.76 m | 1.42 m | 1.33 m |
  | ghoul | 1.48 m | 1.12 m | 0.91 m |
  | endrega worker | 1.05 m | 1.17 m | 0.52 m |
  | cave troll | 1.13 m | 1.04 m | 0.46 m |
  | werewolf | 2.60 m | 2.42 m | 1.17 m |

  With locomotion off (`puppet_glide`, slide only) the puppets' strides were 0.11 m (drowner; its leader's
  1.42 m) and 0.12 m (nekker; 1.75 m).
  - Human enemies work the same way. A Baron's bandit
    (`gameplay\community\community_npcs\nml\regular\baron_bandit_strong_sword.w2ent`) passes `puppet_walk`:
    leader's stride 1.25 m, puppet 0.91 m. It circles and sidesteps before closing in, and its puppet follows
    within 0.36 m. `crowd_npc` templates (bandit, Skellige pirate, Nilfgaardian squire) spawned alone stand idle
    in combat, so tests need a community template.
  - Leaps show a gap until the next slide catches up: a nekker's 9.8 m leap gave one 9.8 m sample, and the
    next was 0.4 m. The test therefore fails only on a gap above 3.5 m that lasts a second.
  - Tried and dropped: moving puppets through the AI (`CAIMoveToPoint` at `BTAP_Emergency`, as cutscenes do). The
    forced move never moved a puppet, with or without `enterExplorationOnStart`, and the gaps grew to 8 m.
  - `GetRelativeMoveSpeed` and `GetVelocity` read 0 for monster NPCs even while they run, so speeds come from
    positions.
- **Other moves** are mirrored like attacks: dodges, jump-backs, taunts, fear, parries, shots, and wraith and
  wyvern moves.
  - Capture: these behavior-tree tasks share `CBTTaskPlayAnimationEventDecorator`. The leader wraps its
    `OnAnimEvent`, which carries the animation's name, and sends each new animation (or a restart) as
    `moveSeq`/`moveAnim` with the enemy. Attack and hit-reaction tasks keep their own paths.
  - Playback (since 2026-10-25): every move plays with the leader's animation on the puppet's slot, as attacks do
    (`SlotMove`); before, dodges, taunts, jump-backs and parries were made by the puppet's own AI (above) and the rest
    went through the slot action, which plays nothing.
  - Moves faster than the 10 Hz snapshots collapse into the newest. (The leader now also sends a move from the event
    that names it, so a new one goes out at once.)
  - `enemy_moves` tells the leader's monster every 2 s that an attack is coming, as the game tells a target.
    Moves seen on the leader and played on the puppet (2026-10-19), none refused:

    | Monster | Moves |
    |---|---|
    | nekker | `c_dodge250_2`, `c_dodge250_3` |
    | werewolf | `monster_werewolf_dodge_b01` |
    | wolf | `wolf_taunt_02` |
    | cave troll | `monster_cave_troll_taunt_1` |
    | Baron's bandit | `man_npc_sword_1hand_taunt_7_left`, `..._8_left` |

    A drowner that keeps attacking never dodged.
- **Attacks of other enemy types:** `enemy_attacks --monster` passes with a Baron's bandit (4 sword swings
  mirrored, 3 hits landed), a nekker and a cave troll. A wolf mirrored 40 attacks but then chased the Novigrad
  citizens around the test spot, so its second hit on the ghost never came.
- **Projectiles** (arrows, bolts, spit, boulders, fireballs: everything derived from `W3AdvancedProjectile`).
  - Capture: the leader wraps the class's four shoot functions. A shared monster's shot is sent with the enemy
    for 1.5 s: projectile template, start, target, angle, speed and range.
  - Playback: members create the same projectile at the same spot with the puppet as caster, damage and effect
    zeroed, and shoot it the same way.
  - Damage: the hit arrives as a hurt from the leader, and a puppet's own damage is dropped anyway.
  - `enemy_projectiles` (2026-10-19): Baron's bandit with a bow (2 arrows copied, 1 hit landed on the member),
    with a crossbow (bolts) and a poison arachas (venom). A tailed endrega only fought in melee.
  - Shots faster than the snapshots collapsed into the newest (the arachas fired 8, and the member saw 2); each shot
    now goes out with the next frame's snapshot: Shaelmaar's rain of rocks (2026-10-27, at 40% health) came 187 for
    187.
- **Summons.** A summoned creature is a hostile NPC near the leader like any other, so the leader collects it and
  members get a copy. Verified 2026-10-28: `enemy_summons --monster ...lessog_lvl1.w2ent` (the leader swings at the
  leshen for 6 s, then stands off at 11 m for 6 s, in turn: up close it only swung, 140 times in 5 minutes) summoned
  wolves (`wolf_lvl1__summon`) after 3 minutes; 4 s later the leader shared 3 of them and the member had 3 wolf
  copies. A Novigrad guard who joined the fight was collected and copied too. A puppet never starts its own summon
  task (its gate, above).
- **Not done:**
  - Shaelmaar's swings play on its puppet now (2026-10-27, `attack_view`: 12 of 12 with the leader's animation,
    0.26-0.58 s late: its swings show nothing before a RotateEvent or their hit window, and its two shoulder swings
    look too alike early for pose naming). At 40% health (`W3T_MONSTER_HP=0.4`, the leader standing off at 12 m) it
    also digs in and shakes the ground (`CBTTaskTornadoAttack` with a 3-state animation, which reaches the puppet as
    moves, 20-30 ms behind; its tremor effects 42-50 ms behind), confusing and hurting everyone near it (with the
    member its target in `enemy_attacks`: 6 confusions and 22 damage ticks reached the member), and rains rocks
    (99 of 99 and 187 of 187 copied). Its charges (7-16 m, moving slowly) never came. The puppet's AI had also
    swung on its own during the digging; a plain swing no longer stands in for an attack whose animation came to the
    slot as moves. The fairytale witch and the black mage never
    fought at the test spot, not even hit (`W3T_VIEW_PROVOKE`) or with a leader that can be hit; the offset spawns
    of two bosses (Dettlaff, the toad) weren't tried;
  - moves that are not behavior-tree tasks (scripted encounter animations);
  - (hit reactions, best effort at first: one of two mirrored hits showed `IsInHitAnim` in the 2026-10-19 test.
    Measured again 2026-10-28 with `W3T_REACT_HITS=16 run_test.py reactions`, light and heavy hits in turn while the
    drowner attacked: the leader's drowner flinched at all 16 and its copy at the same 16, none other, a median 50 ms
    after the leader's (max 76 ms; `attack_sync.py` matches LR/MR to each hit).)

Tests (2026-10-19, 2 clients on one PC):
- `enemy_attacks`: PASS. The puppet started all 5 attacks, and the member took 1735 damage in 3 hits.
- `handoff`: PASS. Puppets were released 2.8 s after the member went 120 m away, and mirrored again 2.0 s after
  it came back.
- `reactions`: PASS. Both of the leader's hits were replayed (one showed a hit animation), and the bleeding hit
  reached the member with its effect.
- `twin_match`: PASS. The member's own drowner became the puppet; no duplicate.
- `shared_enemy`: PASS.

The tests confirm each attack and reaction was accepted by the AI. That the animations look right has to be
checked by eye.

## Milestone 3: quest progress

The Witcher 3 drives quest conditions from the facts database (`FactsAdd`, `FactsQuerySum`,
`FactsRemove`) plus journal states. Host broadcasts fact writes (re-entrancy guard on apply), and a snapshot
diff on join; clients apply them in a session layer so their own save only keeps them if the player saves
while in the party (decision for the owner). Dialog choices are already synced by Witcher Online's party.

Exit test: host bot sets a quest fact and advances a journal objective; client bot reads the same fact value
and objective state; a third bot joining late gets the same snapshot hash.

### As built (journal and facts; tests pass)

- **What can be captured.** `FactsAdd` is a native import, so scripts cannot wrap it, and quest graph fact blocks
  write to the facts database without any script involved. So facts are read from the database itself (below).
  The journal is reachable from scripts: the native journal reports every quest and objective update to the
  HUD (`CR4ScriptedHud.OnQuestEvent` / `OnQuestObjectiveEvent`), including the quest system's own.
- **Facts sync.** The client ASI reads the engine's facts database, without hooks, on the game thread when a
  script asks:
  - **Finding it.** The facts natives reach the database as `game->systems[1]` (`FactsQuerySum`: `mov rax,[game];
    cmp [rax+0xFDC0],1; mov rax,[rax+0xFDB8]; mov rsi,[rax+8]`). The client finds that code by a byte pattern and
    takes the global and both offsets from the matched bytes.
  - **Layout on 5.01**, found by probing with a known fact, a before/after memory diff and node dumps:
    - the facts map is at `+0x58`, with the fact count at `+0x64`;
    - its nodes come from one pool, `[+0x68, +0x80)`, with node size `0x28` at `+0x74` and free slots linked from
      `+0x78` via `+0x20`;
    - a node (pack 4) has the key text at `+0x00`, the key size at `+0x08`, the entries at `+0x0C`, the entry
      count at `+0x14` and the link at `+0x20`;
    - entries are 24 bytes, with the int value first.
  - **Safety.** Every read is guarded. If the used slots don't add up to the map's fact count, nothing is reported
    and sync stays off; a different game build disables it instead of misreading it.
  - **Sending.** `WO_FactsBaseline()` records every fact's sum when a save is loaded (8,078 facts on the test save,
    under a millisecond). `WO_FactsPage(40)` returns the facts changed since then, a page per call in turn. The
    leader sends a page every 0.5 s on `fx`, so a late member gets all pages.
  - **Applying.** Members raise a fact to the leader's sum with `FactsAdd`, never lower it, so a member who is
    further along keeps its value. Fact expiry is ignored: all entries are summed.
- **Journal sync.**
  - Every game records those updates by unique tag with the latest status.
  - The leader sends the session's list (up to 48 entries) every second on a `jr` channel. A changing tick makes
    a member that joins later get the list too; the client passes on unchanged state only once.
  - Members apply only forward changes: inactive, then active, then succeeded or failed; never backwards, never
    from one outcome to the other. Objectives are found by tag through the quest hierarchy, because
    `GetEntryByTag` does not find an objective that is still inactive in this game.
  - Tags can contain spaces; the client restores `*` to spaces in co-op fields.
- **Other quest progress in co-op.** Shared monsters die in both worlds, so their death facts are written in
  both. Witcher Online's party already syncs dialogue choices. What a quest *pays* is shared too, since
  2026-12-05 (below): mirroring an entry's state never ran the graph that would have paid for it.
- **Main and optional alike.** Nothing here reads a quest's type: `GetActivatedOfType('CJournalQuest')` and
  the walk through each quest's phases cover main quests, side quests, contracts and hunts the same way
  (`BuildJournalIndex` contains no call to `GetType()`). That was an argument from the code until 2026-12-05;
  `quest_side` now plays one instead. It makes the leader find an active quest whose `GetType()` is Side,
  MonsterHunt (a contract) or TreasureHunt - never Story or Chapter - and do the four things a playthrough
  does to it: focus it, start an objective, finish that objective, take the reward. The member joined 10 s in
  and had all four 0.93 s after the leader finished: the same Side quest focused ("CG: Innkeepers" on the test
  save), its objective at `JS_Success` rather than merely started, and the 90 crowns. It fails outright if the
  save has no optional quest to offer, naming the kinds it did find, so it cannot pass by testing a main quest
  quietly.
- **Save policy.** Mirrored journal states are applied to the member's world and kept if the member saves. The
  member's quest graph may later move the same entries itself; only forward changes are mirrored, so nothing is
  ever undone.

Tests (2026-10-19, 2 clients):
- `quest_sync` PASS. The leader activated an inactive objective before the member joined. The member joined 15 s
  later and had the objective, at the same status, 2 s after joining.
- `facts_sync` PASS. A fact set before the member joined arrived 1 s after joining, and one set afterwards 1 s
  after it was set. A fact the leader's game had changed by itself came along too.

## Party: scenes, dialogue and tracking

Cutscenes and dialogue scenes are not started in sync. Each player's scene plays when their own quest
reaches it, so players at the same quest point see it at about the same time. Forcing a scene to play in
another world would bypass that world's quest graph. Within a scene:

- **Choices** (Witcher Online): the leader's pick is selected for followers in the same dialogue within 8 m.
  The leader sees "waiting for party" until followers reach the choice.
  - Witcher Online dropped the pick when a follower had not reached the choices yet. It now waits up to 20 s
    for matching choices.
  - Its choice matching never matched choices without a play-go chunk, because "None" was compared with "none".
  - It compared a choice's looks (icon, disabled, chunk), so any two questions with the same number of plain
    answers were alike. Since 2026-12-24 the words decide; see "Where two games must agree" below.
- **Skips:** the leader's line and cutscene skips (`SSST_Skip`) are replayed by members in the same scene
  (same scene path). Members' own skips stay local.
- **Tracked quest:** the leader's tracked quest and highlighted objective go out with the journal list,
  immediately when they change. Members follow when the leader changes them, for quests active for them;
  in between, a member can track something else.

- **Following the leader** (2026-10-30). A member left behind when the leader fast-travels (another region, or
  200 m or more between two samples a second apart) gets a Yes/No dialog (`ShowUserDialogAdv`, answered through
  `CR4GuiManager.UserDialogCallback`) once the leader's new place held 3 s and the member is free: alive, not in
  combat, a scene, a menu or another dialog; dropped after a minute or if the member is already within 100 m. Yes
  dismounts and travels as Witcher Online's `teleport` command does (a teleport in the same region, a world change
  otherwise). Test `follow_travel`: the leader went to a signpost 310 m away; the member was asked 6 s later ("BotA
  traveled 309 m away. Travel to them?", the game's own [ENTER] Yes / [ESC] No dialog, which pauses the member's
  game), answered yes and stood at the leader's spot. Other tests answer no. Not in a release yet.

Test `dialog_sync` (the bots drive the HUD dialogue module directly, inside a scene name set for the test):
the leader tracks two quests in turn, skips twice, and picks choice B; the member reaches the same choices 6 s
later. PASS: both tracking switches followed, both skips replayed, and the pick was applied 2 s after the member
reached the choices.

## Shared quest rewards (2026-12-05)

A member's journal was moved forward by the leader's, but `ActivateEntry` only writes the entry's state: the
quest graph that would have paid for it never ran there. So a member followed a quest to "Succeeded" and was
paid nothing at all - no experience, no crowns, none of the items. Nothing in the mod touched rewards.

- **Where they all pass.** `CR4Game.OnGiveReward(target, rewardName, rewrd)` is the one place every reward in
  the game is handed over, whichever quest, scene or discovered place pays it, so that is what is wrapped. The
  leader records the name and sends it; a member calls `theGame.GiveReward(name, thePlayer)` for it.
- **The name, not the amount.** `OnGiveReward` gets the reward's raw definition and scales it there: by the
  level difference, the difficulty and whether this is a second playthrough. Sending the *name* lets each game
  work the reward out for itself, so a member ten levels below its leader earns what its own level earns, with
  its own crown multipliers and its own items - rather than a copy of the leader's figures.
- **What the leader haggled it to travels with it.** Picking "I want more coin" does not change the reward, it
  sets a multiplier on the player (`SetRewardMultiplier`, from `hudModuleDialog.ws`), which the reward handler
  reads and then takes off again. That dialogue was not the member's, so without carrying the figure a member
  is paid the plain sum for a quest its friend talked the price up on. The leader reads the multiplier before
  the game's own handler can clear it and sends it with the reward (and whether it is on the crowns or on the
  items); a member sets it on itself only when it is not 1.0, and the game's handler clears it as usual.
- **Only to a player.** The same event pays rewards into chests (`mq1011_2_chest`, `mq2008_reward_in_chest`).
  Those are skipped: each world has its own chest, and the member's would not be the one that was opened.
- **Only from after it joined.** A member baselines on the leader's reward counter the first time it hears one,
  and again whenever the leader restarts or the party changes - so leaving and rejoining does not pay it for
  what the leader finished while it was away. Replaying the rewards of an hour it was not there for would pay
  it for someone else's journey. The exposure is the one second between joining and the first journal list: a
  reward paid in that second is not shared.
- **Never twice.** Both players working through the same quest at their own pace both finish it, and each game
  pays its own player. A reward this game has handed its own player within the last ten minutes is not paid
  again from the leader's list (counted as `rewardsOwn`). Ten minutes is long enough for two players finishing
  the same quest apart, short enough that a reward which can be earned again - a horse race - still pays. A
  member that reaches the same quest point in its own world much later can still be paid a second time; the
  model is forward-only everywhere, and paying twice is better than withholding what a player earned.
- **On the wire.** No new channel: the rewards ride with the journal list on `jr`, as `rewardSeq rewardCount
  {seq name}` after the entry list, and the leader forces the next list out at once rather than waiting its
  second. The last 8 are resent with every list, so a lost packet costs nothing and the sequence numbers stop
  a resend from paying twice. (14 of the server's 16 co-op channels are in use; this needed none.)
- **Only the leader pays out.** As with the journal and the facts, this goes leader to member. A member's own
  quest completions are not sent back: its leader is playing the world, and its own graph has already paid it.

Test `quest_reward` (2026-12-05, 2 clients): three rewards from the game's own `rewards.xml`, all level 0 so
no level scales them, and only the middle one pays crowns, which is what makes the member's crowns say exactly
which rewards reached it. `mq1041_1_pro_soldier_ending` before the member joined, `hr204_regular_reward` while
it was in the party, `mq3009_saving_reward` paid by the member itself first and by the leader six seconds
later. The leader also haggles the shared one to double before taking it, as a dialogue choice does, so its 90
crowns become 180 on both sides - which is the figure that says the multiplier crossed with it. PASS: the
member ended with **xp +100, crowns +180, the saddle +1, the pre-join schematic +0 and its own rune +1** -
`applied=1 own=1 haggled=1`. The shared reward reached it **0.76 s** after the leader was paid (0.55 s in
an earlier run without the haggling), which is the journal list's own second.

### Quest progress did not reach a member standing apart (2026-12-05)

Building the above turned up a gap older than it. The journal, the facts and now the rewards are all stamped
with the leader's **epoch** - which run of its game is speaking - and every handler refuses a message whose
epoch does not match. That epoch was learned in one place only: `OnSnapshot`, the enemy snapshot, *after* its
own check that the leader is in this area and within the 60 m the worlds share monsters within. A member that
had never been inside that range while in the party therefore had `leaderEpoch == 0` and dropped every journal
list, every fact page and every reward - and a member whose leader reloaded while the two were apart lost all
of it until they stood together again. Nothing in the suite caught it because the bots start on the same spot.

Monsters are the part that needs the two players close; a quest is not. The epoch is now taken before that
check and the check still guards the monsters below it.

Test `quest_far` (2026-12-05, 2 clients): the member teleports 120 m away **before** joining and stays there,
so its game never learns the leader's run from close quarters, and the leader is then paid a reward and sets
a quest fact - the facts channel carries the same epoch, so it is measured rather than assumed. Measured on
one build: with the old order the member sat at `applied=0 crowns +0` for the remaining 4.5 minutes of the
run; with the new one it was paid **crowns +90, the item and the fact 0.61 s** after the leader, at 120.7 m.
The test fails outright if the member is within 70 m, so it cannot pass by standing too close.

### The compile check that let it through

The first three runs of this were wasted on a harness fault worth writing down. On a script fault the game can
compile the mods, **disable them** (`Enabled=false` for each in the sandbox's `mods.settings`), write no error
report, and exit as though all were well - so `compile.sh` said "no compile errors", and the runs after it sat
at the startup movies for seven minutes with no bot and nothing saying why. The game never shows the
"Compilation Errors" window that `w3run.py` watches for. `sandbox.py`'s `mods_refused()` reads those lines
back; `compile.sh` now fails on them and `run_test.py` names them per bot. (The fault itself was in a throwaway
patch script, which applied only the first replacement in each file and wrote the rest of its own markers into the source.)

## Two games doing the same thing, and watching a friend's cutscene (2026-12-05)

Following a friend into a cutscene was built in November and left **off** by default, with a one-line reason:
the member plays the leader's scene against its own save, so whatever that scene sets gets set twice. That was
never measured, only feared. `scene_safe` measures it, and the fear was right - it just was not really about
cutscenes.

The member in that test does the same quest step its leader has just done, a second behind, while watching the
leader's cutscene. On the build before this change it came out with **a fact holding 10 where both games held
5**, and with the leader's reward paid on top of the one its own game had paid. Nothing about that needs a
cutscene: two players reaching the same step within a second or two of each other is an ordinary afternoon of
co-op. The cutscene only makes it certain, because a followed scene pays out on both sides at once. So the
option was hiding a fault in the sharing itself.

Two things were missing, one on each side of the ordering.

- **A reward this game pays for itself, moments after its leader's copy arrived.** `GaveRewardItself` already
  covered the other order: this game got there first, so the leader's copy is dropped (`rewardsOwn`). The
  reverse had nothing, and crowns and items cannot be taken back out of a pack once they are in it - so it has
  to be refused rather than undone. The `OnGiveReward` wrap now asks `SkipOwnReward` first and returns without
  calling `wrappedMethod` at all when the leader's copy of that same reward was paid here inside the same
  ten-minute same-step window the other direction already used (`rewardsRefused`, `SameStepWindow`); it clears
  the reward multiplier itself, since the handler that would have done that is not going to run. The cutscene
  case that found this lands a second or two apart, but a member normally trails its leader through a quest by
  minutes, so a window cut to fit the cutscene would have left the ordinary case paying twice - and two
  different answers to the same question would make the outcome depend on nothing but which game got there
  first.
- **A fact both games raised.** "Forward only" looked safe: a fact goes up to the leader's sum and never down.
  It is not, because the two **add up**. The member's own 5 on top of the 5 mirrored from its leader is 10, and
  neither game has done ten of anything. So the mod now keeps, per fact, how much of the sum here came from the
  leader rather than from this game's own play (`factShareIds`/`factShareVals`, 64 of them). What it aims at is
  `max(the leader's sum, this game's own)` - the further along of the two, which is what mirroring progress
  means - and it gets there by adding the difference as before when the total is short, or by `FactsSet` when
  the total has overshot (`factsCorrected`). `FactsSet` is a remove and an add, so a fact's separate entries and
  their timestamps go with it, which is why that branch is only reached when the sum is actually wrong.
  The share is dropped whenever the leader's run changes or the party does, so a leader reloading an earlier
  save can never pull a member back to it: with no share recorded, every unit counts as the member's own.

With both in place the option is **on** by default. `scene_safe` forces the hard order rather than leaving it
to the join timing - the member waits until the leader's fact and the leader's reward are both in its own game
and only then does the same step itself - so each run puts both fixes on the line.

### Where a mod option's default actually lives

Setting the option to `true` in `modWitcherOnline.xml`'s preset changed nothing, and the test caught it: it
reads `FollowCutscenesOn()` in a fresh game before forcing it on, and failed with `the option's own default in
a fresh game: false`. The sandbox stored no value for it either, so nothing was overriding anything.

`bin\config\r4game\user_config_matrix\pc\*.xml` declares the **options panel**: which vars a group shows, how
each is drawn, and what the group's *presets* set when a player picks one. A preset is not a default. The
default an option reads before anyone has touched it comes from `bin\config\base\*.ini`, which is where
vanilla keeps `AutomaticFinishersEnabled=true` and the rest - and `bin\config\config_description.xml` lists
`base\` as a **folder**, not a file list, so the game loads every ini in it and a mod can add its own. Hence
`witcher/bin/config/base/modWitcherOnline.ini`:

```
[MPGhosts_Main]
MPGhosts_FollowCutscenes=true
```

The section is the group id the scripts pass to `GetVarValue`. `deploy.py` already ships the whole
`witcher/bin/config` tree, so nothing else had to change. Worth knowing because the failure is silent: every
other option in that group happens to default off, so the preset and the real default agreed and nobody had
ever had reason to find out which one was being read.

Measured on one build (2026-12-05, 2 clients). The member waits until the leader's reward and the leader's
fact are both in its own game, then does the same step itself:

| | before | after |
|---|---|---|
| the fact both games raised | **10**, and it stayed 10 | **10 for 1.03 s**, then 5 |
| what the member was paid | the leader's 90 crowns **and its own 90** | 90, once (`refused=1` in the same instant) |
| the leader's other fact, which the member never had | 3 | 3 |

The two are not fixed the same way on purpose. Crowns and items are refused as they are handed over, so the
pack never holds the second copy at all - there is no putting that right afterwards. A fact can be put right,
and is, on the leader's next page about a second later. Nothing a player sees doubles; a quest condition read
inside that second would read high, which is the honest remaining cost and is written here rather than
papered over.


## Many monsters at once (2026-10-28)

The leader shared at most 24 monsters; a member hides its own monsters the leader doesn't share, so in a bigger fight
some were invisible to the member while they fought the leader. `enemy_crowd` spawned 24 drowners around the
member's character: the member copied all 24 and both games kept full speed, and the leader's snapshot was at most
2.7 KB (about 110 bytes a monster). The limit is 48 now (as many as its search finds near each player); with 40
drowners all 40 were copied, the snapshot was at most 3.8 KB, and both games kept full speed. The server and the client read each datagram into 8192 bytes, and co-op messages are sent whole, so one
over 8 KB was cut; that takes nearly every monster in the middle of an attack with effects and a projectile in the
air at once. Both now read up to 64 KB (`server_coop_test.py` sends a 20 KB message through the server). The Steam
relay already took 64 KB.

## A member on horseback (2026-10-28)

Monsters go for a rider's horse. In the leader's world a riding member sits on Witcher Online's horse for remote
riders, which Witcher Online keeps out of gameplay (`SetGameplayVisibility(false)`): the leader's drowner made that
horse its target and then stood by it, 0 attacks in 3 minutes (`mounted_fight`), so a riding member could not be
hurt at all. Now, while a party member rides, the leader shows its horse to gameplay; a shared monster's hit on it
goes to the member as a hurt (the horse here takes none), and a swing that strikes both the horse and the rider in
the same moment lands once (a hit on the horse and one on the rider, same attack, within 0.1 s; two rocks of a
volley still both land). `mounted_fight`: the drowner attacked the riding member, 2 swings struck horse and rider,
and the member took 2 hurts.
- A hit on the horse lands on the member's own horse (2026-10-30; an `h` entry with the hurt), as a hit on a ridden
  horse does in the game: it panics and can throw its rider, the rider's health untouched. `mounted_fight`: both hurts
  on the horse, the member's health stayed at 5965.
- The horse is a target only while ridden: once its rider got off it stayed visible to gameplay, so the leader's
  monsters kept going for it where it was left, and their hits went to the member on foot. `mounted_fight` now has the
  member get off and walk 6 m away: the drowner went for the member, a hit landed on it on foot, none on the horse.

## A member's death (2026-10-28)

A member killed by a shared monster gets the game's own death screen and loads its last save, as in single player
(Witcher Online has no death handling). `member_death` (the member joins with little health and no immortality, the
leader's immortal drowner kills it, the death screen's respawn loads the save) found:
- The party, the co-op state and the monster copies survive the load: about a second after the member is in the
  world again it is in the party, with its copy of the leader's drowner.
- Witcher Online keeps the dead member's character in the leader's world through the load, and the leader's
  monster went on hitting it: 11 hurts piled up in the 40 s of death screen and loading, and landed together as the
  member respawned (5965 health down to 249), so it died again at once, over and over.
- Now the leader leaves a dead member's character alone (it is disarmed: out of gameplay sight and friendly, by the
  member's own snapshot field `isAlive`), sends no hurts for it and drops those still waiting, and a member drops
  any that arrive while it is dead. In the test 1 hurt was dropped, the member respawned with 5140 health and
  fought on.
- The leader's death needed nothing new (`leader_death`): its game pauses on the death screen, so its snapshots stop
  and members let go of its monsters 8 s later (their own take over); after the leader's respawn its new monsters
  are shared again, and the member stayed in the party throughout.

## Presence on 5.01: horses, chat, emotes (2026-10-28)

Witcher Online's own presence features, first tested on the port with `horse_ride` and `social`:
- **Riding.** A rider's copy sits on Witcher Online's horse for remote riders
  (`dlc\dlc_mpmod\data\entities\horse_vehicle.w2ent`, appearance from the rider's menu choice), which slides after
  the rider's position: 0-0.24 m apart within a second, also in a party (screenshots show it drawn).
- **The horse left behind.** Witcher Online hid that horse when its rider got off, so others never saw a player's
  horse standing (reported by the owner). Each player's game now sends where its own horse stands while not ridden
  and within 100 m (`coop hz seq 1 x y z yaw`, or `hz seq 0`, on change and every 2 s; the count makes each one new,
  since the client passes a channel's message on only when it changed). The others keep the horse in sight there,
  following the real one when it wanders, and hide it again on `0` or after 5 s without word. A horse made this way
  loads its rider's AI when the rider mounts it (as Witcher Online's own spawn does), so the rider still sits on it.
  The server keeps up to 8 co-op channels per player (was 4: a leader already used en, hurt, jr, fx). `horse_ride`:
  the rider gets off and walks 6 m away; the watcher sees the horse where it was left within 1 s, the rider 6 m off.
- **A player's own effects** (2026-10-28). Witcher Online showed nothing of them: a burning or frozen player looked
  as always to the others, and a knocked-down one stood. Each player now sends its effects that show (the same set
  as for monsters, `type:seconds` each, `-` for none) with its horse's place on `hz` (`hz seq flag x y z yaw
  effects`, the horse fields zero without one): at once when they change. The others put each on that player's
  character as long as it lasts there (source `W3CoopShown`, the character its creator, so its damage over time is
  dropped like any a player's character deals), and take it off when it ended (not forced). `player_effects`: the
  member burns, is knocked down, frozen and poisoned in turn; on the leader all four were on its character and
  ended with it, and screenshots show the fire, the knockdown and the frozen look.
- **Trading** (2026-10-28, `trade`). Witcher Online's own trade works on 5.01: the leader offered a Dwarven spirit to
  the member through its item popup and price slider (10 crowns), the member's game showed the offer and accepted
  it; the leader had one spirit less and 10 crowns more, the member one more and 10 crowns less. The bot answers the
  popups as they open (`w3test.ws`), so how they look is not checked.
- **Versions** (2026-10-30). Each player's W3Coop version (`CoopVersion()`, which `build_package.py` checks against
  the version it packages) goes last in its `hz` message; a player near running another one, or none (older than
  0.3.1), is named on screen once per version, in a party or not. `version_check`: same versions, nothing for 10 s;
  then the leader sent 0.0.9 and both were told. A player near that sends snapshots but no `hz` for 15 s runs an
  older W3Coop, or the host's server is older (4 co-op channels drop the newer messages, `hz` among them): it is
  named on screen with that advice once (not while dead or loading: then its game sends nothing). `version_check`
  then has the leader stop sending `hz`: the member was told 21 s later.
- **Party members' health** (2026-10-30). Witcher Online already shows the party on the HUD's companion bars
  (`updateCompanionIcons`: names, the leader marked, portraits and the health each snapshot carries, every 0.25 s).
  A second writer to those bars, added the same day, only fought it and was reverted. `party_hud`: the member's
  health went to 60% and 30%, the leader's party HUD showed each; screenshots show the bars.
- **Chat and emotes.** A chat line showed over the sender's copy within 0.2 s; a wave and a bow played on it
  0.17-0.18 s after they were made (Witcher Online resets the emote number to -1 once played; the number played
  stays as `prevEmote`).

## Latest suite (2026-10-28)

`run_suite.py`, two game clients on one PC, 27 scenarios: 26 passed in the full run (a session of 20, then 7 in fresh
games); facts_sync didn't start because the leader's game crashed while loading (an access violation before any
script ran) and passed when run again. Since then member_combat and player_effects had test fixes (casting Axii and
Yrden from 3 m; the cleanup ends a Quen shield that kept the next scenario's burning off) and pass, also against the
installed 0.3.1 build (shared_enemy, enemy_attacks, member_combat, enemy_effects, sign_visuals, player_effects,
trade, enemy_crowd, member_death). Over real Steam the suite last ran 2026-10-20 (16/16, the scenarios of that day).

| In the session | | Fresh games | |
|---|---|---|---|
| see_each_other, movement, horse_ride, social, trade, player_effects | PASS | quest_sync, dialog_sync, real_encounter, attack_view | PASS |
| shared_enemy, enemy_attacks, reactions, twin_match, encounter_mismatch, handoff, puppet_walk | PASS | facts_sync | PASS on the rerun |
| enemy_projectiles, member_combat, enemy_effects, sign_visuals, enemy_spells, enemy_moves, enemy_crowd | PASS | member_death, leader_death | PASS |

## Verification (2026-10-19, all milestones)

`run_suite.py` with two game clients on one PC; every scenario is pass/fail by the in-game bots.

| Scenario | Local | Real Steam, two accounts (`--steam-box`) |
|---|---|---|
| see_each_other | PASS | PASS |
| movement | PASS | PASS |
| shared_enemy | PASS | PASS |
| enemy_attacks | PASS | PASS |
| reactions | PASS | PASS |
| twin_match | PASS | PASS |
| handoff | PASS | PASS |
| quest_sync | PASS | PASS |
| dialog_sync | PASS | PASS |
| facts_sync | PASS | PASS |
| puppet_walk | PASS (stride: leader's drowner 1.34 m, puppet 1.57 m) | PASS (1.42 m, 1.54 m) |
| enemy_moves | PASS (nekker dodge `c_dodge250_2` mirrored) | PASS (the same dodge) |
| real_encounter | PASS (5 nekkers at a real nest: 5 bound as twins, all died with the leader's) | PASS (3 bound, 2 spawned where the member's world had fewer; all died) |
| enemy_projectiles | PASS (bow bandit: 2 arrows copied, hits landed) | PASS |
| member_combat | PASS (real sword swings, Igni, Aard; forwarded effects added) | PASS |
| sign_visuals | PASS (Igni fire and Aard wave active on both sides) | PASS |

Latest runs (2026-10-20, after sign visuals): 16/16 over real Steam. Locally, 15 of 16 passed in the full run;
enemy_moves failed once (its nekker never paused attacking to dodge) and passed twice after a test fix. The 4
scenarios that share that spawn code were rerun and passed. Also passing: `server_coop_test.py` (server
co-op channel, no game) and `relay/selftest.py`. Over Steam, every run joined the host's lobby through the second
account, and traffic flowed both ways.

## First real session: two players, two PCs (2026-10-31)

The owner hosted W3Coop 0.3.1 and a friend joined from another PC over the internet: the first run outside the
test harness and the first on two machines. The connection held, they formed a party (through the console
commands below, the menu being empty), shared monsters, and damage was registered in both directions. What the
friend reported, with what the code says about each.

- **The player menu is empty, so nobody can join a party.** Walking up to the other player and interacting opens
  Witcher Online's radial menu with no entries at all ("Join party", "Trade", "Emotes", "Play Gwent"). Nothing in
  the mod's own screens offers another way in, so without a console the party, and with it everything a party
  does, is out of reach. These two got in through the console and played on from there.
  - The entries are inventory items (`wo_joinParty`, `wo_trade`, `wo_ride`, `wo_chat*`, `wo_emote*`, `wo_morph*`,
    category `potion`) defined in `dlc\dlc_mpmod\data\items\wo_def_items.xml` inside the DLC bundle, which
    `dlc_mpmod.reddlc` mounts together with `data\items_plus\` and `data\gameplay\gui_new\` (a Scaleform mounter).
    `client.ws createMenu` builds a `CInventoryComponent`, adds those items and opens `CR4ItemSelectionPopup` with
    `selectionMode = EISPM_RadialMenuSilverOil`; `anno.ws OnConfigUI` fills the Flash array `repair.grid.player`.
    The same menu carries trading, the emotes and chat wheels, riding along and the Gwent invite, so all of those
    are out of reach too.
  - So an empty menu means either the item definitions are not loaded (then `AddAnItem` adds nothing) or the
    Remastered UI no longer renders that popup the way the mod fills it. The ghosts and their appearances come
    from the same DLC and do show, so the DLC itself is mounted; the owner's settings also have
    `DlcEnabled_dlc_mpmod=1`. That points at the Flash side, which fits Remastered having rebuilt the UI (the same
    reason Gwent between players is off).
  - Workaround shipped to the two players meanwhile: `w3coopParty.ws` adds the console commands `coopjoin(<leader>)`
    and `coopleave()` (the game's console needs `-debugscripts`). Witcher Online's own `teleport(<player>)` works
    the same way.
  - **Why it is empty, settled 2026-11-01** (`player_menu`, which adds the menu's entries to an inventory of its
    own, exactly as `createMenu` does, and counts what came back): `wo_joinParty=0, wo_trade=0, wo_ride=0,
    wo_emote1=0, wo_chat1=0`, while a plain game item in the same breath gives 1. The menu is empty because **its
    items do not exist in this game**, not because the UI fails to draw them — `AddAnItem` adds nothing. So the
    DLC's item definitions never load. What is known about that:
    - The DLC's bundle is readable: the mod's ghost entities come from `dlc\dlc_mpmod\data\entities\...` by exact
      path and do appear, and `DlcEnabled_dlc_mpmod=1` is in the settings.
    - The engine still knows `CR4DefinitionsDLCMounter` and `definitionXmlFilePath` (both are in witcher3.exe), and
      the mod's `dlc_mpmod.reddlc` points that mounter at `dlc\dlc_mpmod\data\items\`.
    - Remastered's own DLC item definitions sit at `dlc\<name>\data\gameplay\items\` (and `...\items_plus\`),
      one folder deeper than the mod's. Putting a copy of `wo_def_items.xml` there as a loose file under the DLC's
      content folder changed nothing, so loose files are not read there (or the path is not the whole story).
    - Likeliest remaining explanation: the mounter enumerates the folder through the bundle's `metadata.store`,
      which this DLC's was built for 4.04; loading by exact path still works, enumerating does not. Testing that
      means repacking the bundle with a 5.x index, which needs a cooking tool this project does not have.
    - **Everything cheap has now been tried (2026-11-02), and the items still do not load.** In order: the DLC is
      registered and enabled (`GetDLCManager().GetDLCs` lists `dlc_mpmod(available=true enabled=true)`), so its
      descriptor was read; the definitions manager itself has nothing for the items (`GetItemCategory` returns
      `None`, no localisation key, no icon, while a real item answers fully), so this is not about creating items
      but about defining them; a loose copy of the XML in the DLC folder at the official path does nothing; a loose
      copy in the mod's own `content\gameplay\items\` does nothing either, so the scan is not over the file system;
      a hand-written bundle (the format is simple: 32-byte header, 320-byte entries, data at 4096-aligned offsets,
      CRC32 of the uncompressed bytes — `make_bundle.py` writes one that reads back correctly) placed in a mod
      folder is not read, because a folder's `metadata.store` is what says which files exist; the engine's `-loose`
      switch makes the game fail to start; and `-rebuild-store`, which does rebuild `content\metadata.store`,
      covers only the game's own content folder — with the hand-written bundle in `content\content0\bundles\` it
      wrote a 24-byte stub instead (restored from the backup in `work\backups\stores-2026-11-02`, and the game
      starts normally again).
    - So the remaining route is a `metadata.store` of our own, which is a cooked index (magic `\x03VTM`, a string
      table of bundle names, file paths and directory components, then cross-referenced tables) — reversing and
      writing it is the one thing left, and it is a real piece of work. Until then the menu's other entries
      (emotes, chat, morphs, riding along, the Gwent invite) stay out of reach, which is why the party and trading
      were moved to the game's own dialog instead.
  - Fixed: interacting with a player now asks in the game's own message dialog ("Join <name>'s party?", then
    "Trade with <name>?" and "Leave <name>'s party?" for someone already in your party), which this build renders
    correctly — the follow-the-leader
    offer already proved that. No Flash content of the mod's own is involved. `party_invite` drives the same entry
    point the interact key does and checks the dialog was asked, the party formed, and that interacting again
    leaves it. The radial menu stays reachable with `coopmenu()`, which also reports whether the menu's entries are
    items this game knows at all (`AddAnItem` returning nothing would mean the DLC's item definitions never
    loaded), and `cooptrade()` trades with the nearest player meanwhile.
- **The leader's monsters died for the leader, but their copies stayed standing, stuck in a walking animation, and
  could not be looted.** Not reproduced by the harness, where copies die with the leader's monster every run.
  - The leader keeps a dead monster in its snapshot for 4 s (`deadAt`) so members see the death, and drops a
    monster nobody has seen for 3 s. A member releases a puppet as soon as it is missing from a snapshot:
    `ReleasePuppet` destroys a spawned copy and gives a local twin its AI back.
  - Snapshots stopping altogether is already handled (`ReleaseAll` after 8 s without one), and a monster dropped
    from a snapshot is released on the next one, so neither leaves anything standing. What is not handled is the
    copy **outliving its own death**: `KillPuppet` takes its AI away and kills it, but the kill can fail to take in
    the member's world (the monster is immortal there, as encounter and quest monsters often are until their quest
    allows it, or it only drops unconscious, which this project has seen before with drowners). The copy is then
    dead in W3Coop's books and skipped by every update, alive and AI-less in the world, and holding the pose it had
    — the reported standing monster in a walking animation. It cannot be looted because it is not dead, and a
    spawned copy carries no loot of its own anyway. `ReleasePuppet` also returns early for a puppet it believes
    dead, so nothing ever gives the body back its AI.
  - Two safety nets added, since the exact trigger is still unproven. A copy killed here that is still alive 2 s
    later is let go: a spawned one is destroyed, a local twin becomes this world's own monster again with its AI
    back (`FreeStuckPuppet`, counted as `puppetsFreed`). And a member drops a puppet no snapshot has named for 5 s
    (`puppetsTimedOut`). Both write a line to the sync log, so the next session says whether either fires in real
    play. Staging the first one in a test did not work: W3Coop's own kill passes `ignoreImmortalityMode`, so a copy
    made immortal in the member's world dies all the same, and nothing was left standing. `puppet_timeout`
    therefore tests what it can — the leader goes silent (`muteHost`, now checked inside `HostSend`, which every
    snapshot goes through) and nothing of its monsters may be left in the member's world.
- **The caster's hand gesture is missing: the sign's effect shows for both players, but the other player's
  character does not play the casting animation.** Looked into on 2026-11-01, and neither of the obvious causes
  holds: `sign_anim` plays each of the fifteen animation names Witcher Online uses on a ghost and the game knows
  every one of them (a made-up name in the same list returns false, so the probe means something), and `sign_cast`
  shows the cast reaching the other side — the leader's `lastSignTime` is recorded by the `CastSign` hook and the
  member's record of it carries `lastSign` and `castSignType`.
  - **Settled 2026-11-02: the gesture does play.** With the mod itself logging when it queues a gesture and when
    the ghost starts one, four casts gave four gestures, each with the animation its state calls for
    (`man_geralt_ignii_front` out of combat and unarmed, `man_ger_sword_ignii_front_lp` in combat with steel
    drawn). Every earlier reading of "nothing happens" came from the instrumentation itself: one patch to
    `remotePlayer.ws` put a statement above the function's `var` declarations, which WitcherScript refuses, so the
    mod's scripts did not compile at all for several runs — and nothing in those runs logged anything, which is the
    tell. `sign_cast` now counts gestures (`signGestures`) and fails unless at least two played, so a regression
    would show. What the report then comes down to is timing or framing: the gesture is under two seconds and
    starts when the snapshot arrives, a little after the sign's own effect. A gotcha for the next attempt:
    `CastSignSpecific` bypasses the mod's hook, so a test must cast through `CastSign`, as the sign key does. The effect is W3Coop's own work and is tested (`sign_visuals`);
  the gesture is Witcher Online's, queued on the ghost in `remotePlayer.ws` when the snapshot's `lastSign` changes,
  by animation name (`man_ger_sword_ignii_front_lp`, `man_geralt_quen_front_sword`, and so on, with branches for
  in and out of combat and for the held item). The hook that sets `lastSign` (`@wrapMethod(W3PlayerWitcher)
  CastSign`) is still the game's own cast path on this build, so the likeliest cause is those animation names not
  existing on Remastered, which fails silently. No test covers the gesture.
- **Monsters lost their sounds, and their attacks make no sound.** Copies are driven by slot animations
  (`PlaySlotAnimationAsync`), and, as noted under the attack work, a slot animation's sound and footstep events
  never reach scripts. Likely the same cause; not confirmed.
- **Each player sees their own world's NPCs, so traders and others differ.** The owner could not see NPCs the
  friend could. This is by design: only the journal, the quest facts and dialogue choices are shared, so anything a
  player's own quest state decides (who stands where, who has moved on or died) stays their own. The owner's read
  is right that only sharing the whole save state would make the worlds identical, which is not what this design
  does. Note that a member does hide its own hostile NPCs within 30 m while in a party (`SuppressUnmatched`), but
  that cannot hide a trader: the search is `FLAG_Attitude_Hostile`.
- **Damage both ways was registered**, in both directions, and is not among the problems.
- **The time of day differed between the two games.** A member's clock does follow its leader's
  (`SetGameTime` when they are more than 90 s apart), but only while the leader is near enough to be in the
  member's near-player list and in the same region: the clock comes from the full snapshot (`day`, `hour`,
  `minute`, `second`), and the global player record, which carries a player across regions, has no clock in it.
  Apart, each world runs its own clock and they drift, and meditation jumps one of them. Fixed: W3Coop's own
  presence message (`hz`, every 2 s, no range limit) now carries the sender's clock as a field of its own, and a
  member sets its clock to its leader's when the two are more than 90 s apart, wherever either of them is
  (`FollowLeaderClock`, counted as `clocksFollowed`). `clock_sync` puts the leader 300 m away, out of reach of
  Witcher Online's own sync, and moves its clock a day and a half on; the member's must follow.

## Sounds: what a copy does not play (2026-11-04)

The base game plays its own hit sound (`cmb_play_hit_light`/`_heavy`, `CActor.ProcessHitSound`) **only when no hit
animation played** - otherwise the sound rides the animation. A copy almost never plays a hit animation: measured
with `enemy_sounds` (`IsInHitAnim` in the second after each hit of the test's own), a sword-wielding human answered
6-7 of 7 hits with one, its copy 0-3; a drowner 5 of 7, its copy 1. So on a member's screen a hit on a copy often
landed in silence, which is what the friend reported ("no attack sound", "his own hits landing"). `HearHit` fills
exactly that hole: a frame after the hit, if neither named sound is active and the copy is not in a hit animation,
the copy plays the sound the base game would have. It fired 3-6 times per run in both cases. The earlier reading
that drowner copies were already at parity was that net's own doing, not evidence that nothing was missing.

The swings themselves are fine. `SoundIsActiveAny()` cannot judge that on a human (it stays true the whole fight,
with one onset at the start), so the scenario runs in two parts - first the monster's swings at the ghost with no
hit of ours to turn it around, then our own hits - and samples sound per bone (`r_weapon`, `l_weapon`, `head`,
`torso3`, `pelvis`). Leader and copy come out the same: 6 of 6 attack windows audible against 5 of 6, the same
bones sounding.

## A party member in a cutscene (2026-11-05)

Cutscenes cannot be shown to both players: a scene starts at a named input (`PlayScene(scene, input)`), the inputs
are arbitrary per scene (`AboutPainite`, `NephriteFound`, ... in `mq6005_geralt_oneliners.w2scene`), and a running
scene does not tell scripts which one it is in, so a member cannot be told where to start the same scene. What a
cutscene does to the fight is fixed instead.

The presence message (`hz`) carries a last field: whether that game is in a cutscene or dialogue
(`IsDialogOrCutscenePlaying`, `IsInNonGameplayCutscene`, or the scene the tests name). It is sent at once when a
scene starts and ends, because the loop stops ticking while one plays. Then:

- the others are told once ("X is watching a cutscene");
- the leader leaves that member's character alone exactly as it leaves a dead member's: `ArmGhosts` stops arming
  it, which also puts everything back by itself when the scene ends. Changing the monsters' attitudes directly did
  not reverse - the monster never went back to the character afterwards;
- the hits queued for them are dropped, and the monsters fighting them are told to forget them, because a monster
  in mid-fight keeps the target it has even once the character is disarmed;
- they are noticed again a beat (0.3 s) after the scene ends, in the leader's own tick so the character has been
  armed again by then. Without that the fight never resumed: the monster stood with a target it could no longer
  see;
- a member in a scene is not named as a silent player, and while the *leader* is in one its copies are held
  instead of going stale after 5 s.

`cutscene_wait` covers it: the member says it is in a cutscene while the leader's monster is on it; nothing may
reach it while it watches, and the fight must resume afterwards. Two things the test had to learn: a hit already
in flight when the scene starts is not a hit sent into it, and the first hit after the scene lands in the same
tick the scene ends.

## Who is missing from the other world (2026-11-05)

"Missing interesting NPCs" is the visible part of the two worlds keeping their own quest state. What the engine
offers for telling people apart was measured first, on the 43 actors standing around the bots in Novigrad:
`HasInteractionScene()` is **false for every one of them**, none is a `W3MerchantNPC`, and `GetReadableName()`
answers with the entity template's path, not a display name. So the path is the identity: anything that is not
under `community_npcs` or `crowd_npc`, not a monster, not a horse and not another player's character. Where the
bots stand, that rule picks out four people - all of them characters of the Blanka theatre quest
(`q305_theatre_ticket_man`, `q305_theatre_helper`, `q305_actor3_rich_man`) - out of 43 actors.

The leader sends them as `np` every 2 s (at most 12, within 30 m of a party member's character). The member's game
answers by name: who of them its own world does not have within 40 m, counted (`peopleMissing`) and named on
screen at most once a minute, labelled with the last part of the path ("anabelle"). Generic names match loosely,
so the count under-reports rather than invents. `npc_match` covers it: a person only the leader has must be named,
and the name must disappear once that person stands in the member's world too.

Two traps found doing it, both of which crashed the game:

- **asking the world who stands nearby from inside the message pump faults the game.** The list is only written
  down when it arrives; the comparison runs in the member's own tick, where the mod does all its other queries.
- **pushing a freshly built `Vector(...)` into an array faults the game.** `heardSpots.PushBack(Vector(x, y, z))`
  killed the member a second after it joined, in every scenario, not only this one; building the position in a
  local first and pushing that is fine. The mod assigns Vectors to locals everywhere else, which is why this had
  never shown up.

**Standing them here (2026-11-06).** The report became a fix: the people the leader lists and this world does not
have are stood here too, so both players see the same street. They are a sight only - tagged `W3CoopMirror`, out
of gameplay (`SetGameplayVisibility(false)`), invulnerable, friendly, no hit animations - because the conversation
belongs to the player whose quest it is, and a figure that could be walked up to but not talked to would be worse
than an empty street. At most six stand at a time, and each goes as soon as the leader stops listing them, as does
all of them when the party ends or the member leaves the leader's world (`ReleaseAll`).

The matcher ignores anything tagged `W3CoopMirror`, and so does the leader's own list: without that, a figure
would answer for the person it stands for, the miss would clear, the figure would be removed, and the whole thing
would flicker once a second.

`npc_match` covers the full cycle: a person only the leader has must be named, stood here, and taken away again
once the leader's person is gone.

## A character that ends up somewhere else (2026-11-05)

The known bug below (a member's character in the leader's world fell off the Novigrad pier and the monsters fought
it in the water) now has a guard: if it stays more than 3 m away, or 1.5 m off in height, from where its player
says it stands for a second, it is put there (`moveEntity`, `putBacks`). Diving is excluded, as Witcher Online's
own 200 m teleport excludes it.

**This one is not covered by a test, and that was not for want of trying.** The engine ignores `Teleport` on a
character the movement adjustor owns - it never moves - and when the member itself jumps 15 m, Witcher Online
snaps the character over at once, so the gap never lasts the second the rule waits for. The pathological case was
physics holding the character below a pier, which the harness cannot stage. The counter is there so a real session
can show whether it ever fires.

## Waiting for someone's cutscene (2026-11-07)

A party member walking into a cutscene is now offered to the others as a question - "X is watching a cutscene.
Wait for them?" (dialog id 731104) - asked once per cutscene of theirs, only to players within 60 m who are free
to answer (alive, not fighting, not in a scene of their own, no other window open).

**Yes does not pause the game, on purpose.** Pausing would be the obvious way and it can strand a player: nothing
that could let go runs while the game is paused, since timers and ticks stop with it (the harness notes the same
thing about an open dialog stopping the bot's own loop). So waiting holds the character still in a world that
keeps running - `BlockAllActions('W3CoopWait')` - and the hold is let go when their scene ends, when something
attacks this player (fighting beats waiting), when their game goes quiet for ten seconds, when they leave the
party, after three minutes, or on death. `cutscene_wait` asks that nobody is left waiting once the scene is over.
"Something attacks" is a living enemy within 40 m: `GetHostileEnemiesCount()` goes on counting the dead and copies that
were taken away, and until 2026-12-24 that ended a member's wait 34 ms after it said yes.

## The leader being behind on a quest (2026-11-07)

The journal sync only ever accepted progress: a status from the leader that was further back than this game's was
dropped without a word. But the leader's world is the one everybody is playing in, so a quest this player has
finished can stand unfinished around them, with the people and the state that go with it. The member's game now
says so once per quest, with the journal's own title ("Q309 Novigrad Under Control 2" in the test), counted as
`questsBehind`. `quest_behind` covers it: the leader starts a quest its save has not begun, the member finishes
that same quest (learning which one from the sync itself), and the report must follow.

## What "the same world" would really take

Making a member's world equal to the leader's means their quest state, not their journal: quest phases live in the
quest system, which scripts cannot set. That is worth stating as evidence rather than as a claim, because it is
the one part of a shared playthrough that no amount of work in this mod can reach (checked against the game's own
scripts, 2026-12-05):

- `CQuestGraphBlock` (`game/quests/blocks/questBlock.ws`) is an **empty** import stub. Scripts can supply the
  graph with *conditions* and *functions* it calls (`game/quests/conditions/`, `game/quests/functions/`); there is
  no exported way to enter a block, leave one, or ask which one is running.
- `CJournalManager` exports exactly one function that writes anything: `ActivateEntry`. Everything else is a
  getter. So a phase's *journal entry* can be activated - and is, because mirroring an objective with
  `activateParents` activates the phase above it - but that is the journal's display state, not the graph's
  position.
- `CJournalQuestPhase` has no setter of any kind.
- Nothing else reaches it either (checked 2026-12-07 across every `import` in the game's scripts): the only
  quest-related ones are the journal classes, `AddQuestLootContainer`/`DeleteQuestLootContainer`,
  `IsQuestPinType`, `UseInteriorsForQuestMapPins`, `ActivateQuestBonus`, `CQuestScriptedCondition` (a
  condition the graph calls *into* script) and `CR4QuestDLCMounter` (mounts a DLC's quests at load). None
  starts, stops or moves a quest.

What *does* move a member's own graph is facts, and those are synced: W3 quest graphs gate most of their
transitions on fact conditions, so a member working through the same quest advances for its own reasons as the
leader's facts arrive. That was an argument until 2026-12-07; `quest_graph` now plays it (below, "A member's own
quest graph, measured"). The gap that remains is a quest whose next step waits on something other than a fact -
a dialogue the quest graph itself starts, mostly - which a member reaches by having that conversation itself.
The only honest way to close it is for the member to play the leader's save, which is a file transfer, and the
pieces of that are now measured:

- a save is about 1.5 MB (`AutoSave_*.sav` in the test saves), so base64 over the wire is roughly 2 MB;
- the transport is UDP datagrams relayed by the server (`DatagramSocket`, 64 KB buffer), where co-op channel
  messages are forwarded on arrival and repeated for a tenth of a second against packet loss. A file needs its
  own acknowledgements and retransmits on top of that - the channel's repeat is not a delivery guarantee;
- there is room for the channel now: the server allowed **eight** co-op channels and the mod uses exactly eight
  (en, hit, hurt, jr, fx, hz, pt and np, the last added 2026-11-06), so the next one would have been dropped in
  silence. The limit is 16 as of this change, which needs the host's server to be the newer one; the mod uses
  twelve of them now (`lt`, `sc`, `jn` and `dm` came after), and a channel the server refuses is named in
  its log instead of going nowhere in silence (2026-11-14);
- the member's client would have to write the received file into its own saves folder and the player would load
  it from the normal menu. Writing into a player's save folder is where this stops being a code question.

So the transfer is buildable - a server channel, file reading and writing in the client, an ack protocol, and a
load - but it changes what co-op means (everyone plays the host's world and their own progress waits in their own
slots) and it writes into save folders, so it is the owner's call before any of it is built.

## A member's own quest graph, measured (2026-12-07)

The journal a member sees has followed its leader's since October, but a mirrored journal is display state: the
quest graph underneath, which decides what happens next in that world, was only argued to follow ("most steps
wait on a fact, and facts are synced"). Two pieces turned that into a measurement.

**Finding steps that wait on a fact.** `quest_probe` (one game) lists the save's quests, sets facts one at a
time and logs every journal entry the game's own graph changes in the next 5 s - in a game with no co-op peer,
nothing else moves a journal. The fact names come out of the quest phases (`bundle_extract.py` on
`startup.bundle`; the `.w2phase` strings hold each condition's fact and caption). On the test save (28 active
quests: 6 main, 22 optional):

- `q302_whoreson_found` (main line, the Whoreson Junior hunt): "Visit Whoreson's house" 1 -> 3 and its
  investigation 0 -> 3, the side quest "Talk to Cleaver" closed, and a new quest opened at "Meet with Roche in
  his camp" - nine journal changes from one fact, all made by the graph;
- `mh301_initial_talk` (a contract): "Talk to Hans" 1 -> 2 and the investigation of the ravine started;
- `mh301_gryphon_spotted`, `mh102_investigation_done`, `mh102_arachas_found`: further contract steps.

**The joiner.** `quest_graph` has the leader take the first two of those before the member is in the party.
The member joins 30 s later with its journal mirror switched off (`SetJournalMirrorForTest(false)`): it hears
every entry the leader's journal sends and applies none, so the only thing that can bring its journal to the
leader's is its own graph acting on the facts it is sent. Result: before joining it stood at 1 and 1 with the
fact at 0; one second after joining both facts had arrived and its own graph had taken both steps, at the
leader's statuses; and once the whole snapshot was in, **all 792 entries of the leader's journal matched its
own, with nothing applied** (`applied=0+0`).

**What it found on the way: tags with a Latin-1 letter never synced.** The first run matched 791 of 792. The
odd one was an objective whose tag is Polish ("...zmyslów zbadaj, gdzie zaciagnieto cialo. 75E1FC82-...").
The game keeps that "ó" as one byte, 0xF3. The client reads script text as UTF-8 on Remastered, so the byte
is not valid there and comes off the wire as U+FFFD, and a name can only be made from what was read: the tag
went in at 102 characters and came out at 104, a different name, and the member's game could not find the entry
(`journalMissing`). With the mirror on that entry would simply never have followed. The native bridge always
encodes a name it is given as UTF-8, so no text off the wire can rebuild a name holding a raw 0xF3; instead
`FindJournalEntry` now falls back to an index of the few entries whose tag changes on that round trip, keyed by
the changed form (`BuildJournalWireIndex`, built only when a lookup misses, so the leader never pays for it).
On the test save 38 lookups in one run went through it (`journalWireFound`).

## What a shared kill leaves behind (2026-11-07)

A member that kills one of the leader's monsters was credited with the kill (experience as for its own, since
2026-10-28) and got nothing to show for it: measured three times over, the copy's body held nothing at all
(`remains=0`), while the body in the leader's world held what the monster dropped.

The reason is that dropping loot is the work of the **death behaviour tree** (`btTaskDeath.LootDrop`, which calls
`UpdateLoot` then `ThrowAwayLootableItems` and leaves a `W3ActorRemains`), and a copy has no AI of its own: its
behaviour tree was taken away so that the leader's world could drive it. The body stays, and stays empty. A
baseline where the leader killed the same monster itself showed the engine working as usual (`remains=1 items=1`),
which is what told the two apart.

What it does now: when one of the leader's monsters dies, the leader waits up to twelve seconds for the engine to
make the body, reads the items off it, and sends the list (`lt epoch netId count {item quantity}`, twelve items at
most). The member's game holds the list until its copy is dead, puts those items in the copy's inventory and makes
the same `ThrowAwayLootableItems` call the death task would have, so the copy leaves a body holding **what the
monster really dropped in the leader's world**. Nothing is taken from the leader's own body: each player loots
their own copy of the same things, which is the only version that works when the two worlds are separate.

`kill_loot` is the scenario: the member fights a copy until the leader reports it dead, then its body must hold
the same items by name as the ones the leader sent, and looting them must put them in the member's bags (19819 ->
19821 items in the run that proved it, a Drowned dead tongue and a Monstrous eye). A drowner's loot is a roll of
the dice and can come out empty, so the leader sends for another monster when that happens rather than passing a
test on nothing.

## Coming apart the same way (2026-11-14)

A copy of the leader's monster dies because the member's game is told it died: `KillPuppet` calls `Kill`, and
that plays a plain death. None of the game's damage processing runs there, so the whole dismemberment path is
skipped - a drowner the leader cut in half fell over whole in the member's world, and the limb, the particles
and the dropped weapon all stayed on the leader's screen.

What the engine does on a dismembering kill is in `damageManagerProcessor.ws`: it picks one of the victim's own
wounds (`CDismembermentComponent.GetWoundsNames`, eight of them on a drowner), calls `SetDismembermentInfo` with
the direction the parts fly in, sets the `dismemberAnim` behaviour variable so the body plays the death that
comes apart, and leaves `DelayedDismemberTimer` to show it 0.05 s later. Afterwards the component knows which
wound is showing (`GetVisibleWoundName`), and that is the one thing a script elsewhere can read.

So the leader reads it. `WatchWound` looks at a shared monster's component while the monster is dead or within
two seconds of a hit - a wound can only appear in a hit or a death animation, so there is nothing to read while
it is up and unhurt - and the name goes out as `dm epoch tick count {netId wound}` for thirty ticks, enough for
a member that missed a packet. The member applies it with the same three calls the game makes, in the same
order, as the copy dies (`FireWound`, from `KillPuppet`); a wound heard for a copy still on its feet waits a
second and a half and is then applied anyway, since its monster is already dead where it came from. The copy is
the same template, so the wound is defined on it; `IsWoundDefined` says so, and one that is not is counted
(`woundsUnknown`) rather than guessed at.

Measured (`kill_wound`, 2026-11-14): the leader killed its drowner with `dnr_cut_01`, and the member's copy
died showing `dnr_cut_01` - the same one of the eight - about a third of a second behind, with nothing unknown.
The scenario kills through the game's own path (`SetDismembermentInfo`, `Kill`, `DelayedDismemberTimer`), which
is how a real sword blow gets there, so what is left untested is only the engine's own choice of wound.

The finisher is still not mirrored. A finisher is two animations, the killer's and the victim's, and sharing it
means playing the leader's half on its ghost and the victim's on the copy; the result of the blow is what the
wound carries, and that is what the other players now see.

## What a real link does to a shared monster (2026-11-14)

Reported by the owner's friend: monsters move inconsistently, and their hits do not land where the swing looks.
Both of those live in the trip between the two games, and a run on one PC has no trip at all - packets arrive in
microseconds, in order, and never go missing. So the first piece of work was to imitate a link: the test server
holds every broadcast for `W3_SIM_DELAY_MS` plus up to `W3_SIM_JITTER_MS` at random (so packets overtake each
other) and throws `W3_SIM_LOSS_PCT` of them away, which `run_test.py --delay --jitter --loss` passes in and the
server states in its log. Then the second piece: `sync_error.py` reads a `puppet_follow` run's two logs and
compares the copy's position with the monster's *at the same instant*, which the member by itself cannot know.

What that measured, over 150 ms with 60 ms of jitter and 5% loss: the copy was **0.47 m** behind on average,
1.16 m in the worst tenth, and it stood still in a third of the samples while the monster was moving, then
jumped to catch up. Of that error, only about a tenth of a metre was the slide; the rest was the trip. The copy
chased `p.target`, the position it was last told, with no notion that the monster had moved on since.

So a copy is now led:

- it keeps the monster's velocity (`targetVel`, smoothed, and zeroed on a step over 3 m, which is a leap or a
  teleport and no direction to carry on in);
- the lead is `snapPeriod / 2` (the average staleness of one position) plus half the measured round trip, capped
  at `pingLead` = 0.15 s and at 2.5 m, so an overshoot stays small and the next word puts it right;
- it is scaled by `velAgree`, how steadily the monster keeps its direction, because leading a turning monster
  only makes it wobble. On the straight it is 1; through a turn it falls and the copy aims at the position
  itself;
- nothing is led while an animation is placing the copy, or while it is slower than 0.5 m/s. The jump that
  teleports a far-gone copy is still judged on the position itself, never on the aim.

The round trip is measured by the mod, on one clock: the member stamps a ping with its own clock every half
second (`pg`), the leader hands every member's last stamp back in one line (`pr`), and the member subtracts. No
shared time is needed, and `linkRtt` is the smoothed figure. It reads 0.03 s between two games on this PC and
0.47 s over the imitated 150 ms link (two broadcast hops plus the echo's own wait), which is `link_ping`'s
assertion.

After the lead: **0.39 m** on average, 1.01 m in the worst tenth, and the copy keeps moving between packets. The
rest of the error is the part of the trip the cap does not lead, which is deliberate.

**How far to lead** was then measured rather than chosen, four settings against two links, three or four
runs each (`W3T_LEAD_CAP`/`W3T_LEAD_M`, and `W3T_NO_LEAD=1` for none at all). The error is split along the
monster's own direction of travel, because being behind it is the lag a lead cures and being in front of it is
what a lead costs when the monster stops or turns:

| link | lead | error | 90th | behind | ahead | copy travel |
|---|---|---|---|---|---|---|
| 150 ms | none | 0.53 m | 1.39 m | 0.67 m | 0.15 m | 1.16x |
| 150 ms | 0.08 s | 0.44 m | 1.15 m | 0.60 m | 0.16 m | 1.31x |
| 150 ms | **0.15 s** | **0.36 m** | **0.93 m** | **0.47 m** | 0.15 m | 1.37x |
| 150 ms | 1 m of distance (~0.29 s) | 0.47 m | 1.04 m | 0.55 m | 0.22 m | 1.36x |
| 300 ms | none | 0.62 m | 1.93 m | 0.99 m | 0.14 m | 1.18x |
| 300 ms | 0.08 s | 0.73 m | 2.23 m | 1.05 m | 0.18 m | 1.19x |
| 300 ms | **0.15 s** | 0.70 m | **1.60 m** | **0.81 m** | 0.20 m | 1.36x |
| 300 ms | 1 m of distance | 0.71 m | 1.95 m | 0.86 m | 0.28 m | 1.51x |

0.15 s is a local optimum: less lead is worse, and more lead is worse again - it overshoots more and makes the
copy travel further without closing the gap, because a velocity sampled 30 times a second through jitter and
loss stops predicting a steering monster much past 0.15 s. So the cap stays where it is, and the knob
(`leadMetres`, 2.5 m, and `pingLead`, 0.15 s) is left settable so the comparison can be run again. At 300 ms the
gain is in the tail, not the average (the worst tenth 1.93 m against 1.60 m, and the lag component 0.99 m
against 0.81 m, while the mean was no better): closing that properly would need the member's own game running
the monster and the leader correcting it, which is a different model, not a tuning figure.

The figure the lead is built on is worth showing, so the ping is on the party HUD: each member's name carries
the round trip to them in milliseconds. It is measured both ways now - everyone in a party pings everyone whose
party they share and answers the same way (`SharesMyParty`), each side keeping the others' figures
(`RttMsTo`) - and `link_ping` holds both ends to measuring it. It includes both games' tick waits, so it reads
about 30 ms higher than a bare network ping: 35 ms between two games on this PC, 0.39-0.44 s over the imitated
150 ms link.

The impacts turned out to be a different story. A hit on a member lands when its own copy's swing reaches the
same point of the same animation, and the worry was that the hit could arrive before that swing (they travel in
different channels and can overtake). Measured over the same link: that never happened - `noSwing` stayed 0,
because the attack goes out the instant it starts and the hit comes hundreds of milliseconds later in the
animation. The guard is in anyway (a hit whose swing has not arrived waits `hurtWait` = 0.2 s, and `RetimeHurt`
lands it on that swing the moment it does arrive), and it is counted, so if it ever does happen the number says
so. What was really wrong with the impacts is the same thing as the movement: the copy stood where the monster
had been, so the swing connected half a metre from where the leader's did.

Every combat scenario passes over the imitated link, 150 ms with 5% loss and 300 ms with 10%: shared_enemy,
enemy_attacks, member_combat, reactions, kill_wound, puppet_follow. The synchronisation was never breaking over
a real link - it was standing in the wrong place.

## Axii's puppet, on everyone's side (2026-11-18)

The charm Axii's puppet skill applies is a buff, `EET_AxiiGuardMe`, and the game's own effect does the work on
it: it clears the monster's hostility toward the caster, puts it in the `npc_charmed` attitude group and signals
`AxiiGuardMeAdded` so its behaviour tree drops what it was doing. All of that runs wherever the buff is added,
which is what made this cheap to share.

What a member saw before: nothing of it. The buff was not in the set of effects a monster's state carries
(`CoopShowsEffect`), so the copy stayed an ordinary enemy; and because a party member's character is given this
Geralt's own attitude group (`ArmGhosts`), a charmed monster is friendly to the whole party at once - which also
means it is hostile to nobody, and hostility is exactly what the search for monsters worth sharing looks for. So
the monster fell out of the leader's list, the copy timed out, and in the member's world its own monster had its
AI back and came for the member again.

Worse, and only visible once it was measured: **the charmed monster kept hurting the party**. The game lets an
attack catch a charmed actor's friends on purpose (`actor.ws` passes `HasBuff(EET_AxiiGuardMe)` as a reason to
allow a friendly hit), so the leader's own ally was landing blows on a member's character and the leader sent
every one of them on as damage the member had no cause for. The control run - the same scenario with the fix
taken out again - took five such hits in half a minute, with `charmed=false` and `mirrored=0` on the copy.

Now: the buff is in the shared set, a charmed monster keeps its place in the leader's list while the charm lasts
and a party member is within 60 m (`charmedShared` counts those ticks), and a hit from a charmed monster is
dropped before it is queued (`charmedHurtsDropped`). The run that proved it: 20 attempted hits dropped in 21 s,
the copy charmed, the monster still shared, and nothing landing on the member after the charm - which the
scenario asserts rather than merely logging.

## Where two games must agree (2026-12-24)

Faults found by reading rather than playing, all of one kind: two games each took a step the other did not know
of. Each has a scenario that fails without the change.

- **Parties.** `joinParty` followed the target into its own party only at the moment of joining. Two players who
  joined each other within a packet's trip were each the other's member and nobody was host; a host who joined
  someone left its members behind it. Every member now looks, each tick, at whom its host has joined and goes
  along (`followPartyHead`); a ring is broken by the lowest server id becoming the host. (`party_rules`)
- **Trades.** Both sides settled on flags alone and cleared them on timers. A late packet settled a trade twice,
  a seller without the item was paid all the same, and an offer still open went to the next player chosen. An
  offer now has a number (field 80 of `wo`). The buyer's yes sets the crowns aside and only the seller's "done"
  for that number turns them into the item; anything else gives them back. Both sides hold their last word until
  the other's packets show it was read. Two facts (`wo_trade_aside`, `wo_trade_sold`, never shared) say after a
  load whether that save has the trade in it. (`trade`, also over a bad link)
- **Dialogue choices.** Each choice now goes out with the language it is shown in and a number for its text
  (`WO_TextMark`). In one language the leader's pick is found by its words, at another place in the list if one
  player has unlocked more, and a different question is never answered. In two languages the old comparison is all
  there is. (`dialog_sync`)
- **A cutscene is not a conversation.** `IsCurrentlyPlayingNonGameplayScene` is true for every talk, so a chat
  with a vendor asked the others to wait for a cutscene. The scene player enters its `Cutscene` state for the
  real thing, and gets `OnMovieStarted` for a video; both were measured with `talk_probe` (`W3T_TALK_SCENE`).
  The last field of `hz` is now 0 none, 1 a scene with gameplay, 2 a film, 3 a conversation. Following a scene
  still goes by 2 and 3. The question is asked when a talk turns into a film too, and members are asked about
  their leader when their own game is not showing them that scene. (`cutscene_wait`)
- **Numbers that start over.** A leader who restarts the game counts its scenes from 1 again, and the member took
  the first for one it had seen: the count now belongs to the leader's run (`epoch`). (`scene_follow`)
- **A fact the leader's reload takes back.** `WO_FactsBaseline` forgot which facts had been listed, so one that
  a loaded save did not have was never mentioned again and stayed with the member. The list outlives the load.
  (`save_reload`)
- **A record made anew.** After a load or a change of region the scripts make every player's record afresh, but
  the client passed an unchanged UPDATE3 or UPDATE4 on only once, so the Gwent version stayed unknown and every
  challenge was refused. It repeats them every 2 s. (`save_reload`)
- **Loot from a body that settles late.** The leader stops naming a dead monster after about 2 s and gave its
  body 4 s; the member had let go of the copy by then. The leader waits 12 s and the member remembers its dead
  copies for a minute. (`kill_loot`, with a body that takes 6 s)
- **Pings.** The host answered four members at most. (`party_rules`)
- **A Gwent bet** higher than the challenged player's crowns could be accepted. (`gwent_bet`)

## Open questions

- **Known bug (seen 2026-10-30 23:23, reported by the owner): monsters can't reach a member whose character in
  the leader's world is in the wrong place.** The leader's monsters fight the member's character in the leader's
  world (Witcher Online's ghost), not the member itself. In the 23:14 suite run that ghost fell off the Novigrad pier
  into the water below (z 0.95, later 0.48; the member stood on the pier at z 3.61, 5 m away) and stayed there. Both
  bots stand on the same spot between scenarios (same save, same home), so the ghost was likely pushed off the edge by
  the leader's own character. From `enemy_effects` on, the leader's drowner was spawned by that ghost and attacked it
  down there, so on the member's screen its copy swung at empty air below the pier (`hurtsApplied` stayed at 1). In
  the earlier runs of that day the ghost was always on the pier (z 3.6). Nothing since 0.3.1 changed how ghosts move,
  so this is Witcher Online's ghost behavior, in 0.3.1 too, not a regression. The ghost isn't put back while it is a few
  metres off. Fix to try: snap a party member's ghost to the position its game reports when it is more than about
  1.5 m off in height (or 3 m in all) for a second, and keep the test bots apart at home. The same run's
  `enemy_effects` failure is a test flake on top: the member's own confusion on its copy ended by itself before W3Coop
  dropped it, and the test applies it only once (`localEffectsDropped` stayed 0).
- Members' damage. Real sword swings and Igni/Aard casts on a puppet are claimed and applied (`member_combat`,
  2026-10-20), and so are a bomb's and a crossbow bolt's (2026-10-28, thrown and shot by the test bot from its
  inventory as the game does; a real player's aimed throw and shot are untested).
- Status effects: solved 2026-10-21. No status effect took hold in the test games because of a Steam Workshop
  mod the owner had subscribed to, not because of the test setup or Witcher Online:
  - "Consumables Balanced" (Workshop item 3252471752, `modConsumablesBalanced`) ships its own
    `gameplay\abilities\effects.xml` (and `abilities_plus\effects.xml`). It replaces the game's effect list:
    72 effects were loaded instead of 154, without `BurningEffect`, `KnockdownEffect`, `BleedingEffect` and the
    other core ones, so every such effect was made with duration 0 and denied. This hits a normal game too, since
    Workshop mods load there as well.
  - With it off in the test sandbox (`W3T_DISABLE_MODS=modConsumablesBalanced`), `sign_check` shows burning,
    stagger and bleeding taking hold, and Igni sets a drowner on fire on every cast.
  - Effect forwarding then works both ways: in `member_combat` the member's Igni and Aard hits carried 6 effects
    to the leader's drowner, 3 held, and it burned; in `reactions` the leader's drowner's bleeding hit made the
    member bleed.
- Encounter matching is tested with script-spawned twins and one real nest (nekkers). An encounter that came out
  differently in the member's world (`encounter_mismatch`, 2026-10-28: a nekker there, a drowner in the leader's at
  the same spot): the member's nekker stayed hidden and idle, not a copy, and the leader's drowner came as a spawned
  copy. A real bandit camp with a random set (`W3T_PIN_TYPE=BanditCamp run_test.py real_encounter`, 2026-10-28;
  Flaming Rose guards at ep1_pan_dziedzina_mp, 1.6 km from the save) came out differently in the two worlds: of the
  leader's 5, 2 bound the member's own as twins and 3 came as spawned copies, the member's other 2 stayed hidden,
  none of its own fought beside them, and all 5 copies died with the leader's. (At a boss-and-treasure pin nobody
  spawned in 90 s, in either world.)
- The facts layout is from 5.01; a game patch that changes it turns fact sync off (logged as the reason) until
  the layout is checked again.
