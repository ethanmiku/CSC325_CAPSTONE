"""Encrypting players' Anthropic API keys and checking them with Anthropic.

Nothing here logs or returns a key, or passes the SDK's error text along.
Functions that hold a key are marked sensitive_variables, so Django's error
reports show stars for their local variables and those of everything they
call (the Anthropic SDK and httpx included). Django only applies this when
DEBUG is False; the DEBUG page shows everything.
"""

import anthropic
from cryptography.fernet import Fernet
from django.conf import settings
from django.core.exceptions import ImproperlyConfigured
from django.views.decorators.debug import sensitive_variables

GENERATE_COMMAND = (
    'python -c "from cryptography.fernet import Fernet; '
    'print(Fernet.generate_key().decode())"'
)


class KeyRejected(Exception):
    """Anthropic refused the key."""


class KeyCheckUnavailable(Exception):
    """Anthropic couldn't be reached, so the key wasn't checked."""


@sensitive_variables()
def _fernet():
    secret = settings.API_KEY_ENCRYPTION_KEY
    if not secret:
        raise ImproperlyConfigured(
            f'API_KEY_ENCRYPTION_KEY is not set. Generate one with {GENERATE_COMMAND} '
            'and add it to .env.'
        )
    try:
        return Fernet(secret)
    except (TypeError, ValueError):
        # The message leaves the setting's value out.
        raise ImproperlyConfigured(
            "API_KEY_ENCRYPTION_KEY isn't a valid Fernet key. Generate one with "
            f'{GENERATE_COMMAND} and put it in .env.'
        ) from None


@sensitive_variables()
def encrypt(key):
    return _fernet().encrypt(key.encode()).decode()


@sensitive_variables()
def decrypt(token):
    return _fernet().decrypt(token.encode()).decode()


@sensitive_variables()
def check_with_anthropic(key):
    """Raise KeyRejected or KeyCheckUnavailable unless Anthropic accepts the key.

    Listing models uses no tokens.
    """
    try:
        with anthropic.Anthropic(api_key=key, timeout=10.0, max_retries=0) as client:
            client.models.list(limit=1)
    except (anthropic.AuthenticationError, anthropic.PermissionDeniedError):
        raise KeyRejected() from None
    except anthropic.APIError:
        raise KeyCheckUnavailable() from None
