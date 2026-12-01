# Accounts app

Author: Claude Code (Anthropic), working with Sean Wallace.

The `accounts` Django app serves the web pages for account management: signing in, creating an account, signing out and resetting a password. These pages are separate from the JSON API under `/api/` that the game uses.

## URLs

| URL | URL name | Template |
| --- | --- | --- |
| `/accounts/login/` | `accounts:login` | `accounts/login.html` |
| `/accounts/signup/` | `accounts:signup` | `accounts/signup.html` |
| `/accounts/logout/` | `accounts:logout` | `accounts/logout.html` |
| `/accounts/password-reset/` | `accounts:password_reset` | `accounts/password_reset.html` |

Use the URL names with `reverse()` or `{% url %}` rather than writing the paths out.

## Why these names

The names follow Django's own auth views (`login`, `logout`, `password_reset`), and `/accounts/login/` is Django's default `LOGIN_URL`. Account creation is called `signup`, the usual name for it, since Django has no built-in view for it. An earlier draft listed both "signout" and "logout"; they mean the same thing, so only `logout` is kept.

## Current state

Each page is a placeholder: the view renders a template that extends `accounts/base.html`, which links the four pages together. There are no forms, models or authentication yet. The templates don't use `{{ user }}`, so rendering them doesn't touch the database.

When the real pages are built:

- Use the built-in `User` model, registered through `config.apps.MongoAuthConfig`, rather than adding a custom one.
- Make logout act only on POST, as Django's `LogoutView` does, so a link or prefetch can't sign someone out.

## Tests

`accounts/tests.py` checks that each URL name resolves to the path above and that each page returns 200 with its template. It uses `SimpleTestCase`, so it needs no MongoDB. Run it from `backend/`:

```sh
python manage.py test accounts --settings=config.settings_ci --verbosity 2
```
