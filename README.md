# Combat Mindgames — Manual Juggle Lab v0.5

This is a separate Godot 4 prototype for testing the new combat engine. It does not overwrite the earlier Combat Beat v0.3 rules lab.

The match is one human **Brawler** versus one **Chainfighter bot**. Both fighters secretly commit an opening plan per exchange. The bot locks its plan before the player chooses, so it cannot inspect or counter-pick the player's current selection. A successful launch or armored-wall bounce can then open short, player-driven aerial decision beats.

## Run it

1. Install any current Godot 4.x release.
2. Open Godot's Project Manager.
3. Select **Import**, then choose this folder's `project.godot`.
4. Open the project and press **F6** or **F5**.

The project uses Godot's Compatibility renderer and has no imported art, fonts, plugins, models, or textures.

## Controls

- **1** — Drive Punch
- **2** — Sweeping Hook
- **3** — Clinch Throw
- **4** — Meteor Break
- **G** — Directional Guard
- **D** — Dodge route
- **S** — Sprint route
- **J** — Jump Arc
- **Escape** — cancel an unfinished route, target, or direction
- **Mouse** — choose the highlighted square on the arena

Every exchange uses this input flow:

1. Choose one action.
2. Choose its target square, guarded direction, or exact route.
3. The hidden bot plan is revealed.
4. Both opening plans resolve.
5. If someone is launched, each possible follow-up becomes a separate air read.

During an aerial follow-up, three numbered tiles appear:

- If you are attacking, click or press **1–3** to predict the bot's hidden drift tile.
- If you are airborne, choose your drift tile while the bot's pursuit tile is already locked.
- A matching tile adds one hit and opens the next follow-up.
- A wrong match immediately drops the combo. There are at most two follow-ups, so a launch can become a three-hit combo only through two successful reads.

For Dodge, click the first tile of the route. Then click that tile again to stop
after one step, or click a second highlighted tile to lock a two-step route.
This lets two Dodges with the same endpoint take different paths.

Sprint uses the same explicit route input, but may travel up to four tiles.
Click each next tile, click the current tile again to stop early, or let the
route lock automatically at four tiles.

Jump is a direct landing choice rather than a tile-by-tile ground route. Choose
an open square two or three tiles away. The arc can clear breakable walls and
armored walls. It avoids ground-height attacks, but a high attack that covers
the chosen landing square launches the jumper. After use, Jump has a
**two-exchange cooldown** for both fighters.

Armored walls are the tall steel obstacles with three durability pips. Knockback
into one deals impact damage, removes one durability, and wall-bounces the
fighter into a manual aerial follow-up. On the third impact, the wall breaks
and the fighter travels through its former square.

### v0.5 — Manual aerial combos, Jump cooldown, and armored walls

- Removed the automatic three-hit aerial animation.
- A launch is now only hit one. Hit two and hit three each require a new spatial
  read using one of three numbered air lanes.
- The airborne defender also has agency: choose a lane the attacker did not
  predict to escape immediately.
- The Chainfighter locks each air drift or pursuit choice before player input
  and learns repeated player drift habits without seeing the current choice.
- Every successful follow-up adds 1 damage; a missed follow-up adds nothing and
  ends the juggle.
- Jump now enters a two-exchange cooldown after use. The cooldown applies
  equally to the player and bot and is shown beside both fighters' stats.
- Formerly indestructible tall obstacles are now armored walls with three
  visible durability pips.
- Knockback into a surviving armored wall causes a wall bounce and can open a
  manual aerial combo. The third absorbed impact destroys the wall.
- Added numbered air tiles, attack-lane and drift-lane reveal labels,
  combo-drop feedback, wall durability cracks, wall-bounce effects, and
  stronger manual hit/finish effects.

### v0.4.1 — Godot type-inference fix

- Added explicit Boolean types for route tracking and Guard-result checks.
- Fixed the four `Cannot infer the type` errors reported around lines 2087,
  2341, 2361, and 2641.
- Combat rules, bot behavior, balance, aerial sequences, and effects are
  unchanged from v0.4.

### v0.4 — Aerial Impact and expanded effects

- Added **Jump Arc** as a new movement plan without changing the agreed kit of
  three normal attacks plus one Special.
- Jump travels two or three tiles, clears intervening terrain, earns no evade C,
  and is vulnerable to explicitly marked high attacks.
- Brawler **Sweeping Hook**, Chainfighter **Chain Lash**, and both Specials can
  catch a Jump landing. Ground-height attacks pass beneath a jumping fighter.
- Clean launch-capable hits now play a short launch sequence. Catching a real
  Jump becomes the stronger three-hit **anti-air combo** and adds 1 damage.
- The bot can Jump, evaluates the player's recent high-attack habits, and still
  locks its complete plan before the player selects anything.
- Jump arcs have real visual height, moving shadows, takeoff/landing rings, and
  cyan landing markers. High-threat tiles receive upward triangle markers.
- Added attack-specific telegraphs: Drive speed lanes, Hook/Sweep crescents,
  Clinch grab arcs, animated Chain Lash links, Snare runes, and Special rings.
- Added layered hit effects: slash crescents, shockwaves, motion streaks,
  fragments, wall rubble, aerial hit sparks, screen flash, and camera shake.
- Hits, counters, clashes, wall impacts, C gain, launch hits, and K.O.s now have
  distinct visual weight while preserving the existing combat resolution.

### v0.3.1 — Small clarity-effects pass

- Fighters now carry persistent **YOU** and **BOT** tags. During resolution,
  each tag also states ATTACK, SPECIAL, GUARD, DODGE, or SPRINT.
- Routes retain red/blue fighter identity while their inner effects use a
  consistent action language: red attack, blue Guard, green Dodge, orange
  Sprint, and purple Special.
