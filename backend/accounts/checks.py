"""Startup checks for the accounts app (run by manage.py check and runserver)."""

from django.conf import settings
from django.core import checks
from django.core.exceptions import ImproperlyConfigured

from . import api_keys


@checks.register()
def check_api_key_encryption(app_configs=None, **kwargs):
    # A missing key is only a warning so setups that don't save API keys
    # still start. A malformed one is an error: it can never work.
    try:
        api_keys._fernet()
    except ImproperlyConfigured as error:
        if not settings.API_KEY_ENCRYPTION_KEY:
            return [checks.Warning(
                str(error), hint="Players can't save API keys until it's set.", id='accounts.W001')]
        return [checks.Error(str(error), id='accounts.E001')]
    return []
