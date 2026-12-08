# Backend setup on macOS

Follow these steps in the macOS **Terminal** app or your code editor's terminal.
The Django project is already in the repository. Do **not** run `startproject`
or download the MongoDB template again.

## Before you start

For automated checks only, install dependencies through step 3, then run
the CI commands in step 8. They work without Atlas, an Anthropic key, or a
local `.env`.

You need:

- Python **3.14**. You can install it using the macOS installer from [python.org](https://www.python.org/downloads/macos/).
- Git. Check with `git --version`. If macOS prompts you to install Command Line Tools, follow the prompt.
- A code editor, such as VS Code.
- To run the development server, a MongoDB Atlas connection string and database credentials from the project administrator, shared privately.
- For live NPC replies, an Anthropic API key with API access and an available model ID.

MongoDB runs in Atlas, so no local MongoDB server is required.
MongoDB Compass is optional for inspecting data.

## 1. Get the repository

Open Terminal in the folder where you keep your projects, then run:

```bash
git clone https://github.com/ethanmiku/CSC325_CAPSTONE.git
cd CSC325_CAPSTONE
```

If you already cloned the repository, open its root folder in Terminal and run:

```bash
git pull
```

The repository root contains `README.md` and the `backend` folder.
If GitHub asks you to authenticate, use your own GitHub account.

## 2. Check Python and create your environment

From the repository root:

```bash
python3.14 --version
```

Expected: `Python 3.14.x`. If you just installed Python, reopen Terminal.
If `python3.14` is not found, try `python3 --version`. Use `python3` in the next
command only if it reports version 3.14.

Create the environment once:

```bash
python3.14 -m venv .venv
```

Activate it:

```bash
source .venv/bin/activate
```

Your prompt should show `(.venv)`.

Verify the active interpreter:

```bash
python --version
python -c "import sys; print(sys.executable)"
```

The version should be 3.14 and the path should end with `.venv/bin/python`.
After activation, use `python` for the remaining commands.

## 3. Install dependencies

From the repository root, with the environment active:

```bash
python -m pip install -r backend/requirements.txt
python -m pip check
```

Expected: `No broken requirements found.` Use the committed requirements file
so everyone installs the same package versions.
The requirements include the Anthropic Python SDK used for NPC dialogue.

## 4. Create your local configuration

For your first setup, from the repository root:

```bash
cp backend/.env.example backend/.env
```

Do not repeat this command if `.env` already contains your configuration;
it would overwrite that file. Files starting with a dot are hidden in Finder.
Press `Command+Shift+.` to show them, or open `.env` through your code editor.

Edit `backend/.env` with these values:

```dotenv
DJANGO_SECRET_KEY='your-own-generated-development-key'
DJANGO_DEBUG=True
MONGODB_URI=your-complete-atlas-connection-string
MONGODB_DATABASE=murder_mystery_dev
EMAIL_HOST=
ANTHROPIC_MODEL=replace-with-selected-model-id
API_KEY_ENCRYPTION_KEY=
```

Generate your own secret key:

```bash
python -c "from django.core.management.utils import get_random_secret_key; print(get_random_secret_key())"
```

Paste the output between the single quotes for `DJANGO_SECRET_KEY`.
Keep it in `.env`; do not paste it into a shell command.

For `MONGODB_URI`, use the connection string for your database user, with all
username/password placeholders replaced. If constructing the URI yourself,
special characters in the username or password must be URL-encoded.

For live player dialogue, set `ANTHROPIC_MODEL` to an available model ID and set
`API_KEY_ENCRYPTION_KEY` using the [key storage guide](docs/accounts.md#api-key-storage).
Use the environment's existing encryption key if you share saved-key records with
teammates. Save your own Anthropic key on `/accounts/` after starting Django.
Set the server-side `ANTHROPIC_API_KEY` only for optional manual live evaluation.
Leave `EMAIL_HOST` empty to print password-reset emails and links in the
`runserver` terminal.
Restart Django after changing `.env`.

If you already have `.env`, add the new variables to it; do not copy over it.

The filename must be exactly `.env`, not `.env.txt`. Use a plain text editor.
Never commit this file or share its credentials publicly. `.env.example` contains
placeholders and is safe to commit; `.env` and `.venv` are ignored by Git.

## 5. Confirm Atlas access

Ask the project administrator for a database user with permissions for development
and migrations. Your Atlas website account and your database user are separate.

- If the project's network access includes `0.0.0.0/0`, no individual IP entry is needed. You still need valid database credentials.
- Otherwise, ask the administrator to allow your current public IP address.

You do not need to create a new cluster or receive an Atlas dashboard invitation
just to run Django. Using `murder_mystery_dev` connects you to the shared development
database, so changes to its data may affect teammates.

## 6. Verify Django and MongoDB

Enter the backend folder and check configuration:

```bash
cd backend
python manage.py check
```

An empty `API_KEY_ENCRYPTION_KEY` produces warning `accounts.W001`. You can
start the server, but players need a valid Fernet key configured before they
can save Anthropic keys. An invalid Fernet key produces error `accounts.E001`.

Apply the database migrations:

```bash
python manage.py migrate
python manage.py seed_npc_profiles
```

`migrate` applies pending migrations to the configured database.
`seed_npc_profiles` creates missing default NPC profiles and preserves existing
profiles. For a shared database, coordinate migration and profile updates with
the team.

Inspect migration status:

```bash
python manage.py showmigrations
```

Applied migrations should have `[X]` next to them.

## 7. Start the server

From the backend folder:

```bash
python manage.py runserver
```

Leave Terminal running and open:

- http://127.0.0.1:8000/api/health/ — should return `{"status":"ok"}`.
- http://127.0.0.1:8000/admin/login/ — the admin login page. You do not need an admin account to view it.

The root URL `/` opens the account area. Sign in or create a local account there.

Stop Django with `Control+C`. Atlas keeps running independently and retains its data.
This server runs locally on your Mac; it is not the deployed backend for players.

## 8. Run automated checks and try live dialogue

With the virtual environment active, from `backend`, run:

```bash
python manage.py check --settings=config.settings_ci
python manage.py test --settings=config.settings_ci --verbosity 2
```

The default suite mocks Claude and skips MongoDB integration tests. For the
optional fixture evaluation and live evaluation, see the
[dialogue evaluation guide](docs/dialogue-api.md#dialogue-evaluation).

To try live dialogue, keep Django running and set `BLACKWOOD_BACKEND_URL` to
`http://127.0.0.1:8000` before launching Godot. Follow the [Godot dialogue test walkthrough](docs/dialogue-api.md#godot-integration-handoff)
to link your account and save a key. Ask Arthur a question, then ask a follow-up
in the same playthrough. These calls use your saved Anthropic key and can incur
API charges. For request fields and error codes, see the [API contract](docs/dialogue-api.md).

## Returning to work later

Open a new terminal at the repository root:

```bash
source .venv/bin/activate
cd backend
python manage.py runserver
```

You do not need to recreate `.venv` or `.env`.
To leave the virtual environment, run `deactivate`.

After pulling dependency or migration changes, from the repository root with the
environment active:

```bash
python -m pip install -r backend/requirements.txt
cd backend
python manage.py migrate
```

## Common problems

| Problem | What to check |
| --- | --- |
| `python3.14: command not found` | Install Python 3.14 and reopen Terminal. Check `python3 --version` before using it instead. |
| Cannot find `.venv/bin/activate` | Make sure you are at the repository root and created `.venv` there. |
| `No module named django` | Activate the environment and install requirements. |
| Cannot find `manage.py` | Run Django management commands inside `backend`. |
| Missing environment variable | Check `backend/.env`, its filename, and the exact variable names in step 4. |
| MongoDB authentication fails | Check your database credentials and URI password encoding. |
| MongoDB connection times out | Check internet access, Atlas network access, cluster availability, and the connection string. |
| MongoDB operation is unauthorized | Ask the administrator to check your database user's permissions. |
| TLS certificate verification fails after installing Python from python.org | Run the installer's `Install Certificates.command` in the Python 3.14 folder under Applications; keep certificate verification enabled. |
| Port 8000 is in use | Stop the other server or run `python manage.py runserver 8001` and use port 8001 in the browser and in `BLACKWOOD_BACKEND_URL`. |
| `No module named anthropic` | Activate `.venv` and reinstall `backend/requirements.txt` from the repository root. |
| Dialogue returns a `409` key error | Open **Manage API keys** and save a working key on the same account, then resend the question. |
| Dialogue returns `503 ai_unavailable` | Check the model ID, backend encryption configuration, provider availability, and network access. Restart Django after editing `.env`. |
| Dialogue returns `504 ai_timeout` | The Claude request timed out. Retry manually when ready; the backend does not retry automatically. |
| Dialogue returns `502 ai_invalid_response` | The provider reply was empty, oversized, or cut off at the token limit. |

Share error messages with credentials removed when asking for help.

## Ready checklist

- [ ] Python 3.14 is available.
- [ ] The virtual environment is active.
- [ ] Dependencies install and `pip check` passes.
- [ ] `.env` contains your actual configuration.
- [ ] Atlas permits your connection and database user.
- [ ] Django `check` and `migrate` succeed.
- [ ] The server responds in your browser.
- [ ] The automated backend suite passes.
- [ ] If testing live dialogue, a first message and contextual follow-up succeed.
