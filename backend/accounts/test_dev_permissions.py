from unittest.mock import patch

from django.contrib.auth.models import User
from django.test import SimpleTestCase
from django.urls import reverse

from .dev_permissions import DEV_CONSOLE_PERMISSION
from .models import GameToken


class AccountCapabilitiesTests(SimpleTestCase):
    def setUp(self):
        self.url = reverse('account_capabilities')
        self.headers = {'Authorization': 'Bearer ' + 'a' * 43}
        self.user = User(username='tester')
        tokens = self.enterContext(patch.object(GameToken.objects, 'filter'))
        tokens.return_value.first.return_value = GameToken(user=self.user)

    def test_token_required(self):
        response = self.client.get(self.url)
        self.assertEqual(response.status_code, 401)
        self.assertEqual(response.json()['error']['code'], 'game_auth_required')

    def test_capability_follows_current_permission(self):
        with patch.object(self.user, 'has_perm', side_effect=[False, True, False]) as check:
            for allowed in (False, True, False):
                response = self.client.get(self.url, headers=self.headers)
                self.assertEqual(response.status_code, 200)
                self.assertEqual(response.json(), {'dev_console': allowed})
                self.assertIn('no-store', response.headers['Cache-Control'])
        self.assertEqual(check.call_count, 3)
        check.assert_called_with(DEV_CONSOLE_PERMISSION)
