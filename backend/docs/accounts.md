# Accounts app

Author: Claude Code (Anthropic), working with Sean Wallace and Angel Mendez.

The `accounts` Django app is the website players use to create an account and save their own Anthropic API key. Godot links to an account through the browser, then uses a game token for dialogue requests. Codex implemented game account linking and key recovery so Django can select the signed-in player's key and history.

## URLs

Codex added a temporary (302) redirect from the site root (`/`) to `/accounts/` so visitors can reach their account from the base URL. Signed-out visitors continue to `/accounts/login/?next=/accounts/` and return to the account page after signing in.

| URL | URL name | Template |
| --- | --- | --- |
| `/accounts/` | `accounts:home` | `accounts/home.html` |
| `/accounts/delete/` | `accounts:account_delete` | `accounts/account_delete.html` |
| `/accounts/api-key/remove/` | `accounts:api_key_remove` | (POST only, redirects) |
| `/accounts/password/` | `accounts:password_change` | `accounts/password_change.html` |
| `/accounts/login/` | `accounts:login` | `accounts/login.html` |
| `/accounts/signup/` | `accounts:signup` | `accounts/signup.html` |
| `/accounts/logout/` | `accounts:logout` | `accounts/logout.html` |
| `/accounts/game-link/` | `accounts:game_link_start` | JSON (POST only) |
| `/accounts/game-link/<link_id>/approve/` | `accounts:game_link_approve` | `accounts/game_link_approve.html` |
| `/accounts/game-link/<link_id>/poll/` | `accounts:game_link_poll` | JSON (POST only) |
| `/accounts/password-reset/` | `accounts:password_reset` | `accounts/password_reset.html` |
| `/accounts/password-reset/sent/` | `accounts:password_reset_done` | `accounts/password_reset_done.html` |
| `/accounts/password-reset/<uidb64>/<token>/` | `accounts:password_reset_confirm` | `accounts/password_reset_confirm.html` |

Use the URL names with `reverse()` or `{% url %}` rather than writing the paths out.

## Why these names

The names follow Django's own auth views (`login`, `logout`, `password_reset`), and `/accounts/login/` is Django's default `LOGIN_URL`. Account creation is called `signup`, the usual name for it, since Django has no built-in view for it. An earlier draft listed both "signout" and "logout"; they mean the same thing, so only `logout` is kept.

## Current state

Signup, login, logout, password reset, the account page (API key) and change password work. Every page extends `accounts/base.html`, which holds the user bar and shows any Django messages. The pages use the Blackwood Manor theme; see Styling below.

Signed in, a user bar at the top right shows "Signed in as <name>" and a menu with Account, Change password, Log out and Delete account. Signed out there is no menu: the login page links to Create account and Forgot your password, and the other signed-out pages link back to the login page.

`/accounts/` is the account page and the default destination after signup or login. A player who starts from a game link returns to that link's approval page.

All of it uses the built-in `User` model, registered through `config.apps.MongoAuthConfig`. Keep it that way rather than adding a custom model.

## Styling

Sean designed the account-page layout. Codex matched the website's typography and palette to the game's day banners.

