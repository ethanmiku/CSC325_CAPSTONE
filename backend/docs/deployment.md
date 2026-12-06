# Backend hosting

Author: Sean Wallace, with Claude Code (Anthropic).

The backend ships as a Docker image. CI builds it, and on `main` publishes it to GitHub Container Registry. The server runs the image behind a Cloudflare Tunnel, and the database is a cloud MongoDB instance. With a tunnel, the server doesn't need an open port, and Cloudflare provides HTTPS.

How the server pulls new images and restarts the container isn't part of this repository.

## The image

`backend/Dockerfile`:

- Starts from `python:3.14-slim`, the same Python version CI uses, and installs `requirements.txt`.
- Runs `collectstatic` at build time. `settings.py` needs `DJANGO_SECRET_KEY`, `MONGODB_URI` and `MONGODB_DATABASE` to import, so the build passes placeholder values. Nothing connects to a database during the build.
- Serves static files (the admin's CSS and JS) with WhiteNoise, using `CompressedStaticFilesStorage`. No separate web server is needed.
- Runs as a non-root user, `app` (uid 10001).
- `backend/.dockerignore` keeps `.env` files, `.venv/`, `__pycache__/`, `staticfiles/` and `dialogue-eval.json` out of the image.

`backend/docker-entrypoint.sh` runs at every container start:

1. `python manage.py migrate --noinput`. If this fails, the container stops instead of serving an outdated schema.
2. `gunicorn` on port 8000 with **1 worker and 8 threads**.
   - The login and signup rate limits count in Django's default per-process cache (`LocMemCache`). With one process, every request counts against the same limits. More workers would each keep their own counts. The counts still reset when the container restarts (see "Passwords and rate limiting" in [accounts.md](accounts.md)).
   - `--no-control-socket` turns off gunicorn's control interface. Otherwise gunicorn tries to create a socket in the `app` user's home directory, which doesn't exist, and logs a permission error at every start.

### Health check

Every 30 seconds the image's `HEALTHCHECK` sends a GET to `http://127.0.0.1:8000/accounts/login/` from inside the container. It sends `X-Forwarded-Proto: https` so that Cloudflare mode doesn't redirect it.

- `DJANGO_ALLOWED_HOSTS` must include `127.0.0.1`. Otherwise Django answers the check with 400 and the container is marked unhealthy.
- The login page doesn't touch the rate limits: they only count POST requests.

## Environment variables

Pass them to the container (for example with an env file). Never bake them into the image.

| Variable | Required | Purpose |
| --- | --- | --- |
| `DJANGO_SECRET_KEY` | yes | Django's secret key. Use a long random value that isn't used anywhere else. |
| `MONGODB_URI` | yes | Connection string for the MongoDB server. |
| `MONGODB_DATABASE` | yes | Database name. |
| `DJANGO_ALLOWED_HOSTS` | for hosting | Comma-separated host names. Default `localhost,127.0.0.1,[::1]`. Hosted: the public host name plus `127.0.0.1`. |
| `DJANGO_CSRF_TRUSTED_ORIGINS` | for hosting | Comma-separated origins, such as `https://<public host>`. Without it, form posts (login, signup) fail CSRF checks behind HTTPS. |
| `DJANGO_BEHIND_CLOUDFLARE` | for hosting | `True` turns on Cloudflare mode (below). Default `False`. |
| `DJANGO_DEBUG` | no | Default `False`. Leave it off when hosted. |
| `ANTHROPIC_API_KEY`, `ANTHROPIC_MODEL` | no | The server's Claude key and model for NPC replies. If either is empty, the dialogue API returns its `ai_unavailable` error (503; see [dialogue-api.md](dialogue-api.md)). |
| `API_KEY_ENCRYPTION_KEY` | no | Fernet key that encrypts players' saved Anthropic keys. Keep it stable: changing it makes saved keys unreadable. See [accounts.md](accounts.md). |
| `EMAIL_HOST`, `EMAIL_PORT`, `EMAIL_HOST_USER`, `EMAIL_HOST_PASSWORD`, `EMAIL_USE_TLS`, `DEFAULT_FROM_EMAIL` | no | SMTP for password-reset email. Without `EMAIL_HOST`, emails are only printed to the container log. |

## Cloudflare mode

`DJANGO_BEHIND_CLOUDFLARE=True` sets:

- `SECURE_PROXY_SSL_HEADER = ('HTTP_X_FORWARDED_PROTO', 'https')`: Cloudflare ends HTTPS and forwards plain HTTP through the tunnel, and this header tells Django the original request was HTTPS.
- `SECURE_SSL_REDIRECT = True`: plain-HTTP requests are redirected to HTTPS.
- `RATELIMIT_IP_META_KEY = 'HTTP_CF_CONNECTING_IP'`: the rate limits use the visitor's IP from Cloudflare. Without this, every request would appear to come from the tunnel and all visitors would share one limit.
- `SESSION_COOKIE_SECURE` and `CSRF_COOKIE_SECURE`: cookies are only sent over HTTPS.

**Turn it on only when the tunnel is the only way to reach the container.** Django trusts these two headers without checking them. If the container's port were published, anyone could send fake headers to pretend a request was HTTPS or to get around the IP rate limits. A request that reaches a rate-limited view without `CF-Connecting-IP` makes django-ratelimit raise `ImproperlyConfigured`. That's acceptable while the tunnel is the only way in.

## CI

The `Backend-Image` job in `.github/workflows/ci-cd.yml`:

- Runs only after both `Build-Test-Deploy` and `Game-Test` pass.
- **On pull requests to `main`:** builds the image without pushing it, which catches a broken Dockerfile before merging.
- **On pushes to `main`:** builds and pushes `ghcr.io/ethanmiku/csc325_capstone-backend:sha-<full commit SHA>`. Each commit gets one tag; there's no `latest`. The image's `org.opencontainers.image.revision` label holds the commit SHA, so the server can tell which commit it is running.
- Doesn't run on pushes to other branches or on manual runs.
- Uses the workflow's `GITHUB_TOKEN` with `packages: write`. Docker layers are cached in GitHub Actions.

## Running the image locally

From `backend/`, with a temporary MongoDB:

```sh
docker build -t blackwood-backend .
docker network create blackwood-test
docker run -d --rm --name blackwood-mongo --network blackwood-test mongo:8.0
docker run -d --rm --name blackwood-backend --network blackwood-test -p 8000:8000 \
  -e DJANGO_SECRET_KEY=local-only \
  -e MONGODB_URI=mongodb://blackwood-mongo:27017 \
  -e MONGODB_DATABASE=blackwood \
  blackwood-backend
docker inspect -f '{{.State.Health.Status}}' blackwood-backend   # healthy after about a minute
```

Then open `http://localhost:8000/accounts/login/`. Leave `DJANGO_BEHIND_CLOUDFLARE` off locally: with it on, every page redirects to HTTPS.

Clean up with `docker stop blackwood-backend blackwood-mongo` and `docker network rm blackwood-test`.

## Verification

On 2026-12-05 the image was built and run as above, with Cloudflare mode on and the allowed hosts set to a public name plus `127.0.0.1`:

- Migrations ran, and the container became healthy.
- WhiteNoise served the admin CSS.
- A request without `X-Forwarded-Proto: https` was redirected to HTTPS.
- A request with an unknown host name got 400.
- The process ran as uid 10001.

### README verification follow-up — December 5, 2026

Author: OpenAI Codex, at John Rosario Castro's request.

Updated the root README to replace the outdated claim that Backend-Image had not
run. All three jobs passed in workflow run
[47588744257](https://github.com/ethanmiku/CSC325_CAPSTONE/actions/runs/47588744257),
including the image build and registry push. A read-only request to
`https://blackwood.mozzydash.com/api/health/` returned HTTP 200 and
`{"status":"ok"}`. This does not verify the deployed image revision, database
connectivity, or live NPC dialogue.

The README also now distinguishes the recommendation to update PRs with `main`
from the ruleset's actual enforcement, clarifies job timeouts, and provides
PowerShell and Bash commands for running all game test scenes. These are
documentation corrections; no workflow or runtime behavior changed.
