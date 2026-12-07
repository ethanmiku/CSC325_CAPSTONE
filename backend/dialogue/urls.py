from django.urls import path

from .dev_console import DevConsoleMessageView
from .views import DialogueMessageView, HealthView

app_name = 'dialogue'

urlpatterns = [
    path('dev-console/message/', DevConsoleMessageView.as_view(), name='dev_console_message'),
    path('health/', HealthView.as_view(), name='health'),
    path('dialogue/message/', DialogueMessageView.as_view(), name='message'),
]
