from django.conf import settings
from django.db import models
from django.views.decorators.debug import sensitive_variables

from . import api_keys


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
