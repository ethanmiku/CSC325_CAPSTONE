# Accounts app

Author: Claude Code (Anthropic), working with Sean Wallace.

The `accounts` Django app serves the web pages for account management: signing in, creating an account, signing out and resetting a password. These pages are separate from the JSON API under `/api/` that the game uses.

## URLs

| URL | URL name | Template |
| --- | --- | --- |
| `/accounts/` | `accounts:home` | `accounts/home.html` |
| `/accounts/login/` | `accounts:login` | `accounts/login.html` |
| `/accounts/signup/` | `accounts:signup` | `accounts/signup.html` |
| `/accounts/logout/` | `accounts:logout` | `accounts/logout.html` |
| `/accounts/password-reset/` | `accounts:password_reset` | `accounts/password_reset.html` |
| `/accounts/password-reset/sent/` | `accounts:password_reset_done` | `accounts/password_reset_done.html` |
| `/accounts/password-reset/<uidb64>/<token>/` | `accounts:password_reset_confirm` | `accounts/password_reset_confirm.html` |

Use the URL names with `reverse()` or `{% url %}` rather than writing the paths out.

## Why these names

The names follow Django's own auth views (`login`, `logout`, `password_reset`), and `/accounts/login/` is Django's default `LOGIN_URL`. Account creation is called `signup`, the usual name for it, since Django has no built-in view for it. An earlier draft listed both "signout" and "logout"; they mean the same thing, so only `logout` is kept.

## Current state

Signup, login, logout and password reset work. Every page extends `accounts/base.html`, which holds the nav and shows any Django messages. The pages are plain HTML with no styling yet.

The nav follows sign-in state. Signed out, it links to Log in, Sign up and Reset password. Signed in, it shows "Signed in as <name>", an Account link and a Log out button.

`/accounts/` shows who is signed in, or links to log in and sign up. Signup and login send people there.

All of it uses the built-in `User` model, registered through `config.apps.MongoAuthConfig`. Keep it that way rather than adding a custom model.

## Signup

`/accounts/signup/` uses `accounts.forms.SignupForm`, a subclass of Django's `UserCreationForm`. It asks for:

- **Username**: Django's rules, unique ignoring case.
- **Email**: required, and unique ignoring case (`clean_email` checks `email__iexact`). Password reset will need it, and it's what a Google account would be matched on later. The database doesn't enforce email uniqueness; the form check does, so two signups at the same moment could both pass. That's acceptable at this stage.
- **Password and confirmation**: checked by `AUTH_PASSWORD_VALIDATORS` in `config/settings.py` (minimum length, common passwords, all-numeric, too similar to the username or email).

On success the view saves the user, logs them in with `django.contrib.auth.login` (a session cookie), and redirects to `/accounts/`. On errors it re-renders the form with Django's error messages.

Google sign-in is left for later. It would mean adding `django-allauth` and Django's sites app, registering an OAuth client in Google Cloud Console with a redirect URL for each host, keeping the client secret in `.env`, and generating MongoDB-compatible migrations for allauth's models. Allauth links Google accounts to the same built-in `User`, so nothing here has to change for it.

## Login

`/accounts/login/` is Django's `LoginView` with `accounts.forms.LoginForm` (an `AuthenticationForm` whose first field is labelled "Username or email"), wrapped in the rate limits below.

- **Username or email.** `accounts.backends.UsernameOrEmailBackend` tries an exact username match first, since usernames may contain `@`, then a case-insensitive email match. Email is unique only through the signup form's check, not the database, so if two accounts share an email that login fails rather than guessing. Inactive users are refused.
- **No hints.** A wrong password and an unknown account get the same message ("Please enter a correct username and password…"), and the backend runs the password hasher even when no account matches, as Django's `ModelBackend` does, so response time doesn't reveal which accounts exist.
- **Where it goes after.** `LOGIN_REDIRECT_URL` is `accounts:home`. A `?next=` on the login URL is followed only if it points at this site; anything else falls back to `/accounts/`. Someone already signed in who opens the login page is sent straight on (`redirect_authenticated_user`).
- **One backend.** `AUTHENTICATION_BACKENDS` lists only `UsernameOrEmailBackend`, which replaces Django's `ModelBackend` rather than adding to it. With two backends, the `login(request, user)` call after signup would need an explicit `backend=` argument. It subclasses `ModelBackend`, so permissions and the `/admin/` login keep working.

## Logout

- **POST only.** Only a POST to `/accounts/logout/` logs someone out, so a link, an image tag on another site, or a browser preloading pages can't do it. The POST needs a CSRF token like any other form here.
- **The button.** It's a small form in the nav, so it works from every page.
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

These should also be listed in `backend/.env.example`, which this change didn't edit. `config/settings_ci.py` forces `EMAIL_HOST` to empty so a local `.env` can't make tests send real mail; Django's test runner also swaps in its in-memory backend (`django.core.mail.outbox`).

## Passwords and rate limiting

### Argon2

`PASSWORD_HASHERS` in `config/settings.py` lists `Argon2PasswordHasher` first, so new passwords are stored as `argon2$argon2id$v=19$m=...,t=...,p=...$<salt>$<hash>` in the `auth_user` collection. Passwords are hashed with a random salt for each user, not encrypted: the original can't be recovered from what's stored. Argon2 is memory-hard, which makes guessing with GPUs much more expensive than with Django's default PBKDF2.

