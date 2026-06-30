# Android Export Guide — Everest: Summit 8849

## Prerequisites

| Requirement | Version | Notes |
|---|---|---|
| Android SDK | API 34 | via Android Studio or Godot's download |
| JDK | 17+ | OpenJDK recommended |
| Godot | 4.4 | must match project version |
| adb | any | for device deployment |

---

## 1. Install Android Build Templates

In the Godot Editor:
**Project → Install Android Build Templates…**

This creates an `android/` directory in the project root.

---

## 2. Configure Android SDK in Editor Settings

**Editor → Editor Settings → Export → Android**

| Field | Example path |
|---|---|
| Android Sdk Path | `C:\Users\you\AppData\Local\Android\Sdk` |
| Java Sdk Path | `C:\Program Files\Eclipse Adoptium\jdk-17.0.x` |

---

## 3. Enable USB Debugging on Your Device

1. **Settings → About Phone** — tap **Build Number** 7× to unlock Developer Options
2. **Settings → Developer Options → USB Debugging** — enable
3. Connect device via USB and accept the RSA fingerprint prompt on the device

---

## 4. Debug Build (sideloading / testing)

1. In Godot: **Project → Export…**
2. Select the **Android** preset
3. Click **Export Project** (leave keystore fields blank — Godot uses its debug keystore automatically)
4. Output: `builds/everest_summit_8849.apk`

Install via adb:
```bash
adb install -r builds/everest_summit_8849.apk
```

Or use **Remote Deploy** in Godot's top toolbar for one-click install + launch.

---

## 5. Release Build (Google Play)

### Generate a release keystore (one-time)
```bash
keytool -genkeypair -v \
  -keystore everest_release.keystore \
  -alias everest \
  -keyalg RSA -keysize 2048 -validity 10000
```

### Fill in export_presets.cfg
```
keystore/release           = "path/to/everest_release.keystore"
keystore/release_user      = "everest"
keystore/release_password  = "your_password"
```

> **Keep the keystore file and password secret — losing them means you cannot update the app on Play Store.**

### Export signed APK
**Project → Export → Android → Export Release**

---

## Build Settings at a Glance

| Setting | Value |
|---|---|
| Package name | `com.everestgame.summit8849` |
| Version code | `1` |
| Version name | `1.0.0` |
| Min SDK | 24 (Android 7.0) |
| Target SDK | 34 (Android 14) |
| Architecture | arm64-v8a |
| Orientation | Portrait |
| Renderer | Mobile (GLES3) |
| Permissions | VIBRATE, WAKE_LOCK |

---

## Adding Audio Assets

Sound effects are wired but `.ogg` files are not yet included.
To add sounds:

1. Place `.ogg` files in `game/assets/audio/sfx/`
2. Register them from any autoload `_ready()`:

```gdscript
AudioManager.register_sfx("jump",       load("res://assets/audio/sfx/jump.ogg"))
AudioManager.register_sfx("land_soft",  load("res://assets/audio/sfx/land_soft.ogg"))
AudioManager.register_sfx("land_hard",  load("res://assets/audio/sfx/land_hard.ogg"))
AudioManager.register_sfx("axe_swing",  load("res://assets/audio/sfx/axe_swing.ogg"))
AudioManager.register_sfx("axe_embed",  load("res://assets/audio/sfx/axe_embed.ogg"))
AudioManager.register_sfx("checkpoint", load("res://assets/audio/sfx/checkpoint.ogg"))
AudioManager.register_sfx("death",      load("res://assets/audio/sfx/death.ogg"))
AudioManager.register_sfx("summit",     load("res://assets/audio/sfx/summit.ogg"))
```

BGM per zone:
```gdscript
AudioManager.register_bgm(GameManager.Zone.BASE_CAMP,  load("res://assets/audio/bgm/base_camp.ogg"))
AudioManager.register_bgm(GameManager.Zone.DEATH_ZONE, load("res://assets/audio/bgm/death_zone.ogg"))
# etc.
```

---

## Touch Controls

The built-in overlay (`TouchControls.gd`) fires `InputEventAction` events so
gameplay code stays platform-agnostic. Controls appear automatically;
keyboard bindings still work on desktop for development.
