# Everest: Summit 8849

A 2D side-scrolling survival platformer for Android, built with Godot 4.4 and GDScript.  
Climb 3485 vertical metres through blizzards, icefalls, and death zones to reach the summit of Mount Everest.

---

## Project Structure

```
game/
├── project.godot             ← Godot project config, input map, autoloads
├── export_presets.cfg        ← Android APK export config
│
├── autoload/                 ← Global singletons (always loaded)
│   ├── GameManager.gd        ← Game state, altitude zones, gear score
│   ├── SaveSystem.gd         ← ConfigFile-based persistence
│   ├── AudioManager.gd       ← SFX pool + BGM + wind bus
│   └── EventBus.gd           ← Decoupled signal hub
│
├── scenes/                   ← Scene files (.tscn)
│   ├── Main.tscn             ← Root scene (HUD + Level + transitions)
│   ├── Level.tscn            ← Active mountain level + camera + parallax
│   ├── Player.tscn           ← CharacterBody2D with all sub-systems
│   ├── WeatherSystem.tscn    ← Particle emitters + weather timer
│   ├── Checkpoint.tscn       ← Save flag with activation area
│   └── Menu.tscn             ← Main menu (New / Continue / Settings)
│
├── scripts/                  ← GDScript logic files
│   ├── Main.gd               ← Root: transitions, pause, death → reload
│   ├── Level.gd              ← Altitude mapping, camera, checkpoint spawn
│   ├── Player.gd             ← Movement, jump, climb, ice axe, state machine
│   ├── StaminaSystem.gd      ← Stamina drain/regen, exhaustion
│   ├── OxygenSystem.gd       ← O₂ drain by altitude, hypoxia, tank use
│   ├── WeatherSystem.gd      ← Weather cycle, wind force, particles
│   ├── Checkpoint.gd         ← Activation trigger → SaveSystem
│   ├── Inventory.gd          ← Item DB, add/remove/use, weight
│   ├── UpgradeSystem.gd      ← Upgrade catalogue, purchase, stat bonuses
│   ├── TouchControls.gd      ← Virtual joystick + buttons → InputEvents
│   └── Menu.gd               ← Menu transitions, new/continue game
│
├── ui/                       ← HUD and overlay scenes + scripts
│   ├── HUD.tscn / HUD.gd     ← Altitude, stamina/O₂ bars, notifications
│   ├── PauseMenu.tscn / .gd  ← Pause overlay with save/quit
│   └── InventoryUI.tscn / .gd ← Inventory grid + upgrade shop
│
├── levels/                   ← (Step 7) Level-specific tilemap data
│   └── everest_full.tscn
│
├── components/               ← (Future) Reusable scene components
│
├── assets/
│   ├── sprites/              ← Player, terrain, items, UI sprites
│   │   └── items/            ← Item icons (o2_tank, energy_bar, rope…)
│   ├── sounds/               ← SFX + BGM audio files
│   ├── fonts/                ← Custom fonts (bold mountain feel)
│   └── shaders/              ← Ice glow, snow overlay, fog shaders
│
└── android/                  ← Android-specific: keystore, gradle overrides
```

---

## Build Steps (approved one at a time)

| # | Feature | Status |
|---|---------|--------|
| 1 | Project foundation — structure, project.godot, all stubs | ✅ Done |
| 2 | Player physics — walk, jump, coyote, double-jump | 🔲 Next |
| 3 | Ice-axe mechanic — embed, hang, haul, release | 🔲 |
| 4 | Stamina system — drain/regen, exhaustion, HUD bar | 🔲 |
| 5 | Oxygen system — altitude drain, O₂ tanks, hypoxia | 🔲 |
| 6 | Dynamic weather — wind physics, snow/blizzard particles | 🔲 |
| 7 | Level design — tilemap terrain, hazards, scrolling camera | 🔲 |
| 8 | Checkpoint save — flag scenes, persistence, respawn | 🔲 |
| 9 | Inventory + Upgrades — item use, gear shop, stat bonuses | 🔲 |
| 10 | Touch controls — virtual joystick + action buttons | 🔲 |
| 11 | Android export — APK build, signing, manifest | 🔲 |

---

## Key Decisions

- **One-file-per-system**: Each sub-system (Stamina, Oxygen, Weather) is its own GDScript child node, not embedded in Player. Keeps files short and testable.
- **EventBus pattern**: All cross-system communication goes through `EventBus.gd` signals. No direct node references between unrelated systems.
- **Altitude is real**: World Y-position maps to real metres above sea level (5364–8849 m). Zone thresholds drive O₂ drain and weather probability tables.
- **SaveSystem is ConfigFile**: No custom binary format — ConfigFile is human-readable, survives Godot version bumps, and works identically on Android.
- **Touch controls inject InputEvents**: `TouchControls.gd` fires `InputEventAction` into the Godot input queue so all gameplay code stays platform-agnostic.

---

## Running in Godot 4.4

1. Open Godot 4.4 → Import → select `game/` folder.
2. Let the import finish (first run takes ~30 s).
3. Press ▶ to run from `scenes/Menu.tscn`.
4. For Android: Project → Export → Android → set keystore → Export APK.

---

## Android Export Prerequisites

1. Install Android SDK (API 34) + NDK.
2. In Godot: Editor → Editor Settings → Export → Android → set SDK path.
3. Generate a keystore: `keytool -genkey -v -keystore everest.keystore -alias everest -keyalg RSA -keysize 2048 -validity 10000`
4. Set keystore path in `export_presets.cfg` or via the Export dialog.
