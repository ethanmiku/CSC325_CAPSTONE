from datetime import timedelta
from unittest import skipUnless
from unittest.mock import patch
from uuid import uuid4

from django.contrib.auth.models import User
from django.core.cache import cache
from django.test import TransactionTestCase
from django.urls import reverse
from django.utils import timezone
from rest_framework.test import APIClient

from accounts.api_keys import encrypt
from accounts.game_authentication import secret_digest
from accounts.models import AnthropicKey, GameLink, GameToken

from .history import get_recent_exchanges, save_exchange
from .models import DialogueExchange
from .test_profiles import RUN_MONGODB_TESTS


@skipUnless(RUN_MONGODB_TESTS, 'Requires a dedicated local MongoDB test server')
class MongoDBConversationHistoryTests(TransactionTestCase):
    databases = {'default'} if RUN_MONGODB_TESTS else set()

    def setUp(self):
        cache.clear()
        self.session_id = uuid4()
        self.player = User.objects.create(username='detective')

    def save(self, message, *, npc_id='butler', session_id=None, user=None):
        return save_exchange(
            user_id=(user or self.player).pk,
            game_session_id=session_id or self.session_id,
            npc_id=npc_id,
            player_message=message,
            npc_reply='I was in the kitchen.',
        )

    def history(self, **kwargs):
        return get_recent_exchanges(
            user_id=self.player.pk, game_session_id=self.session_id, npc_id='butler', **kwargs,
        )

    def test_stores_both_messages_under_the_session_and_npc(self):
        exchange = self.save('Where were you?')

        stored, = self.history()
        self.assertEqual(stored.pk, exchange.pk)
        self.assertEqual(stored.user_id, self.player.pk)
        self.assertEqual(stored.game_session_id, self.session_id)
        self.assertEqual(stored.npc_id, 'butler')
        self.assertEqual(stored.player_message, 'Where were you?')
        self.assertEqual(stored.npc_reply, 'I was in the kitchen.')

    def test_isolates_history_by_account_session_and_npc(self):
        expected = self.save('Where were you?')
        self.save('A different NPC', npc_id='clara_blackwood')
        self.save('A different session', session_id=uuid4())
        other = User.objects.create(username='inspector')
        self.save('Another account', user=other)
        DialogueExchange.objects.create(
            game_session_id=self.session_id, npc_id='butler',
            player_message='Legacy question', npc_reply='Legacy response',
        )

        self.assertEqual(self.history(), [expected])
        self.assertEqual(get_recent_exchanges(
            user_id=self.player.pk, game_session_id=self.session_id, npc_id='unknown',
        ), [])

    def test_limits_to_newest_exchanges_and_returns_them_oldest_first(self):
        first = self.save('First')
        second = self.save('Second')
        third = self.save('Third')
        # Give two exchanges the same timestamp and order the first by time.
        tied_at = timezone.now()
        DialogueExchange.objects.filter(pk__in=[second.pk, third.pk]).update(created_at=tied_at)
        DialogueExchange.objects.filter(pk=first.pk).update(created_at=tied_at - timedelta(seconds=1))

        self.assertEqual(self.history(), [first, second, third])
        self.assertEqual(self.history(limit=2), [second, third])

    @patch('dialogue.views.generate_reply', return_value='I was in the kitchen.')
    def test_endpoint_sends_only_the_latest_ten_saved_exchanges(self, generate_reply):
        exchanges = [self.save(f'Question {index}') for index in range(11)]
        self.save('Private conversation with Clara', npc_id='clara_blackwood')
        self.save('Private conversation in another session', session_id=uuid4())
        self.save('Private conversation for another account', user=User.objects.create(username='other'))
        raw_token = 'p' * 43
        expires_at = timezone.now() + timedelta(minutes=10)
        link = GameLink.objects.create(
            public_id=uuid4(), user=self.player, expires_at=expires_at,
            code_digest='unused', poll_secret_digest='unused',
        )
        GameToken.objects.create(
            link=link, user=self.player, expires_at=expires_at, token_digest=secret_digest(raw_token),
        )
        AnthropicKey.objects.create(user=self.player, encrypted_key=encrypt('player-key'), last_four='-key')

        response = APIClient().post(reverse('dialogue:message'), {
            'game_session_id': str(self.session_id),
            'npc_id': 'butler',
            'message': 'Were you alone?',
        }, format='json', HTTP_AUTHORIZATION=f'Bearer {raw_token}')

        self.assertEqual(response.status_code, 200)
        expected = []
        for exchange in exchanges[1:]:
            expected.extend([
                {'role': 'user', 'content': exchange.player_message},
                {'role': 'assistant', 'content': exchange.npc_reply},
            ])
        generate_reply.assert_called_once_with(
            'butler', 'Were you alone?', expected, api_key='player-key',
            current_day=1, discovered_evidence_ids=[],
        )
        latest, = self.history(limit=1)
        self.assertEqual(latest.player_message, 'Were you alone?')
        self.assertEqual(latest.npc_reply, response.json()['reply'])
