# DRG bitfixes

Byte patches for Deep Rock Galactic, written for [bitfix](https://github.com/trumank/bitfix): fixes for
crashes, limits and bugs in the game itself.

## Install

1. Install bitfix (its proxy DLL next to `FSD-Win64-Shipping.exe`, see its README).
2. Drop the `.lua` files you want into `<Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/`.
3. Start the game and read `<Deep Rock Galactic>/FSD/Binaries/Win64/bitfix.txt`: each patch prints what
   it changed, or why it changed nothing.

Every patch checks the bytes it is about to change before it writes them. After a game update that moves
the code, a site that moved no longer matches and is left as stock. A file that patches several sites can then
apply in part: compare `bitfix.txt` with the lines its header lists.
Each file's header says what it fixes, how, and which lines `bitfix.txt` should show.

## Patches

| File | What it fixes |
| --- | --- |
| `terrain_memory_crash_fix.lua` | **Terrain Memory Crash Fix.** "FSDVirtualMem::Commit failed with error: 487" (or "ExpandingArray out of range (MAXSIZE 67108864)") during heavy terrain destruction, such as chains of exploders. The terrain's vertex and plane pools get a bigger reserve (`POOL_MIB` at the top of the file, default 1920, stock 960) and their cleanup gets a bigger per-frame budget, so it finishes. Since 2026-12-24 also "ExpandingArray out of range (MAXSIZE 65536)": the table of what stands in the enemies' ways (shields, pods, flames, vines) gets sixteen times the room. One huge object, or thousands that come and go, fill it, mostly a mod's. |
| `carve_crash_fix.lua` | **Carve Crash Fix.** An access violation (at 0x440, 0x630 or 0x3C0) while terrain is carved: a cell that is all rock or all air has no planes, and three routines read that empty plane list. |
| `chunk_spawn_crash_fix.lua` | **Chunk Spawn Crash Fix.** "access violation (write of 0x248)" in `AResourceChunk::SpawnChunk` when a resource chunk fails to spawn (often a mod pointing at a chunk class that is not installed). |
| `critter_cull_crash_fix.lua` | **Critter Cull Crash Fix.** A host-side crash, ACCESS_VIOLATION reading 0x130, blamed on flying critters. |
| `aggro_cap.lua` | **Aggro Cap.** Raises how many enemies may attack one target at once, without the out-of-bounds read that a plain cap bump gives. |
| `increased_players_fix.lua` | **Increased Players Fix.** For lobbies that a player-count mod raises above four players: the game's telemetry state updater, which some of those mods crash in, returns at once. Telemetry is all it feeds; nothing in play changes. |
| `status_effect_crash_fix.lua` | **Status Effect Crash Fix.** Random memory corruption when a status effect sets off another one on the same target: the game keeps writing to the first effect's entry after the list has moved. Seen as an access violation reading 0xFFFFFFFFFFFFFFFF in `FMaterialRenderProxy::EvaluateUniformExpressions` (a "Rendering thread exception"), or writing in `UStatusEffectsComponent::PushActiveStatusEffectInstance`. Mods that chain status effects make it likelier. |
| `stickier_flame.lua` | **Stickier Flame.** Not a fix: sticky flames from the flamethrower stick to any actor they hit, not only terrain (so does the cryo cannon's sticky effect, which goes through the same spawner). This is the example from the bitfix README, rewritten to survive builds and to check what it writes. Flame wall segments and the Shard Diffractor's beam still stick to terrain only. |
| `salute_crash_fix.lua` | **Salute Crash Fix.** An access violation reading 0x178 at `FSD-Win64-Shipping.exe+0x1559575` (CL-172636) when a player salutes while holding a modded weapon or tool that has no animation set. The salute keeps the character's own montages instead. |
| `precision_streak_fix.lua` | **Precision Streak Fix.** Not a crash: the perk Precision Streak's accuracy bonus never reached a dwarf's gun. The game's spread code looks for the shooter's stats on a pawn class dwarves do not belong to, so the perk's ×2 spread reduction was lost. It now reads the dwarf's own stats, for guns the dwarf holds, so spread halves while the streak lasts. Placed sentry guns keep their stock spread. The perk's recoil and reload parts already worked and are not touched. |
| `terrain_spawn_crash_fix.lua` | **Terrain Spawn Crash Fix.** An access violation reading 0x3 at `FSD-Win64-Shipping.exe+0x1578230` mid-mission, on the experimental build CL-166125: while the game picks free spots on the cave surface (for enemy spawns), it reads a terrain chunk whose triangle group has no index list. The group is skipped instead. |
| `pathfinder_crash_fix.lua` | **Pathfinder Crash Fix.** An access violation at `FSD-Win64-Shipping.exe+0x19A2D3D` (CL-172636) mid-mission, writing to a random address; crash reports with names call the place `FFSDPhysicsReplication::RemoveReplicatedTarget`. An enemy asks for a point to go to and then drops the plan, because it dies or sees a dwarf, and the game writes the answer into memory it has already given back. That can also damage something else and crash the game later, somewhere else. Enemies are moved by the host's game, so the host needs this one (or you, when you play alone). |
| `plagueheart_crash_fix.lua` | **Plagueheart Crash Fix.** An access violation at `FSD-Win64-Shipping.exe+0x161BEB9` (reading 0xB0), or at `+0x161BF1B` or a little after it (reading 0), CL-172636, while the Walking Plagueheart goes about: the sound of its steps went on when its health or the sound itself was already gone. Found by reading the game's code; no player's report of it is known. Everybody needs their own. |

### Not crashes: bugs of the game

All of these work beside players who do not have them. "Host" means the patch works when you host or play alone; as a
guest you get what your host has.

| File | Who needs it | What it fixes |
| --- | --- | --- |
| `voice_volume_fix.lua` | you | **Voice Volume Fix.** While you move the voice chat slider in the options you hear the others at a twelfth of the volume that the same place of the slider gives once the options are closed. Now you hear the real volume at once. |
| `loadout_shuffle_fix.lua` | you | **Loadout Shuffle Fix.** Shuffling a loadout that is not the selected one changed its weapons, but put the new upgrades, overclocks and skins into the selected one, over your own choice there. Now everything goes to the loadout you shuffle. |
| `menu_cursor_fix.lua` | you | **Menu Cursor Fix.** Closing a menu could leave the cursor on the screen and the dwarf without keys, when every other window left had been destroyed by its owner. Mods' windows can do that; none of the game's own is known to. |
| `time_zone_fix.lua` | you | **Time Zone Fix.** The end of an event on the sign in the space rig was up to a day off: your time zone was taken off instead of added. The trade terminal's news differed from one time zone to the next and jumped when the clocks changed. |
| `swarmer_despawn_fix.lua` | host | **Swarmer Despawn Fix.** In a team that is spread out, swarmers next to one dwarf vanished because another dwarf was far away. They now go by the nearest dwarf, as the other enemies do. |
| `tremor_end_fix.lua` | host | **Tremor End Fix.** The Oppressor's tremor started its particles once more when it ended, and counted as active for good. |
| `mission_placement_fix.lua` | host | **Mission Placement Fix.** Where a mission's things stand in the cave. A Deep Scan's resonance crystals and the legs of a broken Mini-MULE were missing or sat close together, a deep dive's liquid morkite wells stood where they do not fit and its black boxes could be missing, and a Salvage Operation's repair points were chosen without regard to the height of the wreck (in the three caves tried that made no difference). Never more is placed than the mission orders. |
| `space_rig_fix.lua` | you | **Space Rig Fix.** Mission Control could say a line meant for you alone again a moment later. A tip of your last credit did not count in your statistics. A second save slot got the number of the first. Of two things in reach the farther one was offered. The equipment terminal never showed the platform gun's "Less fall damage" and "Bug repellant". |
| `third_person_fix.lua` | you | **Third Person Fix.** With a gamepad the sensitivity counted twice for up and down in third person, so half of it turned the camera at a quarter of the speed. A dwarf who had turned while he walked stood in his old heading for about a second when he stopped. |
| `looks_and_sounds_fix.lua` | you | **Looks and Sounds Fix.** The ice on a frozen dwarf was full-grown too early. Ore that flies to a team mate shrank at once and grew on its way. Fragile plants fell ahead of the walker, not behind him. Sliding down a steep slope sounded like ice. A hit on the host's own shield was heard and felt twice. |
| `mod_menu_fix.lua` | you | **Mod Menu Fix.** In the game's own mod menu, mods and authors that start with a small letter came after Z, and a mod loadout went on counting a mod that is gone. |
| `bosco_fix.lua` | host | **Bosco Fix.** After a treasure nut Bosco went on striking with his body. After his rocket or cryo grenade he came back to you though the target still lived; now he attacks it. Where you dug in the vein he was sent to he struck at air. He looked for another place whenever a wall was near your eyes, and that place could lie in the rock. Bosco is only there when you play alone. |
| `drilldozer_fix.lua` | host | **Drilldozer Fix.** For the others the Drilldozer twitched when it turned through west. When fewer enemies may attack it than before, the wrong places beside it were given up. |
| `meteor_fix.lua` | host | **Meteor Fix.** A plagued meteor could come down 6 m from the Drilldozer, and break open by itself without a rock cracker. The rock crackers stood on steep ground, and their lights stayed yellow until they were repaired completely, not to 80 %. |
| `mission_slips_fix.lua` | host | **Mission Slips Fix.** The end screen could show more XP for kills than you were given, as kills after the end still counted. With the Regenerative Bugs warning loot bugs and friends healed, too. A power tether that could not reach the best of its neighbours could join a far one before a near one. |
| `stones_and_towers_host_fix.lua` | host | **Stones and Towers Host Fix.** The later pillars of a corrupted core stone only stood right around it. Guests did not see the beam that raises a pillar. The worm pods of a spore tower came up at the same spots every time. |
| `enemy_behaviour_fix.lua` | host | **Enemy Behaviour Fix.** Where the ceiling is low, flyers were sent into the rock. Enemies stopped noticing that you came into reach once another of their kind stopped looking. The Barrage Infector's volley fell differently by where on the compass it shot. Enemies went on trotting after a leader who was already fighting. A fleeing pit jaw took the first place, not the one farthest from you, and could come up where it has no room. A sand shark forgot you at its first sight, and never leapt again after a leap that was broken off. |
| `armor_and_temperature_fix.lua` | host | **Armor and Temperature Fix.** A blast could hit a far armour plate and spare a near one, and broken plates counted. Weak cold kept a hot enemy hot longer than no cold. A dwarf who was on fire when they broke out of the plague's growth went on burning at normal temperature. |
| `satchel_charge_fix.lua` | host | **Satchel Charge Fix.** Picking up one charge kept you from setting off the others. After a charge was shot and went off, you held the detonator and not the next charge. |
| `foam_piles_fix.lua` | host | **Foam Piles Fix.** The plague cleaner's foam: the oldest piles are to go once there are 300, but never did. |
| `gear_fix.lua` | you | **Gear Fix.** The flask of Liquid Courage, put away too early, stayed out of sight the next time. A press of the flare key without a flare counted as a throw. The flamethrower's wall of fire leaned to the left. The ammo bar beside your name left out your grenades. Below ten frames a second the clip in your hand swung past what is in it. |
| `enemy_looks_fix.lua` | you | **Enemy Looks Fix.** Glowing weak points went dark after a hit. A goo bomber that died was thrown back to where it came from, and its sound broke off. A grabber glowed for ever once it had carried somebody. Boiled crawlers burst into pieces that were not theirs. A sand shark landed without sound and sand (that it dives at once needs the host). A glider beast never leaned to the left. |
| `boss_looks_and_sounds_fix.lua` | you | **Boss Looks and Sounds Fix.** The search light of a repaired BET-C was all but black. The Walking Plagueheart's tentacles did not reach farther when it goes faster. Who hosts or plays alone never heard the rival facility's shots fly past. |
| `mission_looks_fix.lua` | you | **Mission Looks Fix.** Who joined while a meteor fell heard its last sound too late. Another player's oil shale tool sucked in splinters from nowhere. The drillevator's engine glowed by the frames a second. The caretaker changed how fast it turns at once. |
| `stones_and_towers_fix.lua` | you | **Stones and Towers Fix.** The first blow never pushed a core stone, and its first beam went off its aim. Mission control praised you for a neutralized contagion spike as you landed. The light in a glowing plant's trunk came too slowly and never went out. |
| `cave_angel_fix.lua` | you | **Cave Angel Fix.** Who let go of a Cave Angel too early lay down stiff the next time they were downed. |
| `ledge_grab_aim_fix.lua` | you | **Ledge Grab Aim Fix.** Right after you climbed a ledge, a platform, grenade, bolt or anything else that flies went steeply up when something close was on your crosshair: it started at the muzzle, which hangs far below your eyes until the weapon is up again. While that lasts, and whenever you draw a weapon, such a shot now starts at your eyes. |

### Fixes that change the balance

These mend mistakes, too, but the game gets easier or harder by them, or a habit goes. So each is a file of its own: take
those you want.

| File | Who needs it | The game gets | What it fixes |
| --- | --- | --- | --- |
| `team_position_fix.lua` | host | no scout trick | **Team Position Fix.** **Ends the scout trick with the drop pod.** The game means to take the place where most of the team stands, but took the last group it looked at, often one dwarf alone. The pod keeps its distance from that place, so teams send a scout far away and it lands beside the others. With this file that no longer works. Leave it out if you like the trick. |
| `attack_pause_fix.lua` | host | easier | **Attack Pause Fix.** Oppressors, Stingtails, Wardens, dreadnoughts and others have attacks with a pause of random length. They came near the shortest it can be almost every time. |
| `enemy_aim_fix.lua` | host | easier | **Enemy Aim Fix.** The Glyphid Menace and the Tyrant-Weed's sprouts shot exactly where they aimed, though their attacks ask for a scatter of up to 4 and 3 degrees. |
| `betc_grenades_fix.lua` | host | easier | **BET-C Grenades Fix.** When it turns round and fires to all sides, BET-C shot four times the grenades it was meant to. |
| `double_hit_fix.lua` | host | mostly easier | **Double Hit Fix.** The Leadburster's needles and the friendly shredders are to hurt twice each time, but did only the first time they caught somebody. The plague heart's spikes, too. |
| `line_cutter_fix.lua` | host | easier | **Line Cutter Fix.** The breach cutter with more than one line: turned upright, the outer lines went through enemies without hurting them. |
| `player_heat_fix.lua` | host | both | **Player Heat Fix.** Whatever heated a warm dwarf did so at 12 degrees a second. Now weak heat is weaker, strong heat stronger, and heat resistance counts. |
| `boss_tentacles_fix.lua` | host | harder | **Boss Tentacles Fix.** Once one arm of the Rival Nemesis was gone, the other left a dwarf alone for the rest of the fight. The Walking Plagueheart stood still for 3.5 s too long after his spikes. |
| `plague_growth_fix.lua` | host | harder | **Plague Growth Fix.** In a team of three or four the infected praetorian and breeder have more growths, but died after as many as ever. |
| `stones_and_towers_balance_fix.lua` | host | towers harder, stones easier | **Stones and Towers Balance Fix.** The spore towers nearest to the team send the worm pods, and each lets out all of its worms, not one. A core stone calls reinforcements every 10 s, not every 5. |
| `crossbow_rejoin_fix.lua` | you | both | **Crossbow Rejoin Fix.** Who left a mission and came back had one crossbow bolt less. With the overclock that shoots three at a time it was the other way round: all the plain bolts were back, as if new. |
| `rejoin_ammo_fix.lua` | you | both | **Rejoin Ammo Fix.** Who came back into a mission with less or more ammunition than usual could carry what is usual elsewhere. |
| `pipeline_boost_fix.lua` | you, as host | slower | **Pipeline Boost Fix.** A host, or who plays alone, was pushed on twice as long by each boost on a pipeline or rail as a guest. |

## Status against the current game build

Twenty-eight files were added on 2026-12-31 for CL-172636: `plagueheart_crash_fix.lua`, those from `bosco_fix.lua` on under
"Not crashes", and all that change the balance. Each pattern matches as often as it should in the exe, alone and with all
the other files. The game's own functions, run from a copy of the exe before and after the patch, do the wrong thing before
and the right one after; what they call in the engine was stood in for. In the running game, one player alone, every changed
byte was as written. With these and the older "Not crashes" files together, a mission in which 43 enemies of 26 kinds were
let loose on the player, the Walking Plagueheart and the Rival Nemesis among them, went on through all of it, as it did
without them. **None of the single fixes has been watched there yet**, and none has been tried in a game with others. If one
does something odd, take that file out and open an issue.

`crossbow_rejoin_fix.lua` came later the same day. The game's own functions, run the same way, give 11 bolts and one on the
string for 12 and one before the patch, and 12 and one after it; in the running game its bytes were as written. Coming back
into a mission with it hasn't been tried there yet.

`ledge_grab_aim_fix.lua` was added on 2027-01-01 for CL-172636. The game's own shot, run from a copy of the exe, goes where one
looks with it while the climb or the draw animation plays, and twelve other shots stay the same to the byte. In the running
game, one player alone with the platform gun, a shot while the gun came up after a climb started 41 cm below the eyes, and
with the file at the eyes; standing, before and after, nothing changed. The climb was started by a command there, no shot
fell into the climb itself, and the other weapons have not been tried.

`pathfinder_crash_fix.lua` was added on 2026-12-28 from a player's crash report. Its Lua, run over the exes of CL-172636
and CL-171157, finds its four places in each. Then in a mission of CL-172636, one player alone: a test mod asked for
points and was gone before the answers came, and the memory given back was put to other use at once. The stock game
crashed at the address above. With the file the game went through the same steps, all 4,200 late answers had landed in
memory that was kept for them, and calls that wait for their answer got it as before. It has not been tried in a game
with others.

Eleven of the files under "Not crashes" were added on 2026-12-24 for CL-172636. Each pattern matches once in its exe, and the
game's own functions, run from a copy of the exe before and after the patch, do the wrong thing before and the right one
after. In the running game, one player alone with and without the files, every changed byte was as written, and these were
seen to work: the voice chat slider, the shuffled loadout, Mission Control's line, the number of a new save slot, the
platform gun's two lines, the trade terminal's clock, the legs of a Mini-MULE, the wells of a deep dive, the end of the
Oppressor's tremor and the hit on the host's own shield. The other fixes have not been watched there yet, and none has
been tried in a game with others.

`terrain_memory_crash_fix.lua` got its part for the enemies' ways on 2026-12-24. Its Lua, run over the exe of CL-172636, matches the
new patterns as often as it should (six reserves, one limit, one cleanup budget). Tried in the game: one blocker grown to 80 m filled the
stock table to its 65,536 entries and ended the game; with the new part written into the running game, the same steps went to 71,816
entries, and the game went on and cleaned up afterwards. On other builds a pattern that does not match leaves its part as stock.

`precision_streak_fix.lua` was added on 2026-12-20. Its Lua, run over the exes of CL-172636 and CL-171157, matches each pattern once and rewrites the 35 bytes as intended. It was then applied to two running copies of CL-172636, a host and a client in one mission: with the effect on, the host's assault rifle went from 0.9 to 0.45 spread and the client's revolver from 1.056 to 0.528; with the effect off, or with the stock bytes back, both stayed at stock.

Checked on 2026-12-17 against FSD CL-172636 (the release patch of that day) by running each file's Lua over the
game's exe: all nine apply (ten with `salute_crash_fix.lua`, added 2026-12-18 from a player's crash report; it rewrites the 36 bytes as intended and matches once, but has not been tried in game), the older ones unchanged, the bitfix tests pass, and none prints "unrecognised" or
"NOTHING written". `status_effect_crash_fix.lua` is new: it applies cleanly in game, but the
crash it fixes has not been reproduced. It also applies to CL-171157.

Checked on 2026-12-11 against FSD CL-171157 (the release hotfix of 2026-12-10), the same way: all seven apply
unchanged, the bitfix tests pass, and none prints "unrecognised" or "NOTHING written".

`stickier_flame.lua` was checked on 2026-12-11 against FSD CL-171157 (release) by running its Lua over the
game's exe: it matches once and writes the two bytes of one short jump. Its second pattern, for the shape
the function had before Season 7, matches once on CL-158958's code instead. It has not been tried in game.

Checked on 2026-12-03 against FSD CL-169161 (the release build: Season 7 is live), the same way: all seven
apply unchanged, the bitfix tests pass, and none prints
"unrecognised" or "NOTHING written".

Checked on 2026-11-27 against FSD CL-168013 (the experimental branch), the same way: all seven apply
unchanged, the bitfix tests pass, and none prints "unrecognised" or
"NOTHING written".

Checked on 2026-11-25 against FSD CL-167548 (the experimental branch), the same way: all seven apply. Every pattern
matches as often as it should (the terrain memory fix matches one of each pair of limit-check shapes, as on
CL-165596), every site passes its byte check, and none prints an "unrecognised" or "NOTHING written" line. Only
`aggro_cap.lua` needed a change, described below.

Checked on 2026-11-19 against FSD CL-165596 (the experimental branch) by running each file's own Lua
over the game's `FSD-Win64-Shipping.exe` and checking what it writes: all six apply.
`aggro_cap.lua`, `carve_crash_fix.lua`, `chunk_spawn_crash_fix.lua` and `critter_cull_crash_fix.lua`
apply unchanged. `terrain_memory_crash_fix.lua` needed new patterns: this build passes the error
message's limit in a register (`mov r9d`) where CL-158958 put it on the stack, so the four limit
checks no longer matched and only the two reserves were raised. It now carries both shapes of each
limit check; on either build exactly one of each pair matches. The compactor budgets did not move.

On CL-158958 (the release before Season 7) all five applied when checked on 2026-11-11, and the release
patterns of the terrain fix are kept unchanged, so it still covers release; this check could not rerun
on that exe, which the experimental install replaced. `aggro_cap.lua` finds its sites by scanning near
its match instead of at fixed distances, so it survives the code moving between builds.

`aggro_cap.lua` was checked on 2026-11-25 against CL-167548 (experimental) the same way. Its pattern stopped
matching because a field it reads moved (0xF8 to 0x100); that displacement is now a wildcard, and every site
is found in the expected count. The same build turned the constructor's MaxAttackers store into a wider
instruction: older aggro-cap patches that write at a fixed offset from it now crash the game at startup.

`terrain_spawn_crash_fix.lua` was checked on 2026-11-23 against CL-166125 (experimental) the same way: it
matches three copies of the sampler loop and guards each. It has not been checked against CL-158958 (release).
The other six were last checked on CL-165596, as above.
