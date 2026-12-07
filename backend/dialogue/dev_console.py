from django.views.decorators.debug import sensitive_variables
from rest_framework import serializers
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response
from rest_framework.throttling import UserRateThrottle

from accounts.dev_permissions import CanUseDevConsole
from accounts.game_authentication import GameBearerAuthentication

from .serializers import StrictObjectSerializer, StrictTextField
from .services import AIInvalidResponse, AITimeout, AIUnavailable, request_claude_reply
from .views import DialogueAPIView, load_account_api_key


DEV_CONSOLE_PROMPT = (
    'You are a development assistant for the Blackwood Manor mystery game. '
    'Help with design, dialogue drafts, and questions based on the context the developer provides. '
    'Keep replies concise and identify assumptions when game details are missing.'
)


class ConsoleExchangeSerializer(StrictObjectSerializer):
    message = StrictTextField(max_length=1000)
    reply = StrictTextField(max_length=4000)


class ConsoleMessageSerializer(StrictObjectSerializer):
    message = StrictTextField(max_length=1000)
    history = ConsoleExchangeSerializer(many=True, max_length=4, default=list)


class DevConsoleThrottle(UserRateThrottle):
    scope = 'dev_console'
    rate = '10/min'


class DevConsoleMessageView(DialogueAPIView):
    authentication_classes = [GameBearerAuthentication]
    permission_classes = [IsAuthenticated, CanUseDevConsole]
    throttle_classes = [DevConsoleThrottle]

    @sensitive_variables('api_key')
    def post(self, request):
        serializer = ConsoleMessageSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        data = serializer.validated_data
        history = []
        for exchange in data['history']:
            history.extend([
                {'role': 'user', 'content': exchange['message']},
                {'role': 'assistant', 'content': exchange['reply']},
            ])
        try:
            api_key = load_account_api_key(request.user.pk)
            reply = request_claude_reply(
                data['message'], history, api_key=api_key,
                system=DEV_CONSOLE_PROMPT, max_tokens=800,
            )
        except AIUnavailable:
            raise AIUnavailable('Claude is unavailable. Please try again.') from None
        except AITimeout:
            raise AITimeout('Claude took too long to respond. Please try again.') from None
        except AIInvalidResponse:
            raise AIInvalidResponse(
                'Claude returned an incomplete or unusable reply. Try a shorter request.',
            ) from None
        return Response({'reply': reply})
