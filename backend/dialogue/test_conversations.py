"""Exercise Django, validation, service, SDK, and error formatting together.

The database operations and HTTP transport are simulated.
"""

import json
from contextlib import contextmanager
from types import SimpleNamespace
from unittest.mock import patch
from uuid import UUID, uuid4

import anthropic
import httpx2
from bson import ObjectId
from django.contrib.auth.models import User
from django.core.cache import cache
from django.test import SimpleTestCase, override_settings
from django.urls import reverse
from rest_framework.test import APIClient

from accounts.api_keys import encrypt
from accounts.game_authentication import secret_digest
from accounts.models import AnthropicKey, GameToken

from .models import DialogueExchange
from .management.commands.seed_npc_profiles import SEED_PROFILES
from .test_profiles import mock_profile_lookup


@override_settings(ANTHROPIC_API_KEY='server-key', ANTHROPIC_MODEL='test-model')
class ConversationIntegrationTests(SimpleTestCase):
    def setUp(self):
        cache.clear()
        self.client = APIClient(enforce_csrf_checks=True)
        self.url = reverse('dialogue:message')
        self.lookup = self.enterContext(mock_profile_lookup())
        self.player = User(id=ObjectId(), username='detective')
        self.other_player = User(id=ObjectId(), username='inspector')
        self.player_token = 'p' * 43
        self.other_token = 'o' * 43
        self.tokens = {
            secret_digest(self.player_token): GameToken(user=self.player),
            secret_digest(self.other_token): GameToken(user=self.other_player),
        }
        self.keys = {
            self.player.pk: AnthropicKey(encrypted_key=encrypt('test-key')),
            self.other_player.pk: AnthropicKey(encrypted_key=encrypt('other-key')),
        }
        tokens = self.enterContext(patch.object(GameToken.objects, 'filter'))
        tokens.side_effect = lambda *, token_digest, **kwargs: SimpleNamespace(
            first=lambda: self.tokens.get(token_digest),
        )
        keys = self.enterContext(patch.object(AnthropicKey.objects, 'filter'))
        keys.side_effect = lambda *, user_id: SimpleNamespace(first=lambda: self.keys.get(user_id))

        self.session_id = str(uuid4())
        self.exchanges = []
        self.enterContext(patch('dialogue.views.save_exchange', side_effect=self.save_exchange))
        self.enterContext(patch('dialogue.history.get_recent_exchanges', side_effect=self.get_exchanges))

    def save_exchange(self, **fields):
        self.exchanges.append(DialogueExchange(**fields))

    def get_exchanges(self, *, user_id, game_session_id, npc_id):
        return [
            exchange for exchange in self.exchanges
            if exchange.user_id == user_id and exchange.game_session_id == game_session_id
            and exchange.npc_id == npc_id
        ][-10:]

    def post_message(self, message='Hello', *, token=None, **extra):
        return self.client.post(self.url, {
            'game_session_id': self.session_id,
            'npc_id': 'butler',
            'message': message,
            **extra,
        }, format='json', HTTP_AUTHORIZATION=f'Bearer {token or self.player_token}')

    def provider_reply(self, text='Good evening.', stop_reason='end_turn'):
        return httpx2.Response(200, json={
            'id': 'msg_test',
            'type': 'message',
            'role': 'assistant',
            'model': 'test-model',
            'content': [{'type': 'text', 'text': text}],
            'stop_reason': stop_reason,
            'stop_sequence': None,
            'usage': {'input_tokens': 40, 'output_tokens': 10},
        })

    @contextmanager
    def provider(self, respond):
        """Keep the real SDK but intercept every outbound HTTP request."""
        real_constructor = anthropic.Anthropic

        def create_client(**kwargs):
            return real_constructor(
                **kwargs, http_client=httpx2.Client(transport=httpx2.MockTransport(respond)),
            )

        with patch('dialogue.services.anthropic.Anthropic', side_effect=create_client):
            yield

    def assert_error(self, response, status, code):
        self.assertEqual(response.status_code, status)
        self.assertEqual(response['Content-Type'], 'application/json')
        body = response.json()
        self.assertEqual(body['error']['code'], code)
        self.assertNotIn('reply', body)
        self.assertNotIn('private-provider-details', response.content.decode())
        self.assertNotIn('test-key', response.content.decode())

    def test_two_turn_conversation_preserves_history_and_appends_current_message_once(self):
        requests = []

        def respond(request):
            requests.append(json.loads(request.content))
            return self.provider_reply('My name is Arthur.' if len(requests) == 1
                                       else 'You asked my name.')

        with self.provider(respond):
            first = self.post_message('What is your name?')
            self.assertEqual(first.status_code, 200)
            history = [
                {'role': 'user', 'content': 'What is your name?'},
                {'role': 'assistant', 'content': first.json()['reply']},
            ]
            follow_up = self.post_message('What did I just ask you?')

        self.assertEqual(follow_up.status_code, 200)
        self.assertEqual(len(requests), 2)
        self.assertEqual(requests[0]['messages'], [history[0]])
        self.assertEqual(requests[1]['messages'], history + [
            {'role': 'user', 'content': 'What did I just ask you?'},
        ])
        self.assertEqual(requests[0]['system'], requests[1]['system'])
        self.assertIn('Arthur', requests[1]['system'])
        # The simulated provider verifies forwarding, not real model memory.
        self.assertEqual(follow_up.json()['reply'], 'You asked my name.')

    def test_new_session_does_not_reuse_previous_requests(self):
        messages = []

        def respond(request):
            messages.append(json.loads(request.content)['messages'])
            return self.provider_reply()

        with self.provider(respond):
            self.assertEqual(self.post_message('First conversation').status_code, 200)
            self.assertEqual(self.post_message('New conversation', game_session_id=str(uuid4())).status_code, 200)
        self.assertEqual(messages[1], [{'role': 'user', 'content': 'New conversation'}])

    def test_accounts_with_identical_playthrough_and_npc_use_their_own_keys_and_history(self):
        self.exchanges.append(DialogueExchange(
            game_session_id=UUID(self.session_id), npc_id='butler',
            player_message='Ownerless question', npc_reply='Ownerless reply',
        ))
        requests = []

        def respond(request):
            requests.append((request.headers['x-api-key'], json.loads(request.content)['messages']))
            return self.provider_reply()

        with self.provider(respond):
            self.assertEqual(self.post_message('First player question').status_code, 200)
            self.assertEqual(self.post_message('Other player question', token=self.other_token).status_code, 200)
            self.assertEqual(self.post_message('First player follow-up').status_code, 200)

        self.assertEqual(requests, [
            ('test-key', [{'role': 'user', 'content': 'First player question'}]),
            ('other-key', [{'role': 'user', 'content': 'Other player question'}]),
            ('test-key', [
                {'role': 'user', 'content': 'First player question'},
                {'role': 'assistant', 'content': 'Good evening.'},
                {'role': 'user', 'content': 'First player follow-up'},
            ]),
        ])
        self.assertEqual([exchange.user_id for exchange in self.exchanges], [
            None, self.player.pk, self.other_player.pk, self.player.pk,
        ])

    def test_key_replacement_uses_the_new_key_on_retry_and_saves_only_success(self):
        keys = []

        def respond(request):
            keys.append(request.headers['x-api-key'])
            if keys[-1] == 'test-key':
                return httpx2.Response(401, json={'type': 'error', 'error': {
                    'type': 'authentication_error', 'message': 'private-provider-details test-key',
                }})
            return self.provider_reply()

        with self.provider(respond):
            self.assert_error(self.post_message('Where were you?'), 409, 'api_key_rejected')
            self.assertEqual(self.exchanges, [])
            self.keys[self.player.pk].encrypted_key = encrypt('replacement-key')
            self.assertEqual(self.post_message('Where were you?').status_code, 200)

        self.assertEqual(keys, ['test-key', 'replacement-key'])
        self.assertEqual(len(self.exchanges), 1)
        self.assertEqual(self.exchanges[0].user_id, self.player.pk)

    def test_returning_to_npc_reuses_only_that_npcs_previous_turns(self):
        requests = []

        def respond(request):
            requests.append(json.loads(request.content)['messages'])
            return self.provider_reply()

        with self.provider(respond):
            for message, npc_id in (
                ('Arthur private question', 'butler'),
                ('Clara private question', 'clara_blackwood'),
                ('Arthur follow-up', 'butler'),
                ('Arthur second follow-up', 'butler'),
            ):
                self.assertEqual(self.post_message(message, npc_id=npc_id).status_code, 200)

        self.assertEqual(requests[1], [{'role': 'user', 'content': 'Clara private question'}])
        self.assertEqual(requests[3], [
            {'role': 'user', 'content': 'Arthur private question'},
            {'role': 'assistant', 'content': 'Good evening.'},
            {'role': 'user', 'content': 'Arthur follow-up'},
            {'role': 'assistant', 'content': 'Good evening.'},
            {'role': 'user', 'content': 'Arthur second follow-up'},
        ])

    def test_history_budget_keeps_newest_complete_exchanges(self):
        requests = []

        def respond(request):
            requests.append(json.loads(request.content)['messages'])
            return self.provider_reply('y' * 4000)

        questions = [str(index) * 1000 for index in range(5)]
        with self.provider(respond):
            for question in questions:
                self.assertEqual(self.post_message(question).status_code, 200)
            self.assertEqual(self.post_message('Follow-up').status_code, 200)

        expected = []
        for question in questions[1:]:
            expected.extend([
                {'role': 'user', 'content': question},
                {'role': 'assistant', 'content': 'y' * 4000},
            ])
        self.assertEqual(requests[-1], expected + [{'role': 'user', 'content': 'Follow-up'}])

    def test_same_question_only_sends_each_npcs_authorized_facts(self):
        requests = []
        npc_ids = (
            'butler', 'clara_blackwood', 'benedict_saintclair', 'eve_appleton', 'victor_cain',
        )
        self.assertEqual(set(SEED_PROFILES), set(npc_ids))
        question = 'What did you do and what did you notice?'

        def respond(request):
            requests.append(json.loads(request.content))
            return self.provider_reply()

        with self.provider(respond):
            for npc_id in npc_ids:
                response = self.post_message(question, npc_id=npc_id)
                self.assertEqual(response.status_code, 200)
                self.assertEqual(response.json()['npc_id'], npc_id)

        self.assertEqual(self.lookup.call_count, len(npc_ids))
        for request, npc_id in zip(requests, npc_ids, strict=True):
            with self.subTest(npc_id=npc_id):
                profile = SEED_PROFILES[npc_id]
                system = request['system']
                for field in ('name', 'personality', 'background'):
                    self.assertIn(profile[field], system)
                facts = system.split('Facts you know:\n', 1)[1].split('\n\n', 1)[0]
                self.assertEqual(facts.splitlines(), [f'- {fact}' for fact in profile['known_facts']])
                for other_id in set(npc_ids) - {npc_id}:
                    other = SEED_PROFILES[other_id]
                    for detail in (other['personality'], other['background'], *other['known_facts']):
                        self.assertNotIn(detail, system)
                self.assertNotRegex(
                    system.lower(),
                    r'\b(?:lazarus|cover[- ]up|creature|growl|revenge|resentment|confess\w*)\b'
                    r'|\b(?:your son|killed edmund|murdered edmund)\b',
                )
                self.assertEqual(request['messages'], [{'role': 'user', 'content': question}])

    @patch('dialogue.services.anthropic.Anthropic')
    def test_unknown_npc_never_constructs_provider_client(self, constructor):
        for npc_id in ('unknown', 'Butler', ' butler '):
            with self.subTest(npc_id=npc_id):
                self.assert_error(self.post_message(npc_id=npc_id), 404, 'npc_not_found')
                self.lookup.assert_called_with(npc_id=npc_id)
        constructor.assert_not_called()

    @patch('dialogue.services.anthropic.Anthropic')
    def test_rejected_input_never_constructs_provider_client(self, constructor):
        cases = [
            {'message': 'x' * 1001},
            {'game_session_id': 'invalid-uuid'},
            {'history': []},
        ]
        for changes in cases:
            with self.subTest(changes=changes):
                self.assert_error(self.post_message(**changes), 400, 'invalid_request')
        self.lookup.assert_not_called()
        constructor.assert_not_called()

    def test_provider_http_failures_are_sanitized_and_not_retried(self):
        for status, expected_status, code in (
            (400, 503, 'ai_unavailable'),
            (401, 409, 'api_key_rejected'),
            (403, 409, 'api_key_rejected'),
            (404, 503, 'ai_unavailable'),
            (429, 429, 'ai_rate_limited'),
            (500, 503, 'ai_unavailable'),
            (529, 503, 'ai_unavailable'),
        ):
            with self.subTest(status=status):
                attempts = []

                def respond(request):
                    attempts.append(request)
                    return httpx2.Response(status, json={'type': 'error', 'error': {
                        'type': 'api_error', 'message': 'private-provider-details test-key',
                    }})

                with self.provider(respond):
                    response = self.post_message()
                self.assert_error(response, expected_status, code)
                self.assertEqual(len(attempts), 1)
                self.assertEqual(self.exchanges, [])

    def test_timeout_is_sanitized_and_not_retried(self):
        attempts = []

        def respond(request):
            attempts.append(request)
            raise httpx2.ReadTimeout('private-provider-details', request=request)

        with self.provider(respond):
            response = self.post_message()
        self.assert_error(response, 504, 'ai_timeout')
        self.assertEqual(len(attempts), 1)

    def test_token_limited_reply_is_rejected_without_continuation_request(self):
        attempts = []

        def respond(request):
            attempts.append(request)
            return self.provider_reply('I was in the kitchen when', stop_reason='max_tokens')

        with self.provider(respond):
            response = self.post_message()
        self.assert_error(response, 502, 'ai_invalid_response')
        self.assertEqual(len(attempts), 1)

    def test_unusable_provider_text_is_rejected(self):
        for text in ('', '   ', 'x' * 4001):
            with self.subTest(length=len(text)):
                with self.provider(lambda request: self.provider_reply(text)):
                    response = self.post_message()
                self.assert_error(response, 502, 'ai_invalid_response')

    def test_failed_turns_are_not_saved_until_player_retries_successfully(self):
        question = 'Where were you when you heard the noise?'
        reply = 'I was preparing dinner in the kitchen.'
        requests = []

        def unavailable(request):
            return httpx2.Response(529, json={'type': 'error', 'error': {
                'type': 'overloaded_error', 'message': 'private-provider-details',
            }})

        def timeout(request):
            raise httpx2.ReadTimeout('private-provider-details', request=request)

        def invalid(request):
            return self.provider_reply('   ')

        outcomes = iter((unavailable, timeout, invalid, lambda request: self.provider_reply(reply)))

        def respond(request):
            requests.append(json.loads(request.content)['messages'])
            return next(outcomes)(request)

        with self.provider(respond):
            for status, code in (
                (503, 'ai_unavailable'),
                (504, 'ai_timeout'),
                (502, 'ai_invalid_response'),
            ):
                with self.subTest(code=code):
                    self.assert_error(self.post_message(question), status, code)
                    self.assertEqual(self.exchanges, [])

            response = self.post_message(question)

        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json(), {'npc_id': 'butler', 'reply': reply})
        self.assertEqual(requests, [[{'role': 'user', 'content': question}]] * 4)
        self.assertEqual(len(self.exchanges), 1)
        exchange = self.exchanges[0]
        self.assertEqual(str(exchange.game_session_id), self.session_id)
        self.assertEqual(exchange.npc_id, 'butler')
        self.assertEqual(exchange.player_message, question)
        self.assertEqual(exchange.npc_reply, reply)

    @patch('dialogue.services.anthropic.Anthropic')
    def test_health_still_works_with_missing_claude_configuration(self, constructor):
        with override_settings(ANTHROPIC_API_KEY='', ANTHROPIC_MODEL=''):
            health = APIClient().get(reverse('dialogue:health'))
            dialogue = self.post_message()
        self.assertEqual(health.status_code, 200)
        self.assert_error(dialogue, 503, 'ai_unavailable')
        constructor.assert_not_called()
