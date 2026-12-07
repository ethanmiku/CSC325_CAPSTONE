# Backend URL

Author: Sean Wallace, with Claude Code (Anthropic).

The `ClaudeDialogue` autoload sends NPC dialogue to the Django backend. It used to have `http://127.0.0.1:8000` hardcoded in `claude_dialogue.gd`, which only reaches a backend on the same device as the game. Now that the backend is hosted ([backend/docs/deployment.md](../../backend/docs/deployment.md)), the address lives in a config file that anyone can find and edit without touching the script.

## Where the URL comes from

When the game starts, `GameAuth` resolves one URL for browser approval, account management, and NPC dialogue. It picks the first of these that is set:

1. The `BLACKWOOD_BACKEND_URL` environment variable.
2. `base_url` in [game/config/backend.json](../config/backend.json):

   ```json
   {
   	"base_url": "https://blackwood.mozzydash.com"
   }
   ```

A trailing slash is removed. If neither is set, the game logs an error naming the file, and dialogue requests fail with `network_error`.

## Using a local backend

Start the backend (see the setup guides linked from the README), then launch Godot with the variable set, for example on Linux or macOS:

```sh
BLACKWOOD_BACKEND_URL=http://127.0.0.1:8000 godot --path game
```

On Windows PowerShell, run `$env:BLACKWOOD_BACKEND_URL = "http://127.0.0.1:8000"` and start Godot from the same window. The variable has to be set before Godot starts.

Editing `backend.json` works too, but don't commit a local address: it would point every teammate's game and the Android build at their own device.

`127.0.0.1` is the device running the game, so a phone can't reach a backend on your computer that way.

## Android

- `backend.json` must be included in the export. The Android preset in [game/export_presets.cfg](../export_presets.cfg) adds `config/*.json` to its include filter, and the APK workflow fails if the file is missing from the APK. See [android-export.md](android-export.md).
- The Android export preset needs the **Internet** permission, or the game can't reach the server. The committed preset has it turned on.
