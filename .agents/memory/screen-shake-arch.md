---
name: Screen shake architecture
description: How screen shake is wired in Everest: Summit 8849
---

## Rule
ScreenShake.gd is instantiated at runtime as a child of Camera2D by Level._spawn_screen_shake().
It reads its parent as Camera2D in _ready() and modifies camera.offset via Tween.

**Triggering a shake:**
```gdscript
EventBus.screen_shake.emit(intensity, duration)
# intensity: 0.0..1.0 (1.0 = ±12 px max offset)
# duration:  seconds
```

**Callers:**
- Player._physics_process: hard landing (intensity proportional to impact speed, 0.10..0.70, duration 0.30s)
- HealthSystem._die: death (1.0, 0.50s)
- Checkpoint._on_body_entered: checkpoint activation (0.25, 0.20s)
- Main._on_summit_reached: summit (0.60, 0.80s)

**Why:** All callers use EventBus so they have no direct reference to the camera or ScreenShake node.
