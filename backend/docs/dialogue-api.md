# NPC Dialogue API Contract

Health is public. NPC dialogue uses a game token and the authenticated player's
saved Anthropic key. Automated tests mock Claude. Codex added player-key selection
and account-scoped history so each player uses their own Claude account and sees
only their own conversation context.

## Scope

Godot sends a bearer token, a game session ID, an NPC ID, the player's message,
the current day, and discovered evidence IDs.
Django identifies the player from the token and uses that account to load the
saved key and recent exchanges before generating a Claude reply. The NPC's
profile supplies the authoritative case facts.

The versioned [NPC system prompt](../prompts/npc_dialogue_v1.txt) lives in
`backend/prompts/`. The Django prompt builder fills in the selected NPC's
profile before sending it to Claude. Codex moved the existing wording into
the template so the team can track prompt revisions in Git. A mocked HTTP
test checks the complete system prompt sent by the Claude SDK.

## Dialogue evaluation

From `backend/`, run the full suite with:

```sh
python manage.py eval_dialogue --settings=config.settings_ci
```

Codex added 15 interview cases against the seeded Arthur and Clara profiles.
The command sends three separately authored fixture replies per case through
the dialogue service with Claude mocked. It prints a JSON report with scores,
failed case IDs, the prompt version, and the run mode. Add
`--output dialogue-eval.json` to also save the report.

- Grounding requires 90% of replies to match the expected facts or uncertainty
  and avoid each case's listed unsupported claims.
- Consistency requires 90% of cases to produce the same recognized factual
  answer across all three replies. Different wording can match the same answer.
  A repeatedly recognized wrong answer can pass consistency and fail grounding.

The checks use case-specific text patterns. Unlisted hallucinations can slip
through and an unrecognized paraphrase can fail. To measure live behavior,
run `python manage.py eval_dialogue --live --settings=config.settings` with the
backend settings, `ANTHROPIC_API_KEY`, and `ANTHROPIC_MODEL` configured. Both modes use seeded
profiles without connecting to MongoDB. The live command makes 45 requests
and can reveal model changes on the covered cases.

Codex updated the Day 1 profiles and evaluation after PR #78. Arthur explicitly
does not know where the noise came from, and Clara could not tell which sound
came first. The evaluation accepts supported expressions of uncertainty and
still rejects definite source or timing claims in those cases. To use the new
prompt facts in an existing database, refresh Arthur and Clara's stored
profiles from the updated seed defaults. From `backend` on the configured host,
run `python manage.py seed_npc_profiles --update`. This refreshes the Day 1
facts for Arthur and Clara and seeds either profile in full if it is missing.
Codex added this option and regression coverage for replies that hedge before
claiming a source for the noise.

## Database setup

With MongoDB configured, run these commands from `backend` to apply the schema
and seed the sample NPC profiles:

```sh
python manage.py migrate
python manage.py seed_npc_profiles
```

Migration `accounts.0002_game_auth` adds the link and token collections.
Migration `dialogue.0003_dialogueexchange_owner` adds the nullable `user_id`
reference and account-scoped history index to `dialogue_dialogueexchange`.
It preserves existing exchanges as ownerless records. Authenticated dialogue
excludes those records because the old fields cannot establish ownership.

The seed command creates missing profiles for Arthur (`butler`) and Clara
(`clara_blackwood`) with provisional story facts. It preserves existing profiles.
To retire a seeded NPC, remove its entry from the seed command, delete its
MongoDB profile, and remove any game interactions that use its ID.

## Connection and conventions

- The default URL is `https://blackwood.mozzydash.com`, configured in `game/config/backend.json`.
  `BLACKWOOD_BACKEND_URL` overrides it for account linking, account management, and dialogue.
  Use `http://127.0.0.1:8000` for local desktop development. See the [Godot backend URL guide](../../game/docs/backend-url.md).
