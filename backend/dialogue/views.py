import logging

from cryptography.fernet import InvalidToken
from django.core.exceptions import ImproperlyConfigured
from django.views.decorators.debug import sensitive_variables
from rest_framework.parsers import JSONParser
from rest_framework.permissions import AllowAny, IsAuthenticated
from rest_framework.renderers import JSONRenderer
from rest_framework.response import Response
from rest_framework.throttling import UserRateThrottle
from rest_framework.views import APIView

from accounts.game_authentication import GameBearerAuthentication
from accounts.models import AnthropicKey

from .exceptions import APIKeyMissing, APIKeyUnreadable, dialogue_exception_handler
from .history import get_history_messages, save_exchange
from .serializers import DialogueMessageSerializer
from .services import AIUnavailable, generate_reply


logger = logging.getLogger(__name__)


@sensitive_variables()
def load_account_api_key(user_id):
    saved_key = AnthropicKey.objects.filter(user_id=user_id).first()
    if saved_key is None:
        raise APIKeyMissing()
    try:
        return saved_key.get_api_key()
    except InvalidToken:
        raise APIKeyUnreadable() from None
    except ImproperlyConfigured:
        logger.error('Dialogue API key encryption is misconfigured.')
        raise AIUnavailable() from None


class DialogueAPIView(APIView):
    """Common JSON response and exception handling for dialogue endpoints."""

    authentication_classes = []
    permission_classes = [AllowAny]
    renderer_classes = [JSONRenderer]
    throttle_classes = []
    parser_classes = [JSONParser]

    def get_exception_handler(self):
        return dialogue_exception_handler


class HealthView(DialogueAPIView):
    """Report API reachability without checking external services."""

    def get(self, request):
        return Response({'status': 'ok'})


class DialogueMessageThrottle(UserRateThrottle):
    scope = 'dialogue_message'
    rate = '20/min'


class DialogueMessageView(DialogueAPIView):
    authentication_classes = [GameBearerAuthentication]
    permission_classes = [IsAuthenticated]
    throttle_classes = [DialogueMessageThrottle]

    @sensitive_variables('api_key')
    def post(self, request):
        serializer = DialogueMessageSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        data = serializer.validated_data
        scope = {
            'user_id': request.user.pk,
            'game_session_id': data['game_session_id'],
            'npc_id': data['npc_id'],
        }
        api_key = load_account_api_key(scope['user_id'])
        history = get_history_messages(**scope)
        reply = generate_reply(
            data['npc_id'], data['message'], history, api_key=api_key,
            current_day=data['current_day'], discovered_evidence_ids=data['discovered_evidence_ids'],
        )
        save_exchange(**scope, player_message=data['message'], npc_reply=reply)
        return Response({'npc_id': data['npc_id'], 'reply': reply})