The PBKDF2 and scrypt hashers stay in the list so any account created before this change (a superuser, for example) can still log in. Django re-hashes such a password with Argon2 the next time that user logs in.

It needs `argon2-cffi` (and its dependencies `argon2-cffi-bindings`, `cffi` and `pycparser`, pinned in `requirements.txt`).

### Rate limits

Django has no rate limiting of its own. Signup, login and the reset request page use `django-ratelimit` with `block=False`. When a limit is hit, the view skips the work and re-renders the form with status 429 and a "Too many … attempts. Try again later." message. Viewing a form (GET) is never limited.

| Page | Key | Limit | Why |
| --- | --- | --- | --- |
| Signup | client IP | 20 POSTs per hour | Slows mass account creation. Not lower, because a class on one campus network shares one IP. |
| Login | typed username or email (trimmed, lower-cased) | 5 POSTs per 15 minutes | Stops guessing one account's password, however many IPs it comes from. |
| Login | client IP | 30 POSTs per hour | Stops one IP trying many accounts, with room for a shared network. |
| Password reset | typed email (trimmed, lower-cased) | 3 POSTs per hour | Stops someone flooding one inbox with reset emails. |
| Password reset | client IP | 10 POSTs per hour | Stops one IP sending resets to many addresses. |

The reset limits apply whether or not the email has an account, so hitting one reveals nothing. The link page itself isn't limited: its token is signed, so guessing one isn't practical.

Known tradeoffs of the login limits:

- Every POST counts, successful or not.
- An account's username and its email are counted separately, so the per-account limit is effectively 5 tries for each.
- Anyone can lock an account out for 15 minutes by sending 5 wrong passwords for it. That's accepted for now.

Limitations to fix before production:

- **The counts live in Django's cache.** No `CACHES` is configured, so that's the default per-process `LocMemCache`: each server process counts separately and counts reset on restart. Production should use a shared cache such as Redis. For that reason `django_ratelimit` is not in `INSTALLED_APPS`: its system check fails on `LocMemCache` (`django_ratelimit.E003`), which would fail `manage.py check` in CI. The decorator works without it. Add it once a shared cache is configured.
- **Behind a reverse proxy** (Cloudflare, a tunnel, nginx) `REMOTE_ADDR` is the proxy's address, so every visitor would share one limit. The key must then use the forwarded client IP. Decide this when hosting is chosen.

## Tests

`accounts/tests.py`:

- `AccountPageTests`: each URL name resolves to the path above and each page returns 200 with its template.
- `SignupTests`: the form's fields, mismatched passwords, missing email, duplicate email, a valid signup logging in and redirecting, and the 21st POST in an hour returning 429. Username and email lookups are mocked by patching `QuerySet.exists`, and `SignupForm.save` and `login` are mocked, so no database is needed.
- `UsernameOrEmailBackendTests`: username, email ignoring case, username tried before email, wrong password, inactive user, an email shared by two accounts, an unknown account still running the hasher. `User.objects` is patched with a fake lookup.
- `LogoutTests`: a GET shows the button and doesn't log out; a POST logs out, redirects to the login page and shows the message; a signed-out POST shows no message; a POST without a CSRF token gets 403; PUT gets 405. A signed-in user is simulated by patching `django.contrib.auth.get_user`, which the auth middleware calls, and `auth_logout` is mocked.
- `NavTests`: the nav's signed-out links, and the signed-in name and logout form.
- `LoginTests`: the form label, the generic error, a good login redirecting, safe and unsafe `next`, the 6th try for one account and the 31st from one IP returning 429. `authenticate` and Django's `auth_login` are mocked.
- `PasswordResetRequestTests`: a known email gets one message whose link matches `password_reset_confirm` and carries a valid token; an unknown email gets the same redirect and no message; the 4th request for one email and the 11th from one IP return 429; the timeout is 1 hour; the login page links to the reset page. `PasswordResetForm.get_users` is mocked.
- `PasswordResetConfirmTests`: a malformed link shows the invalid page; a good link moves to `set-password`, rejects mismatched passwords, then saves the new password and goes to the login page with the message. Sessions use signed cookies here and `get_user` and `User.save` are mocked, so no database is needed.
- `PasswordHashingTests`: new hashes start with `argon2$` and verify.

These use `SimpleTestCase`, so they need no MongoDB and run in CI. Run them from `backend/`:

```sh
python manage.py test accounts --settings=config.settings_ci --verbosity 2
```

`MongoDBSignupTests` runs against a real MongoDB: signup creates the user with an Argon2 hash and signs them in; the same email in different case is rejected; login works with the username and with the email in different case, while a wrong password or an inactive account doesn't; logout needs a POST, clears the session and shows its message; and a full password reset by email works, the old password stops working, and the used link is refused. It is skipped unless `RUN_MONGODB_TESTS=1`, like `dialogue/test_profiles.py`. With `config.settings_ci` it uses `mongodb://127.0.0.1:27017`, so a throwaway local server works:

```sh
podman run -d --rm --name accounts-test-mongo -p 127.0.0.1:27017:27017 docker.io/library/mongo:8.0
RUN_MONGODB_TESTS=1 python manage.py test accounts --settings=config.settings_ci --verbosity 2
podman stop accounts-test-mongo
```
