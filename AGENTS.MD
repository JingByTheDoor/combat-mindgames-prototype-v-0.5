We are continuing “Combat Mindgames,” a Godot 4 prototype.

Before changing anything, read README.md and scripts/main.gd completely. v0.5 is the authoritative version; older ZIPs are only history.

Core vision:
- A top-down, grid-based 1v1 fighting game focused heavily on mind games.
- Players secretly choose spatial plans; outcomes are deterministic, with no accuracy rolls or reaction-test execution.
- This must not become “HUSTLE with fewer choices and more animations.”
- The player chooses attacks, routes, guarded lanes, landing squares, and aerial follow-ups. The game may create spectacular contextual animation, but it must never choose the best option for the player.
- The invisible backstage system handles legality and choreography only. No AI adviser, recommendations, percentages, or spotlight on “the machine.”
- Environmental interaction, contextual animation, aerial combat, effects, and overall coolness are extremely important.

Current system:
- Human Brawler versus aggressive Chainfighter bot.
- Bot locks its move before player input and must never cheat.
- Each character has exactly 3 normal attacks plus 1 Special.
- Directional Guard stays anchored.
- Dodge uses an explicit 1–2-tile route.
- Sprint uses an explicit route up to 4 tiles.
- Jump selects a landing square 2–3 tiles away and has a 2-exchange cooldown.
- Launches and wall bounces open manual aerial follow-ups. Each additional hit requires the attacker to predict one of three defender drift lanes. Wrong prediction ends the combo.
- Brown walls break immediately. Armored walls absorb 3 impacts, cause wall-bounce launches while surviving, and then break.
- C caps at 5; Specials cost 3 C.

Important technical history:
- The user’s Godot configuration treats type-inference warnings as errors.
- Use explicit GDScript types around Dictionary values, loop values, Boolean expressions, and Variant-returning helpers.
- Array.duplicate() returns a generic Array; never assign it directly to Array[Vector2i]. Create an explicitly typed copy.
- Static analysis previously missed runtime typed-array errors. Actually launch and test the project in Godot, not merely inspect the script.
- v0.5 passed static checks but has not yet been properly tested inside Godot.

Immediate priority:
1. Run v0.5 in Godot.
2. Test Jump, its cooldown, player and bot aerial follow-ups, failed combo reads, wall bounces, and armored-wall destruction.
3. Fix any engine/runtime errors before adding features.
4. Preserve combat rules unless the user specifically approves a design change.
5. Keep combat logic separated from presentation because a major character-art, animation, VFX, destruction, and audio pass will eventually be required.