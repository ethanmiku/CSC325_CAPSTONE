from django.conf import settings
from django.db import models
from django.views.decorators.debug import sensitive_variables

from . import api_keys
from .dev_permissions import DEV_CONSOLE_CODENAME


class AnthropicKey(models.Model):
    """A player's own Anthropic API key, stored encrypted."""

    user = models.OneToOneField(
        settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='anthropic_key')
    encrypted_key = models.TextField()
    last_four = models.CharField(max_length=4)
    updated_at = models.DateTimeField(auto_now=True)

    def __str__(self):
        return f'API key ending {self.last_four}'

    @sensitive_variables()
    def get_api_key(self):
        return api_keys.decrypt(self.encrypted_key)


class GameLink(models.Model):
    """A short-lived request to connect one game client to a browser account."""

    public_id = models.UUIDField(unique=True, editable=False)
    code_digest = models.CharField(max_length=64)
    poll_secret_digest = models.CharField(max_length=64)
    expires_at = models.DateTimeField(db_index=True)
    failed_attempts = models.PositiveSmallIntegerField(default=0)
    user = models.ForeignKey(settings.AUTH_USER_MODEL, null=True, on_delete=models.CASCADE)


class GameToken(models.Model):
    """A game credential issued once per approved link."""

    link = models.OneToOneField(GameLink, on_delete=models.CASCADE)
    user = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE)
    token_digest = models.CharField(max_length=64, unique=True)
    expires_at = models.DateTimeField(db_index=True)
    revoked_at = models.DateTimeField(null=True, default=None)

    class Meta:
        permissions = [(DEV_CONSOLE_CODENAME, 'Can use dev console')]
