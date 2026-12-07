import json
from datetime import timedelta
from secrets import compare_digest, randbelow, token_urlsafe
from uuid import uuid4

from django.contrib import messages
from django.contrib.auth.decorators import login_required
from django.db.models import F
from django.http import JsonResponse
from django.shortcuts import redirect, render
from django.urls import reverse, reverse_lazy
from django.utils import timezone
from django.utils.crypto import salted_hmac
from django.views.decorators.cache import never_cache
from django.views.decorators.csrf import csrf_exempt, csrf_protect
from django.views.decorators.debug import sensitive_post_parameters, sensitive_variables
from django.views.decorators.http import require_http_methods, require_POST
from django_ratelimit.decorators import ratelimit

from .game_authentication import secret_digest
from .models import GameLink, GameToken


LINK_LIFETIME = timedelta(minutes=10)
TOKEN_LIFETIME = timedelta(hours=12)
POLL_INTERVAL = 5
MAX_CODE_ATTEMPTS = 5


def _code_digest(link_id, code):
    # The application secret protects these short codes against offline guessing.
    return salted_hmac('accounts.game-link', f'{link_id}:{code}', algorithm='sha256').hexdigest()


@never_cache
@csrf_exempt
@require_POST
@ratelimit(key='ip', rate='20/h', method='POST', block=False)
@sensitive_variables()
def start_game_link(request):
    if request.limited:
        return JsonResponse({'status': 'rate_limited'}, status=429)

    link_id = uuid4()
    code = f'{randbelow(100_000_000):08d}'
    poll_secret = token_urlsafe(32)
    GameLink.objects.create(
        public_id=link_id,
        code_digest=_code_digest(link_id, code),
        poll_secret_digest=secret_digest(poll_secret),
        expires_at=timezone.now() + LINK_LIFETIME,
    )
    return JsonResponse({
        'confirmation_code': code,
        'approval_path': reverse('accounts:game_link_approve', args=[link_id]),
        'poll_path': reverse('accounts:game_link_poll', args=[link_id]),
        'poll_secret': poll_secret,
        'poll_interval_seconds': POLL_INTERVAL,
        'expires_in_seconds': int(LINK_LIFETIME.total_seconds()),
    }, status=201)


@never_cache
@csrf_protect
@login_required(login_url=reverse_lazy('accounts:login'))
@require_http_methods(['GET', 'POST'])
@sensitive_post_parameters('confirmation_code')
@sensitive_variables()
def approve_game_link(request, link_id):
    template = 'accounts/game_link_approve.html'
    pending = GameLink.objects.filter(
        public_id=link_id, user__isnull=True, failed_attempts__lt=MAX_CODE_ATTEMPTS,
    )
    link = pending.filter(expires_at__gt=timezone.now()).first()
    if link is None:
        return render(request, template, {'unavailable': True}, status=410)
    if request.method == 'GET':
        return render(request, template)

    code = request.POST.get('confirmation_code', '').strip()
    current = pending.filter(expires_at__gt=timezone.now())
    if (len(code) != 8 or not code.isascii() or not code.isdigit()
            or not compare_digest(_code_digest(link_id, code), link.code_digest)):
        current.update(failed_attempts=F('failed_attempts') + 1)
        return render(request, template, {'wrong_code': True}, status=400)

    if not current.update(user_id=request.user.pk):
        return render(request, template, {'unavailable': True}, status=410)
    messages.success(request, 'Game approved. Save an Anthropic API key here if you need one for dialogue.')
    return redirect('accounts:home')


@never_cache
@csrf_exempt
@require_POST
@ratelimit(key='ip', rate='90/m', method='POST', block=False)
@sensitive_variables()
def poll_game_link(request, link_id):
    if request.limited:
        return JsonResponse({'status': 'rate_limited'}, status=429)
    if request.content_type != 'application/json':
        return JsonResponse({'status': 'invalid_request'}, status=415)
    try:
        data = json.loads(request.body)
    except (ValueError, RecursionError):
        return JsonResponse({'status': 'invalid_request'}, status=400)
    secret = data.get('poll_secret') if isinstance(data, dict) else None
    if not isinstance(secret, str) or len(secret) != 43 or not secret.isascii():
        return JsonResponse({'status': 'invalid_request'}, status=400)

    link = GameLink.objects.filter(public_id=link_id, poll_secret_digest=secret_digest(secret)).first()
    now = timezone.now()
    if link is None or link.expires_at <= now or link.failed_attempts >= MAX_CODE_ATTEMPTS:
        return JsonResponse({'status': 'link_unavailable'}, status=410)
    if link.user_id is None:
        return JsonResponse({'status': 'pending'}, status=202)

    raw_token = token_urlsafe(32)
    # The unique link guarantees one issuance even when two polls race.
    _, created = GameToken.objects.get_or_create(link=link, defaults={
        'user_id': link.user_id,
        'token_digest': secret_digest(raw_token),
        'expires_at': now + TOKEN_LIFETIME,
    })
    if not created:
        return JsonResponse({'status': 'already_redeemed'}, status=409)
    return JsonResponse({
        'status': 'approved',
        'access_token': raw_token,
        'expires_in_seconds': int(TOKEN_LIFETIME.total_seconds()),
        # Stable across reconnects, so the game can key local saves to the account.
        'account_id': str(link.user_id),
    })