- **Files.** `accounts/static/accounts/blackwood.css` defines the theme for the shared account template. It uses the game's serif stack (Baskerville Old Face, Georgia, Noto Serif), ivory text, mahogany panels, brass borders, and the blurred manor background `mansion-blurred.png`.
- **Title.** Codex restored the original Jacquard 24 lettering and wine-colored shadow on the shared account header, including the login page. Django serves the font and its Open Font License from `accounts/static/accounts/fonts/`.
- **Layout.** One centered column holds the "Blackwood Manor" title and each page's panels. The login page has an outlined Create account action below the login form. The GitHub link follows the last panel and uses the Simple Icons mark (CC0).
- **Mobile layout.** Codex adjusted sizing at widths up to 760 px and on short touch screens in landscape so forms are easier to read and use. Panels use the available width up to their maximum. Form fields use at least 16 px text, and form buttons and the account menu use 44 px tap targets. The footer sits below the content on short screens, and the user bar truncates long names when space is limited. Safe-area padding keeps the title, forms, menu, and footer clear of screen cutouts.
- **Mansion background.** The site uses an edge-to-edge viewport. The mansion and its overlay are fixed to the largest viewport height so the crop stays steady as browser controls expand and collapse. Codex added a matching document backdrop for screen edges where Safari can clip the fixed layers. Browsers with scroll-driven animation keep this backdrop aligned as the page scrolls. The mobile layout uses the small viewport height to keep content placement steady, and the root disables vertical overscroll where supported. On narrow portrait screens, the crop centers on the mansion and the overlay fades vertically.
- **Page polish.** Codex aligned panel headings and form spacing and gave status messages, form errors, and rate limits solid backgrounds for readability. The shared template sets the browser theme color to match the page and uses the game's brass key artwork for the favicon.
- **User bar.** A `<details>` element, so the menu opens without JavaScript. It's in `base.html`'s `userbar` block and only shows when signed in. `login.html` overrides the block to leave it out. The menu marks the current page with `aria-current="page"`.
- **Blocks.** Besides `title` and `content`, `base.html` has `body_class` (the account page sets `account` for a wider column) and `userbar`.
- **Labels.** Field labels have no trailing colon. Our forms and the Django forms the password pages use (`ThemedPasswordChangeForm`, `ThemedPasswordResetForm`, `ThemedSetPasswordForm`) all mix in `accounts.forms.NoLabelSuffix`.
- **Class names.** `.note` is a small centered link under a form, `.about` a paragraph of explanation, `.limited` a rate-limit message, `button.secondary` an outlined button like Remove key.

### Serving the files

Django only serves static files itself when `DEBUG` is on. With it off, `whitenoise.middleware.WhiteNoiseMiddleware` (right after `SecurityMiddleware`) serves them from `STATIC_ROOT` (`backend/staticfiles/`, not committed). When deploying, run this from `backend/` after each change to the static files:

```sh
python manage.py collectstatic --noinput
```

Locally with `DJANGO_DEBUG=True`, `runserver` serves them straight from the app and `collectstatic` isn't needed. Tests don't need it either.

## Signup

`/accounts/signup/` uses `accounts.forms.SignupForm`, a subclass of Django's `UserCreationForm`. It asks for:

- **Username**: Django's rules, unique ignoring case.
- **Email**: required, and unique ignoring case (`clean_email` checks `email__iexact`). Password reset will need it, and it's what a Google account would be matched on later. The database doesn't enforce email uniqueness; the form check does, so two signups at the same moment could both pass. That's acceptable at this stage.
- **Password and confirmation**: checked by `AUTH_PASSWORD_VALIDATORS` in `config/settings.py` (minimum length, common passwords, all-numeric, too similar to the username or email).

On success the view saves the user, logs them in with `django.contrib.auth.login` (a session cookie), and redirects to the local `next` path when present or `/accounts/` by default. On errors it re-renders the form with Django's error messages.

Google sign-in is left for later. It would mean adding `django-allauth` and Django's sites app, registering an OAuth client in Google Cloud Console with a redirect URL for each host, keeping the client secret in `.env`, and generating MongoDB-compatible migrations for allauth's models. Allauth links Google accounts to the same built-in `User`, so nothing here has to change for it.

## Login

`/accounts/login/` is Django's `LoginView` with `accounts.forms.LoginForm` (an `AuthenticationForm` whose first field is labelled "Username or email"), wrapped in the rate limits below.

- **Username or email.** `accounts.backends.UsernameOrEmailBackend` tries an exact username match first, since usernames may contain `@`, then a case-insensitive email match. Email is unique only through the signup form's check, not the database, so if two accounts share an email that login fails rather than guessing. Inactive users are refused.
- **No hints.** A wrong password and an unknown account get the same message ("Please enter a correct username and password…"), and the backend runs the password hasher even when no account matches, as Django's `ModelBackend` does, so response time doesn't reveal which accounts exist.
- **Where it goes after.** `LOGIN_REDIRECT_URL` is `accounts:home`. A `?next=` on the login URL is followed only if it points at this site; anything else falls back to `/accounts/`. Someone already signed in who opens the login page is sent straight on (`redirect_authenticated_user`).
- **One backend.** `AUTHENTICATION_BACKENDS` lists only `UsernameOrEmailBackend`, which replaces Django's `ModelBackend` rather than adding to it. With two backends, the `login(request, user)` call after signup would need an explicit `backend=` argument. It subclasses `ModelBackend`, so permissions and the `/admin/` login keep working.

