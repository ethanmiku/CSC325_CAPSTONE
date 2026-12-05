from hashlib import sha256

from django.utils import timezone
from django.views.decorators.debug import sensitive_variables
from rest_framework.authentication import BaseAuthentication, get_authorization_header
from rest_framework.exceptions import AuthenticationFailed

from .models import GameToken


def secret_digest(secret):
    """Hash a randomly generated, high-entropy game credential."""
    return sha256(secret.encode('ascii')).hexdigest()


class GameBearerAuthentication(BaseAuthentication):
    @sensitive_variables()
    def authenticate(self, request):
        header = get_authorization_header(request).split()
        if not header or header[0].lower() != b'bearer':
            return None
        if len(header) != 2 or len(header[1]) != 43 or not header[1].isascii():
            raise AuthenticationFailed('Invalid game token.')

        token = GameToken.objects.filter(
            token_digest=secret_digest(header[1].decode('ascii')),
            expires_at__gt=timezone.now(),
            revoked_at__isnull=True,
        ).first()
        if token is None or not token.user.is_active:
            raise AuthenticationFailed('Invalid or expired game token.')
        return token.user, token

    def authenticate_header(self, request):
        return 'Bearer'
