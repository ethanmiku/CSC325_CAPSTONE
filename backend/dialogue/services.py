"""Claude integration for validated dialogue requests."""

import anthropic
from django.conf import settings
from django.views.decorators.debug import sensitive_variables
from rest_framework.exceptions import APIException

from .npc_data import get_npc
from .prompts import build_npc_prompt


class AIUnavailable(APIException):
    status_code = 503
    default_code = 'ai_unavailable'
    default_detail = 'The character cannot respond right now. Please try again.'


class AITimeout(APIException):
    status_code = 504
    default_code = 'ai_timeout'
    default_detail = 'The character took too long to respond. Please try again.'


class AIInvalidResponse(APIException):
    status_code = 502
    default_code = 'ai_invalid_response'
    default_detail = 'The character returned an unusable reply. Please try again.'


class AIKeyRejected(APIException):
    status_code = 409
    default_code = 'api_key_rejected'
    default_detail = 'Anthropic could not use your API key. Check it on your account page.'


class AIRateLimited(APIException):
    status_code = 429
    default_code = 'ai_rate_limited'
    default_detail = 'Anthropic is limiting requests right now. Please try again later.'


# Redact the key from production error reports, including SDK stack frames.
@sensitive_variables()
def generate_reply(npc_id, message, history, *, api_key, current_day=1, discovered_evidence_ids=()):
    system = build_npc_prompt(
        get_npc(npc_id), current_day=current_day, discovered_evidence_ids=discovered_evidence_ids,
    )
    return request_claude_reply(message, history, api_key=api_key, system=system, max_tokens=300)


@sensitive_variables()
def request_claude_reply(message, history, *, api_key, system, max_tokens):
    api_key = api_key.strip()
    model = settings.ANTHROPIC_MODEL.strip()
    if not api_key or not model or api_key.startswith('replace-with-') or model.startswith('replace-with-'):
        raise AIUnavailable()

    messages = [dict(turn) for turn in history]
    messages.append({'role': 'user', 'content': message})

    try:
        with anthropic.Anthropic(api_key=api_key, timeout=30.0, max_retries=0) as client:
            result = client.messages.create(
                model=model,
                max_tokens=max_tokens,
                system=system,
                messages=messages,
            )
    except anthropic.APITimeoutError:
        raise AITimeout() from None
    except anthropic.APIResponseValidationError:
        raise AIInvalidResponse() from None
    except (anthropic.AuthenticationError, anthropic.PermissionDeniedError):
        raise AIKeyRejected() from None
    except anthropic.RateLimitError:
        raise AIRateLimited() from None
    except anthropic.APIError:
        raise AIUnavailable() from None

    # A token-limited response can contain text but still end mid-sentence.
    if getattr(result, 'stop_reason', None) == 'max_tokens':
        raise AIInvalidResponse()

    content = getattr(result, 'content', None)
    if not isinstance(content, list):
        raise AIInvalidResponse()
    text_blocks = []
    for block in content:
        if getattr(block, 'type', None) == 'text':
            text = getattr(block, 'text', None)
            if not isinstance(text, str):
                raise AIInvalidResponse()
            text_blocks.append(text)
    reply = '\n'.join(text_blocks).strip()
    if not reply or len(reply) > 4000:
        raise AIInvalidResponse()
    return reply
