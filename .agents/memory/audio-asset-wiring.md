---
name: Audio asset wiring
description: How to add .ogg sound effects and BGM to the game once assets exist
---

## Rule
All SFX and BGM are wired through AudioManager named slots, not hardcoded paths.
All slots default to null; AudioManager.play_event() silently returns when null.

**How to add sounds:**
```gdscript
AudioManager.register_sfx("jump", load("res://assets/audio/sfx/jump.ogg"))
AudioManager.register_bgm(GameManager.Zone.DEATH_ZONE, load("res://assets/audio/bgm/dz.ogg"))
```
Call these from any autoload or scene _ready() — they are no-ops until called.

Named SFX slots (all currently null):
jump, land_soft, land_hard, axe_swing, axe_embed, axe_return,
footstep_rock, footstep_snow, checkpoint, item_use, death, blizzard_start, summit

**Why:** Keeps gameplay code asset-agnostic; no paths scattered across scripts.
See README_EXPORT.md for the full registration example.