## Account deletion

Codex added **Delete account** to the signed-in menu so players can permanently remove their account from mobile or desktop. Opening the page shows a confirmation form and a **Cancel** link back to the account page. Deletion requires a CSRF-protected POST with the current password. The endpoint accepts five attempts per hour per account.

Django's cascade removes the saved Anthropic key, approved game links, issued game tokens, and dialogue exchanges associated with the account. After deletion, Django clears the browser session and redirects to login with a confirmation message. The dialogue API rejects the old bearer token with HTTP 401.

## Game account linking

1. **Connect Account** on the Godot title screen or **Connect account** in the dialogue test scene sends `POST /accounts/game-link/`. A `201` response includes `confirmation_code`, `approval_path`, `poll_path`, `poll_secret`, `poll_interval_seconds`, and `expires_in_seconds`.
2. Godot displays the eight-digit code and opens `approval_path` on the backend. Login and signup preserve that approval path as their return destination, including when a player switches between the two forms. The signed-in player types the code from Godot and selects **Approve**. This POST requires CSRF protection and a matching code for that specific link. After approval, Django redirects to `/accounts/` with a confirmation message so the player can save a key before returning to Godot.
3. Godot sends a JSON body with `poll_secret` to `poll_path` every five seconds while waiting. It receives `202 pending` until the player approves, then one `200 approved` response with `access_token`, `expires_in_seconds`, and `account_id`. `account_id` is the account's stable ID as a string. It stays the same across reconnects, and the game uses it to keep each account's local save separate. A repeated redemption returns `409 already_redeemed`. An expired or locked link returns `410 link_unavailable`, so the player starts a new link.

Links expire after 10 minutes or lock after five incorrect codes. Django limits link creation to 20 requests per hour per IP and polling to 90 requests per minute per IP. Those limits return `429 rate_limited`.

`accounts.0002_game_auth` creates the link and token collections. Django stores digests of the code, polling secret, and game token. Issued tokens expire after 12 hours. Godot keeps its token in memory across scene changes. **Disconnect** clears the local token and the game closes any open conversation. Browser logout ends the web session. The backend checks token expiry, revocation, and whether the associated account is active on each authenticated request.

See the [dialogue API contract](dialogue-api.md) for the bearer header and handling a rejected token.

See [Developer accounts](dev-accounts.md) for granting access to the in-game Dev Console.

## Logout

- **POST only.** Only a POST to `/accounts/logout/` logs someone out, so a link, an image tag on another site, or a browser preloading pages can't do it. The POST needs a CSRF token like any other form here.
- **The button.** It's a small form in the user bar's menu, so it works from every signed-in page.
- **GET.** A GET to `/accounts/logout/` shows a "Log out of <name>?" page with the same button, or "You are not signed in". It never logs out. Other methods get 405.
- **What it runs.** The POST is handled by `_LogoutPost`, a subclass of Django's `LogoutView`, which runs `auth_logout` (clearing the session) and redirects to the login page.
- **The message.** If someone was signed in, it adds "You have been logged out." through Django's messages framework. The message is stored in a cookie, so it survives the cleared session, and `base.html` shows it on the login page.
- **Why `next_page`.** The redirect is set as `next_page` on the view, not as the `LOGOUT_REDIRECT_URL` setting, so logging out of `/admin/` still shows the admin's own page.

## Password reset

Built on Django's reset views, with the templates in `accounts/templates/accounts/`:

