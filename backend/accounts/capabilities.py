from django.utils.cache import add_never_cache_headers
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response

from dialogue.views import DialogueAPIView

from .dev_permissions import can_use_dev_console
from .game_authentication import GameBearerAuthentication


class AccountCapabilitiesView(DialogueAPIView):
    authentication_classes = [GameBearerAuthentication]
    permission_classes = [IsAuthenticated]

    def finalize_response(self, request, response, *args, **kwargs):
        response = super().finalize_response(request, response, *args, **kwargs)
        add_never_cache_headers(response)
        return response

    def get(self, request):
        return Response({'dev_console': can_use_dev_console(request.user)})
