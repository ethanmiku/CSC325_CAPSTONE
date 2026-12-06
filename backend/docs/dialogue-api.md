# NPC Dialogue API Contract

Status: health and dialogue endpoints implemented locally. Real Claude generation
requires the configuration below; automated tests use mocked Claude responses.

## Scope

Godot sends a game session ID, an NPC ID, and the player's message. Django loads
the NPC profile and recent exchanges from MongoDB before generating a Claude
reply. The NPC's profile supplies the authoritative case facts.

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
backend settings and Claude credentials configured. Both modes use seeded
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

Migration `dialogue.0002_dialogueexchange` creates the conversation storage.
The seed command creates missing profiles for Arthur (`butler`) and Clara
(`clara_blackwood`) with provisional story facts. It preserves existing profiles.
To retire a seeded NPC, remove its entry from the seed command, delete its
MongoDB profile, and remove any game interactions that use its ID.

## Connection and conventions

- Hosted base URL: `https://blackwood.mozzydash.com`. Local base URL:
  `http://127.0.0.1:8000`. The game reads its base URL from
  `game/config/backend.json` (see `game/docs/backend-url.md`).
- Use the trailing slash shown on each endpoint.
- Request bodies use `Content-Type: application/json`.
- Responses use JSON. Clients should send `Accept: application/json`.
- Requests and responses use UTF-8.
- The local MVP endpoints do not require login, cookies, or a CSRF token.
- Godot calls Django only. The Claude API key stays on the backend.

This contract targets a local desktop demo. Hosting and browser-export integration
will be addressed in a later milestone.

### Claude configuration

Install the updated `backend/requirements.txt` in the project virtual environment.
Add these values to your existing `backend/.env`, without overwriting your Django
or MongoDB settings:

```dotenv
ANTHROPIC_API_KEY=your-actual-api-key
ANTHROPIC_MODEL=your-selected-available-model-id
```

Use a model ID available to your Claude API account. Restart Django after changing
the environment file. Missing or placeholder values produce `503 ai_unavailable`;
the health endpoint remains usable. Never commit the actual API key.
`generate_reply` is marked `@sensitive_variables()`, so with `DEBUG` off Django's
error reports show stars instead of the key (see "Error reports" in `accounts.md`).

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

Generates one NPC reply using saved history for the requested session and NPC.

### Request

```json
{
  "game_session_id": "4ff6d7d4-a7e5-48b1-ae5f-74c2409eb62f",
  "npc_id": "butler",
  "message": "Where were you last night?"
}
```

| Field | Type | Rules |
| --- | --- | --- |
| `game_session_id` | String | Required. A UUID generated by the client once per playthrough. |
| `npc_id` | String | Required. Exact, case-sensitive NPC identifier, up to 100 characters. The default seed IDs are `butler` and `clara_blackwood`. |
| `message` | String | Required. Trim leading and trailing whitespace and reject blank messages. Maximum 1,000 characters before trimming. |

The request must be a JSON object. Unknown fields, including the old `history`
field, produce `400 invalid_request`.

Django loads up to 10 complete exchanges matching both `game_session_id` and
`npc_id`. It drops the oldest whole exchanges as needed to keep saved history
within 20,000 characters. Claude receives the remaining exchanges in
chronological order, followed by the new player message. Django supplies the
NPC instructions and case facts separately.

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
Clara with that session ID loads only Clara's exchanges. Start a new playthrough
with a fresh UUID. The previous playthrough's documents remain in MongoDB.