- Use the trailing slash shown on each endpoint.
- Request bodies use `Content-Type: application/json`.
- Responses use JSON. Clients should send `Accept: application/json`.
- Requests and responses use UTF-8.
- Send `Authorization: Bearer <access_token>` on dialogue requests. Obtain the
  token through [game account linking](accounts.md#game-account-linking).
- Browser approval uses the Django session and a CSRF-protected form. The
  JSON dialogue endpoint authenticates with the bearer header.
- Godot calls Django only. The Claude API key stays on the backend.

Use a reachable HTTPS backend URL on Android. The loopback default points to the
device running Godot. The title screen supports account linking. The dialogue test scene is the current place to try live interviews.

### Claude configuration

Install `backend/requirements.txt` in the project virtual environment. For player
dialogue, set these values in `backend/.env`:

```dotenv
ANTHROPIC_MODEL=your-selected-available-model-id
API_KEY_ENCRYPTION_KEY=your-environment-fernet-key
```

Use a model ID available to the players' Anthropic accounts. See [API key storage](accounts.md#api-key-storage)
for generating a Fernet key. Servers that read or write the same saved-key records
need the same encryption key. Restart Django after changing `.env`.
Players save their Anthropic keys on `/accounts/`. Django decrypts the saved key
for each request. The optional server `ANTHROPIC_API_KEY` is for the manual live
evaluator. Player dialogue has no server-key fallback.

The backend requests at most 300 output tokens, uses a 30-second SDK network
timeout, and disables SDK retries. The Godot client's timeout should allow extra
time beyond the backend timeout to receive a JSON error response.

## GET /api/health/

Checks whether the Django API is reachable. Does not call Claude or query MongoDB,
and does not establish whether either external service is available.

No request body is required.

### Success: 200 OK

```json
{
  "status": "ok"
}
```

## POST /api/dialogue/message/

Generates one NPC reply using saved history for the authenticated player, playthrough,
and NPC. The backend limits dialogue to 20 requests per minute per account.

### Request

Investigation progress support was added by OpenAI Codex. A player's current
day and clues let freeform interviews follow the manor's scripted disclosures.

```json
{
  "game_session_id": "4ff6d7d4-a7e5-48b1-ae5f-74c2409eb62f",
  "npc_id": "butler",
  "message": "Have you heard about the watch?",
  "current_day": 2,
  "discovered_evidence_ids": ["blackwood_broken_pocket_watch"]
}
```

| Field | Type | Rules |
| --- | --- | --- |
| `game_session_id` | String | Required. A UUID generated by the client for the current interview session. |
| `npc_id` | String | Required. Exact, case-sensitive NPC identifier, up to 100 characters. The default seed IDs are `butler`, `clara_blackwood`, `eve_appleton`, `benedict_saintclair`, and `victor_cain`. |
| `message` | String | Required. Trim leading and trailing whitespace and reject blank messages. Maximum 1,000 characters before trimming. |
| `current_day` | Integer | Day 1 through 3. Supply with `discovered_evidence_ids`. |
| `discovered_evidence_ids` | Array of strings | Unique IDs from the manor clue catalog, up to eight. An empty array is valid. Supply with `current_day`. |

The request must be a JSON object. Unknown fields, including `history` and
`user_id`, produce `400 invalid_request`. Django takes the account from the token.
Omitting both progress fields uses Day 1 with no clues. Supplying only one
field or invalid progress produces `400 invalid_request` before generation.

Django loads up to 10 complete exchanges matching the account, `game_session_id`,
and `npc_id`. It drops the oldest whole exchanges as needed to keep saved history
within 20,000 characters. Claude receives the remaining exchanges in
chronological order, followed by the new player message. Django supplies the
NPC instructions and case facts separately. Baseline profile facts are always
available. Additional facts come from server-owned disclosure rules and unlock
when the request meets the NPC's minimum day and required clue. Once unlocked,
they remain available on later days with that clue. This uses the client's
progress snapshot for normal gameplay. Django validates its format and catalog
IDs but does not independently verify clue discovery. Eve's confession is
reserved for the scripted ending.

### Success: 200 OK

```json
{
  "npc_id": "butler",
  "reply": "I was in the kitchen preparing dinner."
}
```

`reply` is nonempty text intended for display. Its wording varies between requests.
The backend uses a short output-token budget and limits successful replies to
4,000 characters so they can be reused in history. If generated output cannot be
returned within that limit, or Claude reports `stop_reason: max_tokens` (a cut-off
reply), return `502` with `ai_invalid_response`. The backend does not automatically
request a continuation or retry generation.

Django saves the player message and validated reply as one MongoDB document
before returning `200`. If generation fails, Django saves no exchange. If the
save fails, the endpoint returns an error.

### Follow-up example

```json
{
  "game_session_id": "4ff6d7d4-a7e5-48b1-ae5f-74c2409eb62f",
  "npc_id": "butler",
  "message": "Was anyone with you?"
}
```

Reuse the session ID across NPC switches and scene changes. Returning to Arthur
with the same session ID loads Arthur's earlier exchanges. Sending a message to
Clara with that session ID loads only Clara's exchanges. Godot creates a fresh
UUID on New Game and Continue. Starting fresh on Continue prevents dialogue from
later in the investigation from carrying over when an earlier save is restored.
The old session's documents remain in MongoDB.

Two accounts using the same playthrough UUID and NPC still get separate histories.

## Error responses

Application errors use this envelope:

```json
{
  "error": {
    "code": "invalid_request",
    "message": "The request contains invalid fields.",
    "details": {
      "message": ["This field must not be empty."]
    }
  }
}
```

`code` is a stable machine-readable value. `message` is readable text and may
change. `details` is optional; for validation errors it maps field paths (such as
`game_session_id`) to arrays of messages. Use `body` for whole-request errors.
Godot should branch on HTTP status and `code`, not on the wording of messages.

| HTTP status | Code | Meaning |
| --- | --- | --- |
| 400 | `invalid_request` | Malformed JSON, missing fields, incorrect types, or violated input limits. |
| 401 | `game_auth_required` | The request needs a game bearer token. |
| 401 | `game_token_invalid` | The token is invalid, expired, revoked, or belongs to an inactive account. |
| 404 | `npc_not_found` | The NPC ID is unsupported. |
| 405 | `method_not_allowed` | The route does not support the HTTP method. |
| 406 | `not_acceptable` | The requested response format does not allow JSON. |
| 409 | `api_key_missing` | The account has no saved Anthropic key. |
| 409 | `api_key_unreadable` | The saved key could not be decrypted. Save the key again from the account page. |
| 409 | `api_key_rejected` | Anthropic rejected the key or denied it access to the request. |
| 415 | `unsupported_media_type` | A request body uses an unsupported content type. |
| 429 | `dialogue_rate_limited` | The account exceeded the Django dialogue limit. Check `Retry-After`. |
| 429 | `ai_rate_limited` | Anthropic limited the request. Try again later. |
| 500 | `internal_error` | An unexpected backend failure occurred. |
| 502 | `ai_invalid_response` | Claude returned no usable text, a reply exceeding the response limit, or a reply cut off at the token limit. |
| 503 | `ai_unavailable` | The model or key encryption configuration is missing or unusable, or Django could not complete the provider request. |
| 504 | `ai_timeout` | The backend's Claude request timed out. |

Validate structure and field limits before resolving the NPC and calling Claude.
Invalid requests must not trigger paid generation. Error responses must not expose
API keys, NPC prompts, stack traces, or raw provider error bodies.

Clients must also handle network failures and non-JSON responses, which can occur
outside the Django API. A health response alone does not guarantee that a dialogue
request will succeed.

## Godot integration handoff

Start with a desktop Godot client and Django running on the same computer. Each
teammate can run their own local backend using the Windows or macOS setup guide.
`127.0.0.1` refers to the computer running the client; it does not reach a teammate's
computer. The shared hosted backend is described in [deployment.md](deployment.md).
The game uses it by default; launch Godot with
`BLACKWOOD_BACKEND_URL=http://127.0.0.1:8000` to use a local backend instead.

| Backend owner | Godot owner |
| --- | --- |
| Maintain the API contract and communicate changes. | Use the backend URL resolved by `GameAuth`. |
| Validate the game token and request, then return documented JSON responses. | Send the bearer token, `Content-Type: application/json`, and `Accept: application/json`. |
| Maintain NPC profiles, case facts, and prompts. | Send the ID of the NPC being interviewed. |
| Decrypt the player's saved key and configure the model, output budget, and timeout. | Keep the Anthropic key out of Godot. Store the game token in memory. |
| Generate replies and translate provider failures. | Display loading, replies, and errors; allow only one pending send. |
| Test backend behavior and document setup. | Reuse the current interview session UUID across messages until New Game or Continue. |

1. Check `GET /api/health/` to confirm connectivity.
2. Open `game/maps/dialogue_test/dialogue_test.tscn` in Godot and run the scene
   with **F6**. Select **Connect account**, log in or sign up in the browser,
   and type the eight-digit code shown in Godot. After approval the browser opens
   the account page, where you can save a key. Godot shows **Account connected**
   once it redeems the link.
3. Approach Arthur or Clara and submit a question. `ClaudeDialogue` sends the
   bearer token and keeps the same game session UUID across NPCs and scene changes.
4. For `api_key_missing`, `api_key_unreadable`, or `api_key_rejected`, select
   **Manage API keys**. Save a working key on the account page using the same
   account, then return to Godot and select **Send**. The question stays editable.
   Resending is manual, and Django reads the latest saved key on that request.
5. If the token is rejected, reconnect. For a temporary service failure, retry
   manually when ready. A client timeout may occur after Django saves a reply.
   Duplicate-safe timeout retries are planned separately.

A 60-second client timeout is a reasonable starting point for this local demo.
The SDK's 30-second timeout is a network-operation timeout, not a guaranteed total
request deadline; the client must still handle its own timeout or disconnection.

Godot integration checks:

- [ ] Ask Arthur a question, then ask a follow-up that relies on his reply.
- [ ] Switch to Clara and verify her request carries no Arthur history.
- [ ] Return to Arthur in the same playthrough and verify his earlier context is available.
- [ ] Start a fresh playthrough and verify Arthur's first request has no prior history.
- [ ] Continue a saved game and verify the first request uses a fresh interview session.
- [ ] Confirm repeated clicks while waiting submit one request and failures preserve the question.
- [ ] Link an account with no saved key. Confirm **Manage API keys** appears,
      save a key, and resend the draft without reconnecting.

Use the backend tests below to verify the exact context sent to Claude. In-game
checks exercise the Godot session lifecycle and use generated replies as a smoke test.

## Manual request examples (PowerShell)

These examples assume Django is running locally and the browser can sign in to
the account you want to test. Live messages use the account's saved key and can
incur Anthropic charges. You can run the examples without Godot.

### Health

```powershell
Invoke-RestMethod -Method Get -Uri 'http://127.0.0.1:8000/api/health/'
```

### Link the PowerShell client

```powershell
$baseUrl = 'http://127.0.0.1:8000'
$link = Invoke-RestMethod -Method Post -Uri "$baseUrl/accounts/game-link/"
Write-Host "Enter this code on the approval page: $($link.confirmation_code)"
Start-Process "$baseUrl$($link.approval_path)"
$null = Read-Host 'Press Enter after approving in the browser'

do {
    $result = Invoke-RestMethod -Method Post -Uri "$baseUrl$($link.poll_path)" `
        -ContentType 'application/json' `
        -Body (@{ poll_secret = $link.poll_secret } | ConvertTo-Json)
    if ($result.status -eq 'pending') {
        Start-Sleep -Seconds $link.poll_interval_seconds
    }
} while ($result.status -eq 'pending')

$dialogueHeaders = @{ Authorization = "Bearer $($result.access_token)"; Accept = 'application/json' }
```

Keep the same PowerShell session for the examples below. If the link expires,
start a new one. The player must also have a working key saved on `/accounts/`
before sending a live message.

### First message

```powershell
$gameSessionId = [guid]::NewGuid().ToString()
$dialogueRequest = @{
    game_session_id = $gameSessionId
    npc_id = 'butler'
    message = 'Where were you last night?'
}

$dialogueReply = Invoke-RestMethod `
    -Method Post `
    -Uri "$baseUrl/api/dialogue/message/" `
    -Headers $dialogueHeaders `
    -ContentType 'application/json' `
    -Body ($dialogueRequest | ConvertTo-Json -Depth 5)

$dialogueReply
```

### Follow-up in the same session

```powershell
$followUpRequest = @{
    game_session_id = $gameSessionId
    npc_id = 'butler'
    message = 'Was anyone with you?'
}

Invoke-RestMethod `
    -Method Post `
    -Uri "$baseUrl/api/dialogue/message/" `
    -Headers $dialogueHeaders `
    -ContentType 'application/json' `
    -Body ($followUpRequest | ConvertTo-Json -Depth 5)
```

### Invalid request (no Claude call)

With a valid token, an empty message returns HTTP `400` with code `invalid_request`.
PowerShell throws for unsuccessful HTTP statuses, so this example catches the response.

```powershell
$invalidRequest = @{
    game_session_id = [guid]::NewGuid().ToString()
    npc_id = 'butler'
    message = ''
}

try {
    Invoke-RestMethod `
        -Method Post `
        -Uri "$baseUrl/api/dialogue/message/" `
        -Headers $dialogueHeaders `
        -ContentType 'application/json' `
        -Body ($invalidRequest | ConvertTo-Json -Depth 5)
} catch {
    if ($null -eq $_.Exception.Response) { throw }
    Write-Output "HTTP $([int]$_.Exception.Response.StatusCode)"
    Write-Output $_.ErrorDetails.Message
}
```

Expected JSON (whitespace may differ):

```json
{
  "error": {
    "code": "invalid_request",
    "message": "The request contains invalid fields.",
    "details": {
      "message": ["This field may not be blank."]
    }
  }
}
```

## Backend verification

Run from `backend/` with the virtual environment active. The default suite
mocks MongoDB and Claude. Enable the opt-in tests only with a dedicated local
MongoDB running on port 27017. Django creates a disposable test database.

```powershell
$env:RUN_MONGODB_TESTS = '1'
python manage.py test accounts dialogue --settings=config.settings_ci --verbosity 2
Remove-Item Env:RUN_MONGODB_TESTS
```

The suite covers token validation, history isolation across accounts, playthroughs,
and NPCs, legacy exchange exclusion, and key replacement followed by a successful
retry. Use the manual examples to test against live Claude when needed.
