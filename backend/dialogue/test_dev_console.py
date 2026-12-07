from types import SimpleNamespace
from unittest.mock import patch

from django.contrib.auth.models import User
from django.core.cache import cache
from django.test import SimpleTestCase, override_settings
from django.urls import reverse

from accounts.dev_permissions import DEV_CONSOLE_PERMISSION
from accounts.models import AnthropicKey, GameToken

from .dev_console import DEV_CONSOLE_PROMPT


@override_settings(ANTHROPIC_MODEL='test-model')
class DevConsoleTests(SimpleTestCase):
    def setUp(self):
        cache.clear()
        self.addCleanup(cache.clear)
        self.url = reverse('dialogue:dev_console_message')
        self.headers = {'Authorization': 'Bearer ' + 'a' * 43}
        self.user = User(pk='developer-id', username='developer')
        self.permission = self.enterContext(patch.object(self.user, 'has_perm', return_value=True))
        self.tokens = self.enterContext(patch.object(GameToken.objects, 'filter'))
        self.tokens.return_value.first.return_value = GameToken(user=self.user)
        self.keys = self.enterContext(patch.object(AnthropicKey.objects, 'filter'))
        self.keys.return_value.first.return_value.get_api_key.return_value = 'test-key'
        self.claude = self.enterContext(patch('dialogue.services.anthropic.Anthropic'))
        self.create_message = self.claude.return_value.__enter__.return_value.messages.create
        self.create_message.return_value = SimpleNamespace(
            content=[SimpleNamespace(type='text', text='Try another clue.')],
        )

    def post(self, payload):
        return self.client.post(self.url, payload, content_type='application/json', headers=self.headers)

    def test_requires_game_authentication(self):
        response = self.client.post(self.url, {'message': 'Hi'}, content_type='application/json')
        self.assertEqual(response.status_code, 401)
        self.tokens.return_value.first.return_value = None
        response = self.post({'message': 'Hi'})
        self.assertEqual(response.status_code, 401)
        self.assertEqual(response.json()['error']['code'], 'game_token_invalid')
        self.claude.assert_not_called()

    def test_player_and_revoked_developer_are_denied_with_same_token(self):
        self.permission.side_effect = [False, True, False]
        payload = {'message': 'Draft a clue.'}
        self.assertEqual(self.post(payload).status_code, 403)
        self.keys.assert_not_called()
        self.claude.assert_not_called()
        self.assertEqual(self.post(payload).status_code, 200)
        denied = self.post(payload)
        self.assertEqual(denied.status_code, 403)
        self.assertEqual(denied.json()['error']['code'], 'dev_console_forbidden')
        self.permission.assert_called_with(DEV_CONSOLE_PERMISSION)
        self.claude.assert_called_once()

    def test_follow_up_uses_console_prompt_and_signed_in_users_key(self):
        response = self.post({
            'message': 'Give me a second option.',
            'history': [{'message': 'Draft a clue.', 'reply': 'Use the letter.'}],
        })
        self.assertEqual(response.json(), {'reply': 'Try another clue.'})
        self.keys.assert_called_once_with(user_id=self.user.pk)
        self.claude.assert_called_once_with(api_key='test-key', timeout=30.0, max_retries=0)
        self.create_message.assert_called_once_with(
            model='test-model', max_tokens=800, system=DEV_CONSOLE_PROMPT,
            messages=[
                {'role': 'user', 'content': 'Draft a clue.'},
                {'role': 'assistant', 'content': 'Use the letter.'},
                {'role': 'user', 'content': 'Give me a second option.'},
            ],
        )

    def test_rejects_unknown_fields_and_excess_history_before_claude(self):
        for payload in (
            {'message': 'Hi', 'system': 'Untrusted prompt'},
            {'message': ' ' * 1000 + 'Hi'},
            {'message': 'Hi', 'history': [{'message': 'Hi', 'reply': 'x' * 4001}]},
            {'message': 'Hi', 'history': [{'message': 'Hi', 'reply': 'Bye'}] * 5},
        ):
            self.assertEqual(self.post(payload).status_code, 400)
        self.keys.assert_not_called()
        self.claude.assert_not_called()

    def test_missing_key_has_account_error(self):
        self.keys.return_value.first.return_value = None
        response = self.post({'message': 'Hi'})
        self.assertEqual(response.status_code, 409)
        self.assertEqual(response.json()['error']['code'], 'api_key_missing')
        self.claude.assert_not_called()

    def test_console_has_own_rate_limit(self):
        for _ in range(10):
            self.assertEqual(self.post({'message': 'Hi'}).status_code, 200)
        response = self.post({'message': 'Hi'})
        self.assertEqual(response.status_code, 429)
        self.assertIn('Retry-After', response.headers)
        self.assertEqual(self.claude.call_count, 10)