1. **Request.** `/accounts/password-reset/` asks for an email (`PasswordResetView`). Every active account with that email and a usable password gets a message (`password_reset_subject.txt`, `password_reset_email.txt`) with a one-time link.
2. **Sent.** The browser goes to `/accounts/password-reset/sent/`, which says "If an account uses that email, we've sent it a link…". It reads the same whether or not the account exists, so the page can't be used to find out which emails are registered.
3. **Set a new password.** The link opens `/accounts/password-reset/<uidb64>/<token>/` (`_ResetConfirm`, a subclass of `PasswordResetConfirmView`). Django moves the token from the URL into the session and redirects to `.../set-password/`, so the token doesn't leak through the `Referer` header. The new password goes through the same `AUTH_PASSWORD_VALIDATORS` as signup.
4. **Log in.** The browser goes to the login page with "Your password has been reset. Log in with your new password." The user isn't logged in automatically, so they prove they know the new password.

About the link:

- **What it encodes.** `uidb64` is the user's MongoDB ObjectId, base64-encoded. The view converts it back with the primary key field's `to_python`. A malformed one is caught and shows the invalid-link page without a database query.
- **How long it works.** `PASSWORD_RESET_TIMEOUT` is 1 hour (Django's default is 3 days). The link also stops working once it has been used, once the password changes another way, or once the user logs in, because Django's token is signed over the password hash and `last_login`. An invalid link shows "This reset link is invalid, has expired or was already used." and a link to request a new one.
- **Its address.** The link uses the host and scheme of the request that asked for it. `ALLOWED_HOSTS` stops a forged `Host` header from pointing the link elsewhere. When deployed behind a proxy, set `ALLOWED_HOSTS` and `SECURE_PROXY_SSL_HEADER` correctly, or links will start with `http://`.

## Account page

`/accounts/` (`home_view`) requires sign-in; signed-out visitors go to the login page and come back afterwards. It shows:

- **About.** What the key is used for, which model writes the dialogue (from `settings.ANTHROPIC_MODEL` through `accounts.views.model_display_name`, so `claude-haiku-5-5` shows as "Claude Haiku 5.5"; left out when no model is set), and how the key is stored.
- **API key.** If one is saved: "Last saved: <date>", the key's last four (`sk-ant-…abcd`) and a **Remove key** button. If not: a **Save key** form and a link to make a key in the Claude Console. The field is a password input, so the key is never echoed back into the page.
- **Replacing a key.** The page offers no replace form: a player removes the key and saves a new one. A POST with a new key while one is saved still replaces it (`update_or_create`).

The username and the Change password link are in the user bar's menu.

Saving a key (`ApiKeyForm`):

1. The value is trimmed and must start with `sk-ant-`, be at most 512 characters, and contain no spaces, tabs, newlines or other control characters. Anything else gets a form error without contacting Anthropic. 512 is a generous bound of our own, not Anthropic's key format; it keeps oversized input away from the SDK.
2. `accounts.api_keys.check_with_anthropic` lists one model with the key (`GET /v1/models?limit=1`), which uses no tokens. A 401 or 403 shows "Anthropic didn't accept that key." Any other failure (rate limit, server error, no network) shows "Couldn't reach Anthropic to check the key. Try again." Nothing is saved in either case, and the SDK's error text is never shown or passed along.
3. On success the key is encrypted and saved with `update_or_create`, so each player has at most one. The page shows "API key saved."

If `API_KEY_ENCRYPTION_KEY` is missing or invalid at step 3, the page shows "Saving API keys isn't set up on this server yet." with status 503, saves nothing, and logs the configuration problem (without the key) to `accounts.views`.

Saves are limited to **5 POSTs per hour per user**. Each save makes a call to Anthropic, and without a limit the page could be used to test whether stolen keys work. The 6th gets status 429 and "Too many attempts. Try again later." and makes no call.

The account page and the change password page are marked `@never_cache` (`Cache-Control: max-age=0, no-cache, no-store, must-revalidate, private`), error responses included, so a browser or proxy doesn't keep a copy of a signed-in page.

**Remove key** posts to `/accounts/api-key/remove/`. It's POST only, CSRF-protected and requires sign-in. GET gets 405. It deletes the player's key and shows "API key removed."

### Recover a dialogue key

If a key is missing, unreadable, or rejected during an interview, select **Manage API keys** in the dialogue test scene. It opens `/accounts/` in the browser. Check the account shown there, save a working key, then return to Godot and select **Send**. Godot keeps the question editable, and Django reads the latest saved key on the next request. Successful replies, closing the conversation, and disconnecting clear the draft.

### Change password vs. forgot password

- **Change password** (`/accounts/password/`, `_PasswordChange`, a subclass of `PasswordChangeView`) is for a signed-in player. It asks for the current password and the new one twice, runs `AUTH_PASSWORD_VALIDATORS`, keeps the player signed in, and returns to the account page with "Your password has been changed." No email is involved.
- **Forgot password** (the email link, below) is for someone who can't sign in. It's linked from the login page.

## API key storage

`accounts.models.AnthropicKey` holds one key per user (`OneToOneField`, `related_name='anthropic_key'`) in the `accounts_anthropickey` collection:

| Field | Holds |
| --- | --- |
| `encrypted_key` | the key, encrypted with Fernet (AES with an HMAC) |
| `last_four` | the last 4 characters, the only part ever shown |
| `updated_at` | when it was last saved |

Encryption is in `accounts/api_keys.py` (`encrypt`, `decrypt`), keyed by the `API_KEY_ENCRYPTION_KEY` setting from `.env`:

- Generate it once per environment with `python -c "from cryptography.fernet import Fernet; print(Fernet.generate_key().decode())"`.
- A copy of the database alone doesn't reveal anyone's API key. Someone who has both the database and `.env` can still decrypt them, so keep `.env` out of backups you share.
- If the setting is lost or changed, saved keys can't be decrypted, and players have to enter them again.
- It isn't required at startup, so setups that don't save keys keep working. `manage.py check` and `runserver` report `accounts.W001` (a warning) when it's empty and `accounts.E001` (an error) when it isn't a valid Fernet key (`accounts/checks.py`).
- Encrypting or decrypting without a valid one raises `ImproperlyConfigured` with the command above. The message never includes the setting's value. The account page turns this into the form error described under "Account page" rather than a 500.
- `config/settings_ci.py` generates a fresh one for each test run.

The full key is never rendered, logged or returned by the website. The dialogue endpoint uses the bearer token to identify the player and calls `AnthropicKey.get_api_key()` on that player's record. Only the backend passes the decrypted key to Claude. The optional server `ANTHROPIC_API_KEY` is used by manual live evaluation.

### Error reports

When a view raises, Django builds an error report: the yellow page when `DEBUG` is on, and the email to `ADMINS` (or anything else using Django's exception reporter) when it's off. The report lists the POST data and the local variables of every stack frame, so before this fix a failure while saving a key (a missing encryption key, a database error) put the plaintext key in it.

What hides it:

- `home_view` is marked `@sensitive_post_parameters('api_key')` and `@sensitive_variables('key')`; `ApiKeyForm.clean_api_key` is marked `@sensitive_variables('key')`.
- `encrypt`, `decrypt`, `_fernet`, `check_with_anthropic` and `AnthropicKey.get_api_key` are marked `@sensitive_variables()`, which hides all their variables and those of every function they call, including the Anthropic SDK and httpx frames that hold the key in request headers.
- `dialogue.services.generate_reply` is marked the same way for the key supplied by the dialogue view or manual evaluator. The dialogue view also marks its decrypted `api_key` local as sensitive.
- Passwords: `signup_view` is marked `@sensitive_post_parameters('password1', 'password2')`, and `login_view` and `admin_login_view` `@sensitive_post_parameters('password')`, each as the outermost decorator so the rate-limit wrapper is covered too. Django's own `LoginView`, `PasswordChangeView` and `PasswordResetConfirmView` mark their passwords only once they run, so without this a failure before that (a database error during signup, the cache failing in the rate limit) put the plaintext password in the report.

**Django only applies this when `DEBUG` is False.** With `DJANGO_DEBUG=True` (the default in `SETUP_MAC.md` and `SETUP_WIN.md`) the yellow page still shows everything, including a submitted key. That's acceptable on a developer's own machine; never run a shared or public server with `DJANGO_DEBUG=True`. The common trigger on a dev machine, a missing `API_KEY_ENCRYPTION_KEY`, is a form error rather than a 500, so it doesn't produce the page at all.

When adding code that holds a player's key (such as passing it to the dialogue endpoint), mark that function `@sensitive_variables()` too.

It needs `cryptography` (pinned in `requirements.txt`; its dependency `cffi` was already there). The model's migration is `accounts/migrations/0001_initial.py`. Run `python manage.py migrate` after pulling.

## Email

`config/settings.py` prints email to the console (the `runserver` terminal) unless `EMAIL_HOST` is set. Setting it switches to SMTP with no code change. The variables, all read from `.env`:

| Variable | Default | Meaning |
| --- | --- | --- |
| `EMAIL_HOST` | empty (console) | SMTP server, such as `smtp.gmail.com` |
| `EMAIL_PORT` | `587` | SMTP port |
| `EMAIL_HOST_USER` | empty | SMTP login |
| `EMAIL_HOST_PASSWORD` | empty | SMTP password or app password |
| `EMAIL_USE_TLS` | `True` | STARTTLS on the connection |
| `DEFAULT_FROM_EMAIL` | `Blackwood Manor <noreply@localhost>` | The sender address |

These, and `API_KEY_ENCRYPTION_KEY` above, should also be listed in `backend/.env.example`, which these changes didn't edit. `config/settings_ci.py` forces `EMAIL_HOST` to empty so a local `.env` can't make tests send real mail; Django's test runner also swaps in its in-memory backend (`django.core.mail.outbox`).

## Passwords and rate limiting

### Argon2

`PASSWORD_HASHERS` in `config/settings.py` lists `Argon2PasswordHasher` first, so new passwords are stored as `argon2$argon2id$v=19$m=...,t=...,p=...$<salt>$<hash>` in the `auth_user` collection. Passwords are hashed with a random salt for each user, not encrypted: the original can't be recovered from what's stored. Argon2 is memory-hard, which makes guessing with GPUs much more expensive than with Django's default PBKDF2.

The PBKDF2 and scrypt hashers stay in the list so any account created before this change (a superuser, for example) can still log in. Django re-hashes such a password with Argon2 the next time that user logs in.

It needs `argon2-cffi` (and its dependencies `argon2-cffi-bindings`, `cffi` and `pycparser`, pinned in `requirements.txt`).

### Rate limits

Django has no rate limiting of its own. Signup, login, the reset request page and saving an API key use `django-ratelimit` with `block=False`. When a limit is hit, the view skips the work and re-renders the form with status 429 and a "Too many … attempts. Try again later." message. Viewing a form (GET) is never limited.

| Page | Key | Limit | Why |
| --- | --- | --- | --- |
| Signup | client IP | 20 POSTs per hour | Slows mass account creation. Not lower, because a class on one campus network shares one IP. |
| Login | typed username or email (trimmed, lower-cased) | 5 POSTs per 15 minutes | Stops guessing one account's password, however many IPs it comes from. |
| Login | client IP | 30 POSTs per hour | Stops one IP trying many accounts, with room for a shared network. |
| Password reset | typed email (trimmed, lower-cased) | 3 POSTs per hour | Stops someone flooding one inbox with reset emails. |
| Password reset | client IP | 10 POSTs per hour | Stops one IP sending resets to many addresses. |
| Save API key | signed-in user | 5 POSTs per hour | Each save calls Anthropic; stops the page being used to test stolen keys. |
| Admin login | same as Login, same counters | same as Login | Without it, `/admin/login/` was a way around the login limits. |

`/admin/login/` is routed to `accounts.views.admin_login_view` in `config/urls.py`, ahead of `admin.site.urls`. It applies the login limits with the same `group` (`LOGIN_LIMIT_GROUP`) as `login_view` and then hands over to `admin.site.login`, so tries on either page count toward one allowance. When limited it returns a plain-text 429.

The reset limits apply whether or not the email has an account, so hitting one reveals nothing. The link page itself isn't limited: its token is signed, so guessing one isn't practical.

Known tradeoffs of the login limits:

- Every POST counts, successful or not.
- An account's username and its email are counted separately, so the per-account limit is effectively 5 tries for each.
- Anyone can lock an account out for 15 minutes by sending 5 wrong passwords for it. That's accepted for now.

Limitations to fix before production:

- **The counts live in Django's cache.** No `CACHES` is configured, so that's the default per-process `LocMemCache`: each server process counts separately and counts reset on restart. Production should use a shared cache such as Redis. For that reason `django_ratelimit` is not in `INSTALLED_APPS`: its system check fails on `LocMemCache` (`django_ratelimit.E003`), which would fail `manage.py check` in CI. The decorator works without it. Add it once a shared cache is configured. Until then, the Docker image runs a single gunicorn process, so all requests share one set of counts. They still reset whenever the container restarts ([deployment.md](deployment.md)).
- **Behind a reverse proxy** (Cloudflare, a tunnel, nginx) `REMOTE_ADDR` is the proxy's address, so every visitor would share one limit. The key must then use the forwarded client IP. Decided for hosting: with `DJANGO_BEHIND_CLOUDFLARE=True`, `RATELIMIT_IP_META_KEY` is `HTTP_CF_CONNECTING_IP`, the visitor's IP from Cloudflare. That setting is only safe when the Cloudflare Tunnel is the only way to reach the server; see "Cloudflare mode" in [deployment.md](deployment.md).

## Security review fixes

A security review of this PR found the following; each is fixed here and described in the section named:

- Passwords could appear in Django's error reports for signup and login (Error reports).
- `/admin/login/` wasn't covered by the login rate limits (Rate limits).
- An API key had no length bound and could contain whitespace or control characters (Account page).
- The account and change password pages didn't tell browsers and proxies not to cache them (Account page).
- Tests added for signed-out and CSRF-less saves, another user's id in the form, tampered ciphertext, and MongoDB refusing a second key record (Tests).

## Tests

`accounts/tests.py`:

- `GameLinkTests` covers keeping the approval path through signup and login, matching the code, CSRF, one-time redemption, and token authentication. `MongoDBSignupTests` also tests saving approval, issuing a single token, and rejecting it after revocation against a dedicated local MongoDB.
- `AccountPageTests`: each URL name resolves to the path above, each signed-out page returns 200 with its template, and the account page redirects signed-out visitors to login.
- `ApiKeyStorageTests`: encryption round-trips and hides the key; the model decrypts it; a missing `API_KEY_ENCRYPTION_KEY` gives a clear error, and a malformed one gives one without its value; the startup check returns W001, E001 or nothing; tampered ciphertext, or ciphertext from another server's key, raises `InvalidToken`.
- `AnthropicKeyCheckTests`: the real SDK, pointed at a mock transport, sends `GET /v1/models?limit=1` with the key; 401 and 403 mean rejected; 429, 500 and network failures mean unavailable; no error text comes through.
- `ErrorReportTests`: Django's error report (HTML and text) for a database error while saving a key, and for an unexpected failure inside the SDK, doesn't contain the key. A database error during signup doesn't show either password, and the cache failing inside the login rate limit doesn't show the login password. Those passwords are module constants (`SIGNUP_PASSWORD_1`, `SIGNUP_PASSWORD_2`) at the top of the file, because the report quotes the source lines around each frame and would show a literal written in the test. The SDK test also checks that with `DEBUG` on the key *is* in the report, which shows the test reaches a frame that holds it. `dialogue/test_api.py` has the same test for `generate_reply`.
- `AccountPageViewTests`: no key saved (the key form, no remove button), a saved key shown by its date and last four with no key form, a key without `sk-ant-`, rejected and unchecked keys not saved, a valid key saved encrypted, a missing or malformed encryption key giving a 503 form error and saving nothing, the 6th save in an hour returning 429, an over-long key or one with a space, tab, newline, control or null character rejected without calling Anthropic or saving, a 512-character key accepted, a signed-out save going to login with no call or save, a save without a CSRF token getting 403, a `user`, `user_id` or `pk` field in the form being ignored (the save is always for the signed-in user), and the account and change password pages carrying `no-store`. `get_saved_key`, `check_with_anthropic` and `AnthropicKey.objects` are mocked.
- `ApiKeyRemoveTests`: POST removes, GET gets 405, a POST without a CSRF token gets 403, signed-out visitors go to login, and another user's id in the form is ignored.
- `AccountDeleteTests` covers login, confirmation, CSRF, password validation, rate limits, database failures, and logout. `MongoDBSignupTests` also verifies cascade deletion and rejection of the old bearer token.
- `PasswordChangeTests`: login required, and the form asks for the current password and the new one twice.
- `SignupTests`: the form's fields, mismatched passwords, missing email, duplicate email, a valid signup logging in and redirecting, and the 21st POST in an hour returning 429. Username and email lookups are mocked by patching `QuerySet.exists`, and `SignupForm.save` and `login` are mocked, so no database is needed.
- `UsernameOrEmailBackendTests`: username, email ignoring case, username tried before email, wrong password, inactive user, an email shared by two accounts, an unknown account still running the hasher. `User.objects` is patched with a fake lookup.
- `LogoutTests`: a GET shows the button and doesn't log out; a POST logs out, redirects to the login page and shows the message; a signed-out POST shows no message; a POST without a CSRF token gets 403; PUT gets 405. A signed-in user is simulated by patching `django.contrib.auth.get_user`, which the auth middleware calls, and `auth_logout` is mocked.
- `NavTests`: the login page's Create account link and no user bar; signed in, the name, the menu links (the current page marked) and the logout form.
- `ThemeTests`: every page links the stylesheet and the GitHub repo; signed-out pages have no user bar and signed-in pages do; the login page leaves it out even for a signed-in user; the theme's CSS, background and fonts are found by the static finders.
- `ModelDisplayNameTests`: model IDs with and without a date snapshot, unrecognised and empty IDs, and the account page with `ANTHROPIC_MODEL` set and unset.
- `LoginTests`: the form label, the generic error, a good login redirecting, safe and unsafe `next`, the 6th try for one account and the 31st from one IP returning 429. `authenticate` and Django's `auth_login` are mocked.
- `AdminLoginLimitTests`: `admin:login` resolves to the rate-limited view and loads, the 6th admin login try for one account returns 429, and tries on `/accounts/login/` count toward the admin limit and the reverse.
- `PasswordResetRequestTests`: a known email gets one message whose link matches `password_reset_confirm` and carries a valid token; an unknown email gets the same redirect and no message; the 4th request for one email and the 11th from one IP return 429; the timeout is 1 hour; the login page links to the reset page. `PasswordResetForm.get_users` is mocked.
- `PasswordResetConfirmTests`: a malformed link shows the invalid page; a good link moves to `set-password`, rejects mismatched passwords, then saves the new password and goes to the login page with the message. Sessions use signed cookies here and `get_user` and `User.save` are mocked, so no database is needed.
- `PasswordHashingTests`: new hashes start with `argon2$` and verify.

These use `SimpleTestCase`, so they need no MongoDB and run in CI. Run them from `backend/`:

```sh
python manage.py test accounts --settings=config.settings_ci --verbosity 2
```

`MongoDBSignupTests` runs against a real MongoDB: signup creates the user with an Argon2 hash and signs them in; the same email in different case is rejected; login works with the username and with the email in different case, while a wrong password or an inactive account doesn't; logout needs a POST, clears the session and shows its message; a full password reset by email works, the old password stops working, and the used link is refused; an API key is saved encrypted, replaced (still one record) and removed; the database refuses a second key record for one user (`IntegrityError`, from the `OneToOneField`'s unique index); and change password keeps the player signed in while the old password stops working. It is skipped unless `RUN_MONGODB_TESTS=1`, like `dialogue/test_profiles.py`. With `config.settings_ci` it uses `mongodb://127.0.0.1:27017`, so a throwaway local server works:

```sh
podman run -d --rm --name accounts-test-mongo -p 127.0.0.1:27017:27017 docker.io/library/mongo:8.0
RUN_MONGODB_TESTS=1 python manage.py test accounts --settings=config.settings_ci --verbosity 2
podman stop accounts-test-mongo
```
