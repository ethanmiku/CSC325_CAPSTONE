FROM python:3.14-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1

WORKDIR /app

COPY requirements.txt .
RUN pip install -r requirements.txt

COPY . .

# settings.py requires these at import time
RUN DJANGO_SECRET_KEY=build-only MONGODB_URI=mongodb://unused MONGODB_DATABASE=unused \
        python manage.py collectstatic --noinput \
 && chmod +x docker-entrypoint.sh \
 && useradd --uid 10001 --no-create-home --shell /usr/sbin/nologin app

USER app
EXPOSE 8000

HEALTHCHECK --interval=30s --timeout=5s --start-period=60s --retries=3 \
  CMD python -c "import urllib.request as r; r.urlopen(r.Request('http://127.0.0.1:8000/accounts/login/', headers={'X-Forwarded-Proto': 'https'}), timeout=4)"

ENTRYPOINT ["./docker-entrypoint.sh"]
