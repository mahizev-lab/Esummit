# CI — Android APK Build

## How it works

The GitHub Actions workflow (`.github/workflows/build-android.yml`) runs on every push to `main`/`master` and produces a signed debug APK as a downloadable artifact.

### Steps the workflow performs

| Step | What it does |
|------|-------------|
| Java 17 | Required by Godot 4's Android export toolchain |
| Android SDK | Installs `platforms;android-34` + `build-tools;34.0.0` using the SDK already on the ubuntu-22.04 runner |
| Godot 4.4 headless | Downloads the official Linux binary from GitHub releases |
| Export templates | Downloads `Godot_v4.4-stable_export_templates.tpz` and installs it |
| Keystore | Generates a fresh debug keystore (`CN=Android Debug`) each run — no secrets required |
| `patch_export_presets.py` | Injects the keystore path/alias/password into `game/export_presets.cfg` |
| Placeholder assets | Creates `icon.png` (192×192) and `splash.png` (1080×1920) if not committed |
| Godot export | `godot --headless --export-debug "Android" builds/everest_summit_8849.apk` |
| Upload | APK uploaded as artifact named `everest-summit-8849-debug-run<N>`, retained 30 days |

---

## First-time setup

### 1. Push to GitHub

```bash
# In your Replit shell (or locally):
git remote add origin https://github.com/<you>/<repo>.git
git push -u origin main
```

### 2. Wait for the Actions run to complete

Go to **github.com/`<you>`/`<repo>`/actions** → click the latest run →
scroll to the bottom → click **`everest-summit-8849-debug-run1`** to download the APK zip.

### 3. Install on your Android device

```bash
unzip everest-summit-8849-debug-run1.zip
adb install everest_summit_8849.apk
```

Or copy the APK to your device and open it (enable *Install from unknown sources* in Settings → Security).

---

## Replacing placeholder assets

The workflow generates a solid-colour 192×192 `icon.png` and 1080×1920 `splash.png`
if those files are not committed. To use real assets, put them in `game/assets/`:

```
game/assets/icon.png         192×192  (launcher icon)
game/assets/splash.png       1080×1920 (boot splash)
```

Commit and push — the CI step will skip generation and use your files instead.

---

## Persistent keystore (optional)

By default each CI run generates a fresh keystore. This means you cannot *update*
an APK already installed on a device (Android requires the same signing key).

For a persistent key, generate it once locally and store it as a GitHub secret:

```bash
bash ci/generate_keystore.sh
```

Follow the printed instructions to add `KEYSTORE_BASE64`, `KEYSTORE_PASS`, and
`KEYSTORE_USER` as repository secrets, then switch the workflow to use the
`Persistent keystore (from secrets)` step documented inside the workflow file.

---

## ci/ scripts

| File | Purpose |
|------|---------|
| `patch_export_presets.py` | Injects keystore fields into `export_presets.cfg` |
| `make_placeholder_assets.py` | Generates minimal valid PNGs with stdlib only |
| `generate_keystore.sh` | One-time helper to create a persistent keystore + print its base64 |