- Directional Guard displays a shield arc, Dodge leaves light afterimages,
  Sprint kicks up dust, attack areas pulse, and Specials mark their target.
- Route arrows make the direction of travel visible.
- Hits, damage, C gain/spend, counters, successful evades, whiffs, wall breaks,
  and collisions receive short on-board bursts and labels.
- The reveal banner now explicitly labels the player's and bot's plans.
- These are presentation-only changes. Move legality, damage, C rewards, bot
  knowledge, and bot aggression are unchanged from v0.3.

### v0.3 — Relentless bot pass

- The Chainfighter now strongly prefers attacks while it has usable range and
  pursuit Sprints while separated.
- It evaluates several possible player intentions instead of committing its
  whole decision to one category guess.
- It predicts actual Brawler attack, Dodge, and Sprint routes when choosing
  Chain Lash, Orbit Sweep, Anchor Snare, or Skyhook Cyclone coverage.
- It recognizes repeated categories and simple transitions such as
  **Attack → Dodge** or **Sprint → Guard**.
- After winning an exchange, it is more likely to continue pressure instead of
  retreating or guarding.
- Offensive plans win close score ties, while a clearly superior counter or
  bait can still override aggression.
- Random score noise was reduced. The bot remains conditionable, but it should
  no longer throw away as many strong positions.
- No hidden information, damage, health, C rules, or move legality changed.
  The bot still locks before the player's current choice.

### v0.2.1 fix

- Fixed the typed `Array[Vector2i]` route-copy error that appeared after
  selecting Sprint with **S** and clicking its first tile. The same shared
  route handler now works safely for Dodge as well.

## Brawler kit

1. **Drive Punch** — Choose a straight route up to three tiles. The route itself is threatened, the hit pushes two tiles, and a breakable wall in the route turns it into a Breach Drive.
2. **Sweeping Hook** — Step one tile and cover a short, wide fan. It is useful against lateral movement, can catch Jump landings, and opens a manual juggle on a clean hit.
3. **Clinch Throw** — Stay in place and choose one adjacent interception square. If the bot's route enters it, the Brawler grabs and launches it.
4. **Meteor Break** — Spend 3 C, leap to a square within four tiles, and strike a cross-shaped area. It can land on and destroy a breakable wall.
5. **Directional Guard** — Stay anchored and face one lane. A normal attack entering from that side is blocked and countered. Attacks from another direction bypass it; Specials are only softened.
6. **Dodge** — Move along a one- or two-tile cardinal route without attacking.
7. **Sprint** — Move along a player-built route of up to four cardinal tiles. It closes distance quickly, but the entire route can be intercepted and it receives no Dodge reward.
8. **Jump Arc** — Choose an open landing square two or three tiles away. It clears terrain and low attacks, but high attacks can catch the landing for a manual aerial combo. Using it starts a two-exchange cooldown.

## Chainfighter bot kit

- **Chain Lash** — A four-tile line that pulls on hit.
- **Orbit Sweep** — A one-tile entry followed by a wide knockback sweep.
- **Anchor Snare** — A predicted three-tile interception zone.
- **Skyhook Cyclone** — A 3 C repositioning Special with a large landing ring.
- The bot also has directional Guard, one- or two-tile Dodge routes, four-tile
  pursuit Sprints, and terrain-clearing Jump Arcs.

The bot evaluates position, terrain, C, health, recent categories, category
transitions, actual possible routes, exchange momentum, and a small amount of
deliberate unpredictability. It strongly considers Sprint when the fighters are
too far apart, presses after winning an exchange, and can learn to attack
repeated player movement. It never reads the move currently being selected.
Repeating a pattern makes that pattern easier for the bot to exploit, but the
bot can still be conditioned into the wrong read.

## Mind-game rewards

- A clean attack, correct Guard counter, successful escape, or Dodge that baits Guard earns 1 C.
- Sprint never earns the escape or Guard-bait C rewards; those remain exclusive to Dodge.
- Jump also earns no evade or Guard-bait C. Its reward is terrain clearance and
  avoiding ground-height attacks; its risks are the cooldown and a high-attack launch.
- Catching a Jump starts a juggle but no longer awards an automatic bonus hit.
- Each correctly predicted air lane adds 1 damage. Misses end the combo.
- C caps at 5.
- Specials cost 3 C, and spent C returns to the arena as collectible shards.
- Guard stays in place; Dodge always relocates; attacks use distinct shapes and routes.
- There are no accuracy rolls, reaction tests, or hidden damage rolls. The only
  frame-by-frame layer is the short, deterministic air-lane mind game.
- Brown walls break immediately from valid Breach attacks or knockback.
- Tall armored walls absorb three knockback impacts, wall-bounce fighters while
  they survive, and break on the third impact.

## What to test

Play at least five matches before changing balance. Pay attention to:

- whether the bot feels readable without feeling solved;
- whether choosing the route matters as much as choosing the action;
- whether Guard and Dodge feel substantially different;
- whether Sprint solves dead space without replacing Dodge;
- whether Jump feels meaningfully different from both Sprint and Dodge;
- whether the two-exchange Jump cooldown is enough or should become three;
- whether high-attack landing reads are understandable before they resolve;
- whether manual air-lane reads feel like you are performing the combo yourself;
- whether defending an air combo feels possible but tense;
- whether armored-wall bounces create intentional combo setups;
- whether three wall impacts is the right durability;
- whether all three normal attacks create distinct reads;
- whether the ground exchange remains weighty despite the short aerial decisions;
- whether players deliberately use armored walls, breakable walls and C shards;
- whether the match creates memorable conditioning and counter-conditioning moments.
