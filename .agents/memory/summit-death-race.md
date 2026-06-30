---
name: Summit/death race fix
description: Pattern for guarding the summit sequence against concurrent death events
---

## Rule
Any function that awaits inside a SUMMIT handler must:
1. Guard _on_player_died to return early when current_state == SUMMIT
2. Check current_state == SUMMIT again after every await before continuing
3. Halt damage ticking in HealthSystem._process when current_state == SUMMIT

**Why:** EventBus signals are synchronous; cold damage can fire player_died while the summit screen await is in progress (3s timer). Without the guards, the respawn sequence runs concurrently with the summit overlay, producing contradictory UI state (respawned player + summit stats panel both visible).

**How to apply:** Any new game-ending sequence (chapter clear, escape sequence, etc.) that uses create_timer().timeout should apply the same three-point pattern.
