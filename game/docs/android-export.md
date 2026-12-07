# Android export and the debug APK

Author: Sean Wallace, with Claude Code (Anthropic).

The game targets Android, but until this change nobody had exported an APK, and the repository had no export settings. Some problems only show up on a real device: touch controls, the on-screen keyboard covering the dialogue question box, HTTPS to the backend, screen aspect and notches, and saved games. This change adds an Android export preset and a CI workflow that builds a debug APK, so the team can test on phones before the demo instead of after.

## Export preset

[game/export_presets.cfg](../export_presets.cfg) has one preset, named `Android`:

- Debug-signed APK, app name "Blackwood Manor", package `edu.farmingdale.blackwood`.
- Architectures: `arm64-v8a` for phones and the Quest 3, `x86_64` for desktop emulators.
- **Internet** permission on, so the game can reach the backend.
- Exports all resources, plus `config/*.json`, so [config/backend.json](../config/backend.json) is in the APK.
- No Gradle build, so the `game/android/` build template isn't needed.

The file holds no keystore passwords. Godot keeps those in `game/.godot/export_credentials.cfg`, which isn't committed.

## CI workflow

[.github/workflows/android-apk.yml](../../.github/workflows/android-apk.yml) is a separate workflow from `ci-cd.yml` and doesn't affect the backend image. It:

1. Installs Godot 4.7.2 and its Android export templates. Both are cached.
2. Points Godot at the runner's Android SDK and Java 17.
3. Signs with the shared debug key from the `ANDROID_DEBUG_KEYSTORE_BASE64` repository secret, so any newer build can be installed over an older one. If the secret isn't set (or the PR comes from a fork, which doesn't get secrets), it signs with a throwaway key and shows a warning on the run.
4. Exports the APK, then checks both ABIs, `config/backend.json`, and the [bundled investigation soundtrack](game-audio.md#audio-credits).
5. Uploads the APK as the artifact `blackwood-debug-apk`, kept for 14 days.

### When it runs

On pull requests to `main` and pushes to `main`, but only when files under `game/` or the workflow file itself change. A build that touches only the backend, docs or other CI files produces no APK. It can also be started by hand from the Actions tab (Run workflow) once it is on `main`.

### Turning it off

To stop APK builds without deleting anything, open **Actions → Android APK → ⋯ → Disable workflow**. Choose **Enable workflow** to turn it back on. This needs write access to the repository. The export preset stays either way, because local exports use it too.

### Signing key (one-time setup)

Every build should be signed with the same key, or Android refuses to install one build over another. The key is a debug keystore stored in a repository secret. Someone who can manage the repository's Actions secrets runs this once:

```sh
keytool -genkeypair -keystore android-debug.keystore -storepass android -keypass android \
  -alias androiddebugkey -keyalg RSA -keysize 2048 -validity 10000 \
  -dname "CN=Android Debug,O=Android,C=US"
base64 -w0 android-debug.keystore | gh secret set ANDROID_DEBUG_KEYSTORE_BASE64 --repo ethanmiku/CSC325_CAPSTONE
```

The alias (`androiddebugkey`) and password (`android`) must match, because the workflow uses them. Don't commit the keystore. Keep a copy somewhere safe: if it's lost, a new key means everyone has to uninstall and reinstall.

## Installing the APK

1. Open the workflow run in the Actions tab, download `blackwood-debug-apk` and unzip it.
2. Then either:
   - copy `blackwood-debug.apk` to the phone and open it (allow "install unknown apps" for your file manager or browser when Android asks); or
   - with USB debugging on, run `adb install -r blackwood-debug.apk`.

If the install fails with a signature error, one of the two builds was signed with a throwaway key (see the run's warnings). Uninstall the old copy first. Uninstalling deletes the game's local saves.

**Quest 3:** turn on Developer Mode in the Meta Horizon phone app, then install with `adb` or SideQuest. The game opens as a flat window under Unknown Sources. Pointer and hand input act as a single touch, so a phone is still needed to test the touch controls properly.

**iPhone:** iOS can't run APKs. Use a browser-based Android emulator (such as Appetize.io) or an Android emulator on a computer.

## Building locally

This needs the Godot 4.7.2 export templates (Editor → Manage Export Templates), JDK 17, and the Android SDK (platform-tools and build-tools), with both paths set under Editor Settings → Export → Android. Then, from the repository root:

```sh
godot --headless --path game --import
mkdir -p builds
godot --headless --path game --export-debug "Android" "$PWD/builds/blackwood-debug.apk"
```

`builds/` is gitignored.
