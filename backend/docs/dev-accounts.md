# Developer accounts (DAC)

Author: Angel Mendez and Codex, working with the Blackwood Manor team.

DAC gives designated teammates a Claude chat inside the game for drafting dialogue, brainstorming clues, and discussing text they enter. Developers connect through the same browser approval flow as players, then open **Settings → Dev Console** while exploring any manor room. Closing Settings resumes the room. **Dev Console** is also in the title screen's Settings once a developer account is connected.

## Set up a test backend

Use a development MongoDB database for manual tests. Follow the [Windows setup guide](../SETUP_WIN.md) for the backend environment, including `ANTHROPIC_MODEL` and the API key encryption configuration. Run these commands from `backend/` with the project's virtual environment active.

```powershell
python manage.py migrate
python manage.py setup_developers
python manage.py runserver
```

Run `setup_developers` after migrations on each backend that should grant console access. It creates the group and assigns its permission, and it is safe to run again. In Django admin, open **Users**, select a test user's account, add **Developers** under **Groups**, and save. To revoke the grant, remove the account from that group. Django's permission checks also honor explicit grants and active superusers, so use an ordinary account for the player test.

The setup uses `auth_group` for **Developers**, `auth_permission` for `accounts.use_dev_console`, and `auth_group_permissions` to link them. Adding a teammate creates a membership in `auth_user_groups` linked to their existing `auth_user` record. Django stores direct grants in `auth_user_user_permissions`.

## Game API

Both endpoints take the existing `Authorization: Bearer <game token>` header. They use the [dialogue API error format](dialogue-api.md#error-responses).

| Endpoint | Contract |
|---|---|
| `GET /api/account/capabilities/` | Returns `{"dev_console":true}` or `{"dev_console":false}` for the connected account. Godot refreshes this when room Settings opens. |
| `POST /api/dev-console/message/` | Accepts `message` and optional `history`, and returns `{"reply":"…"}`. Django checks the current permission before validating the body, loading the key, or calling Claude. |

The message is a nonblank string of up to 1,000 characters. The optional history contains up to four completed exchanges in chronological order. Each exchange has a `message` of up to 1,000 characters and a `reply` of up to 4,000 characters. For example, a follow-up request can send this body.

```json
{
  "message": "Give me another clue idea.",
  "history": [
    {"message": "Suggest a clue involving a letter.", "reply": "Use a letter with a broken seal."}
  ]
}
```

Django supplies the console prompt and sends the message and history to Anthropic using the connected developer's saved key. The console allows 10 requests per minute per account and up to 800 output tokens per reply. Godot keeps the four exchanges in memory across room changes. **New Chat**, disconnect, or loss of console access clears that history. Player dialogue has its own endpoint and save history.

A missing or invalid token returns `401`. A signed-in account without permission gets `403 dev_console_forbidden`. A missing saved key gets `409 api_key_missing`. A throttled request returns `429`.

## Manual smoke test

1. From the repo root on desktop, set `$env:BLACKWOOD_BACKEND_URL = "http://127.0.0.1:8000"` before launching Godot. For an Android test export, configure the build to use a reachable HTTPS test backend. [Backend URL setup](../../game/docs/backend-url.md)
2. Connect a regular player account on the title screen. Enter the manor and open Settings. Check that **Dev Console** is absent and that regular NPC interviews work. With a valid game token for this account, a direct console POST should return `403`.
3. Connect the developer account and save its Anthropic key through **Manage API Keys**. Enter the manor and open **Settings → Dev Console**. Send a message, ask a follow-up, and confirm **New Chat** clears the transcript. Check **Back** or Escape returns to Settings and closing Settings restores movement. On Android, repeat using touch and the on-screen keyboard.
4. Open the console and remove the test account from **Developers** in Django admin. Send another message without reconnecting. The console should close, its button should disappear, and the account should stay signed in as a player.