The local demo uses the client-generated UUID to scope history. A shared
deployment would need to verify session ownership before reading or writing it.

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
| 404 | `npc_not_found` | A structurally valid request names an unsupported NPC. |
| 405 | `method_not_allowed` | The route does not support the HTTP method. |
| 406 | `not_acceptable` | The requested response format does not allow JSON. |
| 415 | `unsupported_media_type` | A request body uses an unsupported content type. |
| 502 | `ai_invalid_response` | Claude returned no usable text, a reply exceeding the response limit, or a reply cut off at the token limit. |
| 503 | `ai_unavailable` | Claude configuration is missing, the provider is rate limited/unavailable, or the backend cannot connect to it. |
| 504 | `ai_timeout` | The backend's Claude request timed out. |
| 500 | `internal_error` | An unexpected backend failure occurred. |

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
| Maintain the API contract and communicate changes. | Use one configurable API base URL: `base_url` in `game/config/backend.json`. |
| Validate input and return documented JSON responses. | Send `Content-Type: application/json` and `Accept: application/json`. |
| Maintain NPC profiles, case facts, and prompts. | Send the ID of the NPC being interviewed. |
| Configure Claude credentials, model, output budget, and timeout. | Keep credentials out of client requests and game files. |
| Generate replies and translate provider failures. | Display loading, replies, and errors; allow only one pending send. |
| Test backend behavior and document setup. | Keep one session UUID for the playthrough and send it with every message. |

1. Check `GET /api/health/` to confirm connectivity.
2. Generate a UUID when a new playthrough starts. Keep it across scene changes
   and when opening or closing NPC conversations.
3. Send the session ID, selected NPC ID, and current question. On `200`, display
   the reply.
4. On an API or network error, preserve the question for a manual retry. A
   timed-out request may already have generated and saved a reply, so automatic
   retries can duplicate an exchange and incur another API charge.

A 60-second client timeout is a reasonable starting point for this local demo.
The SDK's 30-second timeout is a network-operation timeout, not a guaranteed total
request deadline; the client must still handle its own timeout or disconnection.

Godot integration checks:

- [ ] Ask Arthur a question, then ask a follow-up that relies on his reply.
- [ ] Switch to Clara and verify her request carries no Arthur history.
- [ ] Return to Arthur in the same playthrough and verify his earlier context is available.
- [ ] Start a fresh playthrough and verify Arthur's first request has no prior history.
- [ ] Confirm repeated clicks while waiting submit one request and failures preserve the question.

Use the backend tests below to verify the exact context sent to Claude. In-game
checks exercise the Godot session lifecycle and use generated replies as a smoke test.

## Manual request examples (PowerShell)

These examples assume Django is running locally. Dialogue generation also requires
valid Claude configuration and API access. They do not require Godot.

### Health

```powershell
Invoke-RestMethod -Method Get -Uri 'http://127.0.0.1:8000/api/health/'
```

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
    -Uri 'http://127.0.0.1:8000/api/dialogue/message/' `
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
    -Uri 'http://127.0.0.1:8000/api/dialogue/message/' `
    -ContentType 'application/json' `
    -Body ($followUpRequest | ConvertTo-Json -Depth 5)
```

### Invalid request (no Claude call)

An empty message must return HTTP `400` with code `invalid_request`. PowerShell
throws for unsuccessful HTTP statuses, so this example catches the response:

```powershell
$invalidRequest = @{
    game_session_id = [guid]::NewGuid().ToString()
    npc_id = 'butler'
    message = ''
}

try {
    Invoke-RestMethod `
        -Method Post `
        -Uri 'http://127.0.0.1:8000/api/dialogue/message/' `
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

For a macOS first-message and follow-up client, see
[the macOS setup guide](../SETUP_MAC.md#8-verify-npc-dialogue).

## Backend verification

Run the dialogue suite from the repository root with MongoDB running locally on
port 27017. The CI settings point to local MongoDB, and Django creates a
disposable test database.

```powershell
$env:RUN_MONGODB_TESTS = '1'
.\.venv\Scripts\python.exe backend/manage.py test dialogue --settings=config.settings_ci --verbosity 2
Remove-Item Env:RUN_MONGODB_TESTS
```

All 39 dialogue tests passed with MongoDB enabled. The suite uses simulated
Claude responses and covers ordered history, session and NPC isolation, both
history limits, and failure handling. The manual requests above use live Claude
and incur API charges.
