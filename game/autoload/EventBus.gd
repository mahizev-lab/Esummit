## EventBus.gd
## Global signal hub — all game systems communicate through here.
## Keeps scenes decoupled: emitters don't need references to listeners.
extends Node

# ─── Player signals ─────────────────────────────────────────────────
signal player_died
signal player_respawned(checkpoint_index: int)
signal player_reached_summit

# ─── Stamina signals ─────────────────────────────────────────────────
signal stamina_changed(current: float, maximum: float)
signal stamina_depleted
signal stamina_recovered

# ─── Oxygen signals ──────────────────────────────────────────────────
signal oxygen_changed(current: float, maximum: float)
signal oxygen_depleted
signal oxygen_tank_used(tanks_remaining: int)

# ─── Weather signals ─────────────────────────────────────────────────
signal weather_changed(new_weather: String)
signal wind_strength_changed(strength: float)
signal blizzard_started
signal blizzard_ended

# ─── Checkpoint / Save signals ───────────────────────────────────────
signal checkpoint_reached(index: int)
signal game_saved
signal game_loaded

# ─── Inventory signals ───────────────────────────────────────────────
signal item_added(item_id: String, quantity: int)
signal item_removed(item_id: String, quantity: int)
signal item_used(item_id: String)
signal inventory_opened
signal inventory_closed

# ─── Upgrade signals ─────────────────────────────────────────────────
signal upgrade_purchased(upgrade_id: String)
signal gear_score_changed(new_score: int)

# ─── Ice axe / rope anchor signals ──────────────────────────────────
## Emitted when the player uses a rope or ice screw from inventory.
## Level listens and spawns an IceScrewAnchor at world_pos.
signal rope_anchor_deployed(world_pos: Vector2)

# ─── Health signals ──────────────────────────────────────────────────
signal health_changed(current: float, maximum: float)
signal health_depleted
signal frostbite_changed(stage: int)   # 0 = none  1 = mild  2 = severe
## Emitted by HealthSystem.take_damage() for non-cold sources (fall, hypoxia).
## HUD uses this to briefly flash the screen red/orange.
signal damage_flash(source: String)

# ─── UI signals ──────────────────────────────────────────────────────
signal show_notification(message: String, duration: float)
signal altitude_changed(meters: float)
signal game_paused(is_paused: bool)

# ─── Camera / VFX signals ────────────────────────────────────────────
## Shake the Camera2D.  intensity 0..1 (1 = full ±12 px), duration in seconds.
signal screen_shake(intensity: float, duration: float)
## Fired by GameManager when the player enters a new altitude zone.
signal zone_changed(new_zone: int)
