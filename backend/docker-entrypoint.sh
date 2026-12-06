#!/bin/sh
set -e
python manage.py migrate --noinput
exec gunicorn config.wsgi:application \
  --bind 0.0.0.0:8000 \
  --workers 1 --threads 8 \
  --worker-tmp-dir /dev/shm \
  --no-control-socket \
  --access-logfile -
