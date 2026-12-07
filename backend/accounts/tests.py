import os
import re
import sys
from datetime import datetime, timedelta, timezone
from unittest import skipUnless
from unittest.mock import patch
from urllib.parse import urlencode
from uuid import UUID, uuid4

import anthropic
import httpx2
from cryptography.fernet import Fernet, InvalidToken

from bson import ObjectId
from django.conf import settings
from django.contrib.staticfiles import finders
from django.contrib.auth.hashers import check_password, make_password
from django.contrib.auth.tokens import default_token_generator
from django.core import mail
from django.core.exceptions import ImproperlyConfigured
from django.contrib.auth.models import User
from django.core.cache import cache
from django.db import DatabaseError, IntegrityError
from django.test import Client, RequestFactory, SimpleTestCase, TransactionTestCase, override_settings
from django.template.loader import render_to_string
from django.urls import reverse
from django.utils import timezone as django_timezone
from django.utils.encoding import force_bytes
from django.utils.http import urlsafe_base64_encode
from django.views.debug import ExceptionReporter
from rest_framework.exceptions import AuthenticationFailed

from dialogue.models import DialogueExchange

from . import api_keys, views
from .checks import check_api_key_encryption
from .backends import UsernameOrEmailBackend
from .forms import API_KEY_MAX_LENGTH, LoginForm, SignupForm
from .game_authentication import GameBearerAuthentication, secret_digest
from .game_auth_views import _code_digest
from .models import AnthropicKey, GameLink, GameToken

RUN_MONGODB_TESTS = os.environ.get('RUN_MONGODB_TESTS') == '1'

# Rate-limit counts live in the cache, so each test gets its own empty one.
TEST_CACHES = {'default': {'BACKEND': 'django.core.cache.backends.locmem.LocMemCache',
                           'LOCATION': 'accounts-tests'}}


# Passwords for error-report tests. They're kept here, away from the test code,
# because Django's report quotes the source lines around each frame.
SIGNUP_PASSWORD_1 = 'first-secret-42'
SIGNUP_PASSWORD_2 = 'second-secret-42'


def signup_data(**overrides):
    data = {
        'username': 'detective',
        'email': 'detective@example.com',
        'password1': 'blackwood-manor-42',
        'password2': 'blackwood-manor-42',
    }
    data.update(overrides)
    return data


def patch_lookups(found=False):
    # Uniqueness checks for username and email all end in QuerySet.exists().
    # Patching it keeps the form from querying the database.
    return patch('django.db.models.query.QuerySet.exists', return_value=found)


class AccountPageTests(SimpleTestCase):
    # SimpleTestCase blocks database access, so these pages must render without it.
    pages = {
        'login': ('/accounts/login/', 'accounts/login.html'),
        'signup': ('/accounts/signup/', 'accounts/signup.html'),
        'logout': ('/accounts/logout/', 'accounts/logout.html'),
        'password_reset': ('/accounts/password-reset/', 'accounts/password_reset.html'),
    }

    def test_urls_resolve_to_expected_paths(self):
        for name, (path, _template) in self.pages.items():
            with self.subTest(name=name):
                self.assertEqual(reverse(f'accounts:{name}'), path)

    def test_each_page_loads(self):
        for name, (path, template) in self.pages.items():
            with self.subTest(name=name):
                response = self.client.get(path)

                self.assertEqual(response.status_code, 200)
                self.assertTemplateUsed(response, template)
                self.assertTemplateUsed(response, 'accounts/base.html')

    def test_account_page_url(self):
        self.assertEqual(reverse('accounts:home'), '/accounts/')

    def test_root_redirects_signed_out_visitors_to_login(self):
        response = self.client.get('/', follow=True)

        self.assertEqual(response.redirect_chain, [
            ('/accounts/', 302),
            ('/accounts/login/?next=/accounts/', 302),
        ])
        self.assertEqual(response.status_code, 200)
        self.assertTemplateUsed(response, 'accounts/login.html')

    @patch('accounts.views.get_saved_key', return_value=None)
    def test_root_redirects_signed_in_visitors_to_account_page(self, get_saved_key):
        with signed_in_as(make_user()):
            response = self.client.get('/', follow=True)

        self.assertEqual(response.redirect_chain, [('/accounts/', 302)])
        self.assertEqual(response.status_code, 200)
        self.assertTemplateUsed(response, 'accounts/home.html')

    def test_account_page_needs_login(self):
        response = self.client.get('/accounts/')

        self.assertRedirects(response, '/accounts/login/?next=/accounts/', fetch_redirect_response=False)


@override_settings(CACHES=TEST_CACHES)
class SignupTests(SimpleTestCase):
    url = '/accounts/signup/'

    def setUp(self):
        cache.clear()

    def test_form_has_expected_fields(self):
        response = self.client.get(self.url)

        form = response.context['form']
        self.assertIsInstance(form, SignupForm)
        self.assertEqual(list(form.fields), ['username', 'email', 'password1', 'password2'])
        self.assertTrue(form.fields['email'].required)
        self.assertContains(response, 'csrfmiddlewaretoken')

    @patch('accounts.views.login')
    @patch.object(SignupForm, 'save')
    def test_mismatched_passwords_show_error(self, save, login):
        with patch_lookups():
            response = self.client.post(self.url, signup_data(password2='something-else-42'))

        self.assertEqual(response.status_code, 200)
        self.assertIn('password2', response.context['form'].errors)
        save.assert_not_called()
        login.assert_not_called()

    @patch('accounts.views.login')
    @patch.object(SignupForm, 'save')
    def test_missing_email_shows_error(self, save, login):
        with patch_lookups():
            response = self.client.post(self.url, signup_data(email=''))

        self.assertEqual(response.status_code, 200)
        self.assertIn('email', response.context['form'].errors)
        save.assert_not_called()

    @patch('accounts.views.login')
    @patch.object(SignupForm, 'save')
    def test_existing_email_is_rejected(self, save, login):
        with patch_lookups(found=True):
            response = self.client.post(self.url, signup_data())

        self.assertEqual(response.status_code, 200)
        self.assertContains(response, 'An account with this email already exists.')
        save.assert_not_called()

    @patch('accounts.views.login')
    @patch.object(SignupForm, 'save')
    def test_valid_signup_logs_in_and_redirects(self, save, login):
        user = User(username='detective')
        save.return_value = user

        with patch_lookups():
            response = self.client.post(self.url, signup_data())

        self.assertRedirects(response, '/accounts/', fetch_redirect_response=False)
        save.assert_called_once()
        login.assert_called_once()
        self.assertIs(login.call_args.args[1], user)

    @patch('accounts.views.login')
    @patch.object(SignupForm, 'save')
    def test_twenty_first_signup_in_an_hour_is_limited(self, save, login):
        bad = signup_data(password2='something-else-42')
        with patch_lookups():
            for attempt in range(20):
                with self.subTest(attempt=attempt):
                    self.assertEqual(self.client.post(self.url, bad).status_code, 200)

            response = self.client.post(self.url, signup_data())

        self.assertEqual(response.status_code, 429)
        self.assertContains(response, 'Too many signup attempts.', status_code=429)
        save.assert_not_called()
        login.assert_not_called()
        # Viewing the form is never limited.
        self.assertEqual(self.client.get(self.url).status_code, 200)


PASSWORD = 'blackwood-manor-42'
PASSWORD_HASH = make_password(PASSWORD)


def make_user(username='detective', email='detective@example.com', is_active=True):
    return User(username=username, email=email, password=PASSWORD_HASH, is_active=is_active)


def fake_user_lookups(*users):
    # Stands in for User.objects.filter() with the two lookups the backend makes.
    def filter(**kwargs):
        if 'username' in kwargs:
            return [u for u in users if u.username == kwargs['username']]
        email = kwargs['email__iexact'].lower()
        return [u for u in users if u.email.lower() == email]

    manager = patch('accounts.backends.User.objects')
    return manager, filter


class UsernameOrEmailBackendTests(SimpleTestCase):
    def authenticate(self, users, username, password=PASSWORD):
        manager, filter = fake_user_lookups(*users)
        with manager as objects:
            objects.filter.side_effect = filter
            return UsernameOrEmailBackend().authenticate(None, username=username, password=password)

    def test_username_logs_in(self):
        user = make_user()
        self.assertIs(self.authenticate([user], 'detective'), user)

    def test_email_logs_in_ignoring_case(self):
        user = make_user()
        self.assertIs(self.authenticate([user], ' DETECTIVE@Example.com '), user)

    def test_username_is_tried_before_email(self):
        by_email = make_user(username='someone', email='a@b.com')
        by_name = make_user(username='a@b.com', email='other@example.com')
        self.assertIs(self.authenticate([by_email, by_name], 'a@b.com'), by_name)

    def test_wrong_password_fails(self):
        self.assertIsNone(self.authenticate([make_user()], 'detective', 'wrong-password'))

    def test_inactive_user_fails(self):
        self.assertIsNone(self.authenticate([make_user(is_active=False)], 'detective'))

    def test_email_shared_by_two_accounts_fails(self):
        users = [make_user(username='one'), make_user(username='two')]
        self.assertIsNone(self.authenticate(users, 'detective@example.com'))

    def test_unknown_account_fails_but_still_hashes(self):
        with patch.object(User, 'set_password') as set_password:
            self.assertIsNone(self.authenticate([], 'nobody'))
        set_password.assert_called_once_with(PASSWORD)

    def test_missing_credentials_fail(self):
        self.assertIsNone(UsernameOrEmailBackend().authenticate(None, username=None, password=PASSWORD))
        self.assertIsNone(UsernameOrEmailBackend().authenticate(None, username='detective', password=None))


@override_settings(CACHES=TEST_CACHES)
@patch('django.contrib.auth.views.auth_login')
@patch('django.contrib.auth.forms.authenticate', return_value=None)
class LoginTests(SimpleTestCase):
    url = '/accounts/login/'

    def setUp(self):
        cache.clear()

    def post(self, username='detective', password=PASSWORD, url=None, **extra):
        return self.client.post(url or self.url, {'username': username, 'password': password, **extra})

    def test_form_asks_for_username_or_email(self, authenticate, auth_login):
        response = self.client.get(self.url)

        self.assertContains(response, 'Username or email')
        self.assertContains(response, 'csrfmiddlewaretoken')

    def test_bad_credentials_show_generic_error(self, authenticate, auth_login):
        response = self.post(password='wrong-password')

        self.assertEqual(response.status_code, 200)
        self.assertContains(response, 'Please enter a correct username and password.')
        auth_login.assert_not_called()

    def test_good_credentials_log_in_and_redirect(self, authenticate, auth_login):
        user = make_user()
        authenticate.return_value = user

        response = self.post()

        self.assertRedirects(response, '/accounts/', fetch_redirect_response=False)
        self.assertIs(auth_login.call_args.args[1], user)

    def test_safe_next_is_followed(self, authenticate, auth_login):
        authenticate.return_value = make_user()

        response = self.post(url=self.url + '?next=/accounts/signup/')

        self.assertRedirects(response, '/accounts/signup/', fetch_redirect_response=False)

    def test_next_to_another_site_is_ignored(self, authenticate, auth_login):
        authenticate.return_value = make_user()

        response = self.post(url=self.url + '?next=https://evil.example/')

        self.assertRedirects(response, '/accounts/', fetch_redirect_response=False)

    def test_sixth_try_for_one_account_is_limited(self, authenticate, auth_login):
        for attempt in range(5):
            with self.subTest(attempt=attempt):
                self.assertEqual(self.post(password='wrong-password').status_code, 200)

        # Case and spaces don't start a new count.
        response = self.post(username=' Detective ')

        self.assertContains(response, 'Too many login attempts.', status_code=429)
        self.assertEqual(authenticate.call_count, 5)
        auth_login.assert_not_called()
        # Other accounts and viewing the form are unaffected.
        self.assertEqual(self.post(username='inspector').status_code, 200)
        self.assertEqual(self.client.get(self.url).status_code, 200)

    def test_thirty_first_try_from_one_ip_is_limited(self, authenticate, auth_login):
        for attempt in range(30):
            with self.subTest(attempt=attempt):
                self.assertEqual(self.post(username=f'player{attempt}').status_code, 200)

        response = self.post(username='someone-new')

        self.assertContains(response, 'Too many login attempts.', status_code=429)
        self.assertEqual(authenticate.call_count, 30)


@override_settings(CACHES=TEST_CACHES)
class GameLinkTests(SimpleTestCase):
    link_id = UUID('3a63cdda-df4a-4776-99d9-db621f16478d')
    code = '01234567'
    poll_secret = 'p' * 43

    def setUp(self):
        cache.clear()
        self.user = User(id=ObjectId(), username='detective')
        self.approve_url = reverse('accounts:game_link_approve', args=[self.link_id])
        self.poll_url = reverse('accounts:game_link_poll', args=[self.link_id])
        self.link = GameLink(
            id=ObjectId(), public_id=self.link_id, code_digest=_code_digest(self.link_id, self.code),
            expires_at=django_timezone.now() + timedelta(minutes=5),
        )

    @patch.object(GameLink.objects, 'create')
    def test_start_returns_code_and_paths_and_only_stores_digests(self, create):
        response = Client(enforce_csrf_checks=True).post(reverse('accounts:game_link_start'))
        self.assertEqual(response.status_code, 201)
        data = response.json()
        code = data['confirmation_code']
        self.assertRegex(code, r'^[0-9]{8}$')
        link_id = create.call_args.kwargs['public_id']
        self.assertEqual(data['approval_path'], reverse('accounts:game_link_approve', args=[link_id]))
        self.assertEqual(data['poll_path'], reverse('accounts:game_link_poll', args=[link_id]))
        self.assertEqual(create.call_args.kwargs['code_digest'], _code_digest(link_id, code))
        self.assertEqual(create.call_args.kwargs['poll_secret_digest'], secret_digest(data['poll_secret']))
        self.assertIn('no-store', response['Cache-Control'])

    def test_login_and_signup_carry_the_approval_path(self):
        query = urlencode({'next': self.approve_url})
        login_url = reverse('accounts:login')
        signup_url = reverse('accounts:signup')
        self.assertRedirects(self.client.get(self.approve_url), f'{login_url}?next={self.approve_url}',
                             fetch_redirect_response=False)
        self.assertContains(self.client.get(f'{login_url}?{query}'), f'href="{signup_url}?{query}"')
        self.assertContains(self.client.get(f'{signup_url}?{query}'), f'href="{login_url}?{query}"')

        with patch_lookups(), patch.object(SignupForm, 'save', return_value=self.user), \
                patch('accounts.views.login'):
            signup = self.client.post(signup_url, signup_data(next=self.approve_url))
        self.assertRedirects(signup, self.approve_url, fetch_redirect_response=False)

        with patch('django.contrib.auth.forms.authenticate', return_value=self.user), \
                patch('django.contrib.auth.views.auth_login'):
            login = self.client.post(login_url, {'username': self.user.username,
                                                  'password': PASSWORD, 'next': self.approve_url})
        self.assertRedirects(login, self.approve_url, fetch_redirect_response=False)

    def test_signup_rejects_external_return_destination(self):
        with patch_lookups(), patch.object(SignupForm, 'save', return_value=self.user), \
                patch('accounts.views.login'):
            response = self.client.post(reverse('accounts:signup'), signup_data(next='//elsewhere.test'))
        self.assertRedirects(response, reverse('accounts:home'), fetch_redirect_response=False)

    @patch.object(GameLink.objects, 'filter')
    def test_approval_hides_code_and_requires_it_to_match(self, filter_links):
        current = filter_links.return_value.filter.return_value
        current.first.return_value = self.link
        current.update.return_value = 1
        with patch('django.contrib.auth.get_user', return_value=self.user), \
                patch('accounts.views.get_saved_key', return_value=None):
            page = self.client.get(self.approve_url)
            mismatch = self.client.post(self.approve_url, {'confirmation_code': '76543210'})
            self.assertEqual(mismatch.status_code, 400)
            self.assertEqual(list(current.update.call_args.kwargs), ['failed_attempts'])
            matched = self.client.post(self.approve_url, {'confirmation_code': self.code})
            account = self.client.get(reverse('accounts:home'))

        self.assertNotContains(page, self.code)
        self.assertContains(page, '<section class="panel game-link">')
        self.assertContains(page, 'pattern="[0-9]{8}"')
        self.assertContains(page, 'csrfmiddlewaretoken')
        self.assertContains(mismatch, 'aria-invalid="true"', status_code=400)
        self.assertContains(mismatch, 'The code did not match.', status_code=400)
        self.assertNotContains(mismatch, '76543210', status_code=400)
        self.assertRedirects(matched, reverse('accounts:home'), fetch_redirect_response=False)
        self.assertContains(account, 'Game approved.')
        self.assertContains(account, 'Save key')
        self.assertNotContains(account, 'name="confirmation_code"')
        current.update.assert_called_with(user_id=self.user.pk)

    @patch.object(GameLink.objects, 'filter')
    def test_unavailable_link_explains_how_to_get_a_new_code(self, filter_links):
        filter_links.return_value.filter.return_value.first.return_value = None
        with patch('django.contrib.auth.get_user', return_value=self.user):
            response = self.client.get(self.approve_url)

        self.assertContains(response, '<h1>Link unavailable</h1>', status_code=410, html=True)
        self.assertContains(response, 'select Connect Account for a new code.', status_code=410)
        self.assertNotContains(response, 'name="confirmation_code"', status_code=410)

    def test_approval_post_requires_csrf(self):
        with patch('django.contrib.auth.get_user', return_value=self.user):
            response = Client(enforce_csrf_checks=True).post(self.approve_url, {'confirmation_code': self.code})
        self.assertEqual(response.status_code, 403)

    @patch.object(GameToken.objects, 'get_or_create', side_effect=[(None, True), (None, False)])
    @patch.object(GameLink.objects, 'filter')
    def test_poll_only_issues_once_after_approval(self, filter_links, issue):
        filter_links.return_value.first.return_value = self.link
        client = Client(enforce_csrf_checks=True)
        payload = {'poll_secret': self.poll_secret}
        pending = client.post(self.poll_url, payload, content_type='application/json')
        self.assertEqual(pending.status_code, 202)
        issue.assert_not_called()

        self.link.user_id = self.user.pk
        approved = client.post(self.poll_url, payload, content_type='application/json')
        self.assertEqual(approved.status_code, 200)
        self.assertEqual(issue.call_args.kwargs['defaults']['user_id'], self.user.pk)
        self.assertEqual(issue.call_args.kwargs['defaults']['token_digest'],
                         secret_digest(approved.json()['access_token']))
        self.assertEqual(approved.json()['account_id'], str(self.user.pk))
        filter_links.assert_called_with(public_id=self.link_id, poll_secret_digest=secret_digest(self.poll_secret))
        self.assertEqual(client.post(self.poll_url, payload, content_type='application/json').status_code, 409)

    @patch.object(GameToken.objects, 'get_or_create')
    @patch.object(GameLink.objects, 'filter')
    def test_poll_rejects_expired_locked_and_unknown_links(self, filter_links, issue):
        self.link.user_id = self.user.pk
        expired_link = GameLink(expires_at=django_timezone.now() - timedelta(seconds=1))
        self.link.failed_attempts = 5
        filter_links.return_value.first.side_effect = [expired_link, self.link, None]
        for _ in range(3):
            response = self.client.post(self.poll_url, {'poll_secret': self.poll_secret},
                                        content_type='application/json')
            self.assertEqual(response.status_code, 410)
        issue.assert_not_called()

    @patch.object(GameToken.objects, 'filter')
    def test_token_authentication_checks_expiry_revocation_and_active_user(self, filter_tokens):
        raw_token = 't' * 43
        token = GameToken(user=self.user)
        filter_tokens.return_value.first.return_value = token
        request = RequestFactory().get('/', HTTP_AUTHORIZATION=f'Bearer {raw_token}')
        self.assertEqual(GameBearerAuthentication().authenticate(request), (self.user, token))
        self.assertEqual(filter_tokens.call_args.kwargs['token_digest'], secret_digest(raw_token))
        self.assertIsNotNone(filter_tokens.call_args.kwargs['expires_at__gt'])
        self.assertTrue(filter_tokens.call_args.kwargs['revoked_at__isnull'])

        self.user.is_active = False
        with self.assertRaises(AuthenticationFailed):
            GameBearerAuthentication().authenticate(request)
        filter_tokens.return_value.first.return_value = None
        with self.assertRaises(AuthenticationFailed):
            GameBearerAuthentication().authenticate(request)


@override_settings(CACHES=TEST_CACHES)
@patch('django.contrib.auth.views.auth_login')
@patch('django.contrib.auth.forms.authenticate', return_value=None)
class AdminLoginLimitTests(SimpleTestCase):
    url = '/admin/login/'

    def setUp(self):
        cache.clear()

    def post(self, url, username='detective'):
        return self.client.post(url, {'username': username, 'password': 'wrong-password'})

    def test_admin_login_uses_the_rate_limited_view(self, authenticate, auth_login):
        self.assertEqual(reverse('admin:login'), self.url)
        self.assertEqual(self.client.get(self.url).status_code, 200)

    def test_sixth_admin_try_for_one_account_is_limited(self, authenticate, auth_login):
        for attempt in range(5):
            with self.subTest(attempt=attempt):
                self.assertEqual(self.post(self.url).status_code, 200)

        response = self.post(self.url)

        self.assertEqual(response.status_code, 429)
        self.assertEqual(authenticate.call_count, 5)
        auth_login.assert_not_called()

    def test_account_and_admin_logins_share_one_count(self, authenticate, auth_login):
        for attempt in range(5):
            with self.subTest(attempt=attempt):
                self.assertEqual(self.post('/accounts/login/').status_code, 200)

        self.assertEqual(self.post(self.url).status_code, 429)
        self.assertEqual(self.post('/accounts/login/').status_code, 429)
        self.assertEqual(authenticate.call_count, 5)


def signed_in_as(user):
    # AuthenticationMiddleware loads the user through auth.get_user(), so this
    # makes every request in the block signed in without touching the database.
    return patch('django.contrib.auth.get_user', return_value=user)


@patch('django.contrib.auth.views.auth_logout')
class LogoutTests(SimpleTestCase):
    url = '/accounts/logout/'

    def test_get_shows_button_and_does_not_log_out(self, auth_logout):
        with signed_in_as(make_user()):
            response = self.client.get(self.url)

        self.assertContains(response, 'Log out of detective?')
        self.assertContains(response, '<form method="post" action="/accounts/logout/">', count=2)
        auth_logout.assert_not_called()

    def test_get_when_signed_out(self, auth_logout):
        response = self.client.get(self.url)

        self.assertContains(response, 'You are not signed in.')
        auth_logout.assert_not_called()

    def test_post_logs_out_and_goes_to_login_with_message(self, auth_logout):
        with signed_in_as(make_user()):
            response = self.client.post(self.url)

        self.assertRedirects(response, '/accounts/login/', fetch_redirect_response=False)
        auth_logout.assert_called_once()
        self.assertContains(self.client.get('/accounts/login/'), 'You have been logged out.')

    def test_post_when_signed_out_has_no_message(self, auth_logout):
        response = self.client.post(self.url)

        self.assertRedirects(response, '/accounts/login/', fetch_redirect_response=False)
        self.assertNotContains(self.client.get('/accounts/login/'), 'You have been logged out.')

    def test_post_without_csrf_token_is_refused(self, auth_logout):
        client = Client(enforce_csrf_checks=True)
        with signed_in_as(make_user()):
            response = client.post(self.url)

        self.assertEqual(response.status_code, 403)
        auth_logout.assert_not_called()

    def test_other_methods_are_not_allowed(self, auth_logout):
        with signed_in_as(make_user()):
            response = self.client.put(self.url)

        self.assertEqual(response.status_code, 405)
        auth_logout.assert_not_called()


class NavTests(SimpleTestCase):
    def test_signed_out_nav(self):
        response = self.client.get('/accounts/login/')

        self.assertContains(response, '<a class="btn-create" href="/accounts/signup/">Create account</a>')
        self.assertNotContains(response, 'class="userbar"')
        self.assertNotContains(response, 'action="/accounts/logout/"')
        self.assertNotContains(response, 'href="/accounts/delete/"')

    @patch('accounts.views.get_saved_key', return_value=None)
    def test_signed_in_nav(self, get_saved_key):
        with signed_in_as(make_user()):
            response = self.client.get('/accounts/')

        self.assertContains(response, 'Signed in as <b>detective</b>')
        self.assertContains(response, 'href="/accounts/" aria-current="page">Account</a>')
        self.assertContains(response, 'href="/accounts/password/">Change password</a>')
        self.assertContains(response, '<form method="post" action="/accounts/logout/">')
        self.assertContains(response, 'href="/accounts/delete/">Delete account</a>')
        self.assertNotContains(response, 'href="/accounts/signup/"')
        self.assertNotContains(response, 'href="/accounts/login/"')



REPO_URL = 'https://github.com/ethanmiku/CSC325_CAPSTONE'


class ThemeTests(SimpleTestCase):
    signed_out_pages = ['/accounts/login/', '/accounts/signup/', '/accounts/logout/',
                        '/accounts/password-reset/', '/accounts/password-reset/sent/']
    signed_in_pages = ['/accounts/', '/accounts/password/']

    def assert_themed(self, response):
        self.assertContains(response, '<link rel="stylesheet" href="/static/accounts/blackwood.css">')
        self.assertContains(
            response, '<header class="brand"><div class="title"><a href="/accounts/">Blackwood Manor</a></div></header>',
            html=True,
        )
        self.assertContains(
            response, '<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">'
        )
        self.assertContains(response, '<link rel="icon" type="image/png" href="/static/accounts/favicon.png">')
        self.assertContains(response, '<meta name="theme-color" content="#241717">')
        self.assertContains(response, f'<a class="repo-link" href="{REPO_URL}"')
        self.assertRegex(response.content.decode(), r'</main>\s*<footer>\s*<a class="repo-link"')

    def test_signed_out_pages_use_the_theme_without_a_user_bar(self):
        for url in self.signed_out_pages:
            with self.subTest(url=url):
                response = self.client.get(url)

                self.assert_themed(response)
                self.assertNotContains(response, 'class="userbar"')

    @patch('accounts.views.get_saved_key', return_value=None)
    def test_signed_in_pages_use_the_theme_with_a_user_bar(self, get_saved_key):
        with signed_in_as(make_user()):
            for url in self.signed_in_pages:
                with self.subTest(url=url):
                    response = self.client.get(url)

                    self.assert_themed(response)
                    self.assertContains(response, 'class="userbar"')
                    self.assertContains(response, '<details class="burger">')

    def test_login_page_leaves_out_the_user_bar_when_signed_in(self):
        # LoginView redirects signed-in users, so render the template directly.
        request = RequestFactory().get('/accounts/login/')
        request.user = make_user()

        html = render_to_string('accounts/login.html', {'form': LoginForm(request)}, request=request)

        self.assertNotIn('class="userbar"', html)
        self.assertIn('blackwood.css', html)

    def test_labels_have_no_colon(self):
        pages = {'/accounts/login/': 'Username or email', '/accounts/signup/': 'Email',
                 '/accounts/password-reset/': 'Email'}
        for url, label in pages.items():
            with self.subTest(url=url):
                self.assertContains(self.client.get(url), f'>{label}</label>')
        with signed_in_as(make_user()):
            self.assertContains(self.client.get('/accounts/password/'), '>Old password</label>')

    def test_theme_files_are_found(self):
        for path in ['accounts/blackwood.css', 'accounts/mansion-blurred.png', 'accounts/favicon.png',
                     'accounts/fonts/Jacquard24-Regular.ttf']:
            with self.subTest(path=path):
                self.assertIsNotNone(finders.find(path))


class ModelDisplayNameTests(SimpleTestCase):
    def test_names(self):
        cases = {
            'claude-haiku-5-5': 'Claude Haiku 5.5',
            'claude-haiku-4-5-20251001': 'Claude Haiku 4.5',
            'claude-opus-4': 'Claude Opus 4',
            ' claude-sonnet-5-5 ': 'Claude Sonnet 5.5',
            'claude-3-5-haiku-20241022': 'claude-3-5-haiku-20241022',
            'test-model': 'test-model',
            '': None,
            None: None,
        }
        for model_id, expected in cases.items():
            with self.subTest(model_id=model_id):
                self.assertEqual(views.model_display_name(model_id), expected)

    @patch('accounts.views.get_saved_key', return_value=None)
    def test_account_page_names_the_model(self, get_saved_key):
        with override_settings(ANTHROPIC_MODEL='claude-haiku-5-5'), signed_in_as(make_user()):
            response = self.client.get('/accounts/')

        self.assertContains(response, '(currently Claude Haiku 5.5)')

    @patch('accounts.views.get_saved_key', return_value=None)
    def test_account_page_leaves_out_an_unset_model(self, get_saved_key):
        with override_settings(ANTHROPIC_MODEL=''), signed_in_as(make_user()):
            response = self.client.get('/accounts/')

        self.assertContains(response, 'with strict guardrails.')
        self.assertNotContains(response, 'currently')

RESET_LINK = re.compile(r'https?://[^/\s]+(/accounts/password-reset/(?P<uid>[^/\s]+)/(?P<token>[^/\s]+)/)')


def user_with_pk():
    user = make_user()
    user.pk = ObjectId('6b0e00000000000000000001')
    return user


@override_settings(CACHES=TEST_CACHES)
class PasswordResetRequestTests(SimpleTestCase):
    url = '/accounts/password-reset/'

    def setUp(self):
        cache.clear()
        mail.outbox = []

    def request_reset(self, email='detective@example.com', users=()):
        with patch('django.contrib.auth.forms.PasswordResetForm.get_users', return_value=list(users)):
            return self.client.post(self.url, {'email': email})

    def test_known_email_gets_a_working_link(self):
        user = user_with_pk()

        response = self.request_reset(users=[user])

        self.assertRedirects(response, '/accounts/password-reset/sent/', fetch_redirect_response=False)
        self.assertEqual(len(mail.outbox), 1)
        message = mail.outbox[0]
        self.assertEqual(message.to, ['detective@example.com'])
        self.assertEqual(message.subject, 'Reset your Blackwood Manor password')
        self.assertIn('"detective"', message.body)
        link = RESET_LINK.search(message.body)
        self.assertIsNotNone(link)
        self.assertEqual(link.group(1), reverse('accounts:password_reset_confirm', kwargs={
            'uidb64': link['uid'], 'token': link['token']}))
        self.assertTrue(default_token_generator.check_token(user, link['token']))

    def test_unknown_email_looks_the_same_but_sends_nothing(self):
        response = self.request_reset(email='nobody@example.com')

        self.assertRedirects(response, '/accounts/password-reset/sent/', fetch_redirect_response=False)
        self.assertEqual(mail.outbox, [])

    def test_sent_page_does_not_say_whether_the_account_exists(self):
        response = self.client.get('/accounts/password-reset/sent/')

        self.assertContains(response, 'If an account uses that email')

    def test_fourth_request_for_one_email_is_limited(self):
        user = user_with_pk()
        for attempt in range(3):
            with self.subTest(attempt=attempt):
                self.assertEqual(self.request_reset(users=[user]).status_code, 302)

        response = self.request_reset(email=' Detective@Example.com ', users=[user])

        self.assertContains(response, 'Too many reset requests.', status_code=429)
        self.assertEqual(len(mail.outbox), 3)
        self.assertEqual(self.client.get(self.url).status_code, 200)

    def test_eleventh_request_from_one_ip_is_limited(self):
        for attempt in range(10):
            with self.subTest(attempt=attempt):
                self.assertEqual(self.request_reset(email=f'player{attempt}@example.com').status_code, 302)

        response = self.request_reset(email='someone-new@example.com')

        self.assertContains(response, 'Too many reset requests.', status_code=429)

    def test_links_last_one_hour(self):
        self.assertEqual(settings.PASSWORD_RESET_TIMEOUT, 60 * 60)

    def test_login_page_links_here(self):
        self.assertContains(self.client.get('/accounts/login/'),
                            '<a href="/accounts/password-reset/">Forgot your password?</a>')


# The confirm view keeps the token in the session; signed-cookie sessions keep
# that out of the database.
@override_settings(SESSION_ENGINE='django.contrib.sessions.backends.signed_cookies')
class PasswordResetConfirmTests(SimpleTestCase):
    def test_bad_link_shows_invalid_page(self):
        response = self.client.get('/accounts/password-reset/bad/bad-token/')

        self.assertContains(response, 'This reset link is invalid, has expired or was already used.')
        self.assertContains(response, '<a href="/accounts/password-reset/">Request a new link</a>')

    @patch.object(User, 'save')
    def test_good_link_sets_new_password_and_goes_to_login(self, save):
        user = user_with_pk()
        token = default_token_generator.make_token(user)
        uid = urlsafe_base64_encode(force_bytes(user.pk))
        link = f'/accounts/password-reset/{uid}/{token}/'
        form_url = f'/accounts/password-reset/{uid}/set-password/'

        with patch('django.contrib.auth.views.PasswordResetConfirmView.get_user', return_value=user):
            # The token moves from the URL into the session.
            self.assertRedirects(self.client.get(link), form_url, fetch_redirect_response=False)
            self.assertContains(self.client.get(form_url), 'new_password2')

            mismatch = self.client.post(form_url, {
                'new_password1': 'a-new-manor-key-77', 'new_password2': 'something-else-77'})
            self.assertEqual(mismatch.status_code, 200)
            self.assertIn('new_password2', mismatch.context['form'].errors)
            save.assert_not_called()

            response = self.client.post(form_url, {
                'new_password1': 'a-new-manor-key-77', 'new_password2': 'a-new-manor-key-77'})

        self.assertRedirects(response, '/accounts/login/', fetch_redirect_response=False)
        save.assert_called_once()
        self.assertTrue(user.check_password('a-new-manor-key-77'))
        self.assertContains(self.client.get('/accounts/login/'),
                            'Your password has been reset. Log in with your new password.')


API_KEY = 'sk-ant-api03-blackwood-test-key-abcd'
MODELS_PAGE = {
    'data': [{'id': 'claude-test', 'type': 'model', 'display_name': 'Claude Test',
              'created_at': '2026-01-01T00:00:00Z'}],
    'has_more': False, 'first_id': 'claude-test', 'last_id': 'claude-test',
}


def anthropic_responding(respond):
    # The real SDK, sending its requests to `respond` instead of the network.
    real_constructor = anthropic.Anthropic
    transport = httpx2.MockTransport(respond)
    return patch('accounts.api_keys.anthropic.Anthropic', side_effect=lambda **kwargs:
                 real_constructor(http_client=httpx2.Client(transport=transport), **kwargs))


class ApiKeyStorageTests(SimpleTestCase):
    def test_encrypt_round_trips_and_hides_the_key(self):
        token = api_keys.encrypt(API_KEY)

        self.assertNotIn('sk-ant', token)
        self.assertNotIn('abcd', token)
        self.assertEqual(api_keys.decrypt(token), API_KEY)

    def test_model_returns_the_decrypted_key(self):
        saved = AnthropicKey(encrypted_key=api_keys.encrypt(API_KEY), last_four='abcd')

        self.assertEqual(saved.get_api_key(), API_KEY)

    def test_tampered_or_foreign_ciphertext_does_not_decrypt(self):
        token = api_keys.encrypt(API_KEY)
        tampered = token[:-6] + ('A' if token[-6] != 'A' else 'B') + token[-5:]
        other_server = Fernet(Fernet.generate_key()).encrypt(API_KEY.encode()).decode()

        for name, value in (('tampered', tampered), ('other server key', other_server)):
            with self.subTest(name), self.assertRaises(InvalidToken):
                api_keys.decrypt(value)

    @override_settings(API_KEY_ENCRYPTION_KEY='')
    def test_missing_encryption_key_is_a_clear_error(self):
        with self.assertRaisesMessage(ImproperlyConfigured, 'API_KEY_ENCRYPTION_KEY is not set'):
            api_keys.encrypt(API_KEY)

    @override_settings(API_KEY_ENCRYPTION_KEY='not-a-fernet-key')
    def test_malformed_encryption_key_is_a_clear_error_without_its_value(self):
        with self.assertRaises(ImproperlyConfigured) as raised:
            api_keys.encrypt(API_KEY)

        self.assertIn("isn't a valid Fernet key", str(raised.exception))
        self.assertNotIn('not-a-fernet-key', str(raised.exception))
        self.assertTrue(raised.exception.__suppress_context__)

    def test_startup_check(self):
        self.assertEqual(check_api_key_encryption(), [])
        for value, expected in (('', 'accounts.W001'), ('not-a-fernet-key', 'accounts.E001')):
            with self.subTest(value=value), override_settings(API_KEY_ENCRYPTION_KEY=value):
                self.assertEqual([message.id for message in check_api_key_encryption()], [expected])


class AnthropicKeyCheckTests(SimpleTestCase):
    def test_accepted_key_lists_one_model(self):
        captured = []

        def respond(request):
            captured.append(request)
            return httpx2.Response(200, json=MODELS_PAGE)

        with anthropic_responding(respond):
            api_keys.check_with_anthropic(API_KEY)

        self.assertEqual(len(captured), 1)
        self.assertEqual(captured[0].method, 'GET')
        self.assertEqual(captured[0].url.path, '/v1/models')
        self.assertEqual(captured[0].url.params['limit'], '1')
        self.assertEqual(captured[0].headers['x-api-key'], API_KEY)

    def test_status_codes_map_to_rejected_or_unavailable(self):
        for status, expected in ((401, api_keys.KeyRejected), (403, api_keys.KeyRejected),
                                 (429, api_keys.KeyCheckUnavailable),
                                 (500, api_keys.KeyCheckUnavailable)):
            with self.subTest(status=status), anthropic_responding(
                    lambda request, status=status: httpx2.Response(status, json={
                        'type': 'error', 'error': {'type': 'error', 'message': 'private'}})):
                with self.assertRaises(expected) as raised:
                    api_keys.check_with_anthropic(API_KEY)
                # Nothing from Anthropic's reply or the key is carried along.
                self.assertEqual(str(raised.exception), '')

    def test_network_failure_is_unavailable(self):
        def respond(request):
            raise httpx2.ConnectError('private', request=request)

        with anthropic_responding(respond), self.assertRaises(api_keys.KeyCheckUnavailable):
            api_keys.check_with_anthropic(API_KEY)


def error_report(request, call):
    """Run call(), which must raise, and return Django's HTML and text reports for it."""
    try:
        call()
    except Exception:
        reporter = ExceptionReporter(request, *sys.exc_info())
        return reporter.get_traceback_html() + reporter.get_traceback_text()
    raise AssertionError('call() did not raise')


@override_settings(CACHES=TEST_CACHES)
class ErrorReportTests(SimpleTestCase):
    """Django's error reports (the DEBUG page, admin emails) must not show a player's key.

    Django only hides sensitive values when DEBUG is False, which is the
    setting these tests run with.
    """

    def setUp(self):
        cache.clear()

    @patch('accounts.api_keys.check_with_anthropic')
    def test_failed_save_does_not_show_the_key(self, check):
        request = RequestFactory().post('/accounts/', {'api_key': API_KEY})
        request.user = user_with_pk()

        with patch.object(AnthropicKey, 'objects') as objects:
            objects.update_or_create.side_effect = DatabaseError('database unavailable')
            report = error_report(request, lambda: views.home_view(request))

        self.assertIn('database unavailable', report)
        self.assertIn('api_key', report)
        self.assertNotIn(API_KEY, report)

    def test_unexpected_sdk_failure_does_not_show_the_key(self):
        request = RequestFactory().get('/')

        def check():
            with anthropic_responding(lambda request: httpx2.Response(200, json=MODELS_PAGE)), \
                    patch('anthropic._base_client.SyncAPIClient._process_response',
                          side_effect=RuntimeError('unexpected')):
                api_keys.check_with_anthropic(API_KEY)

        # With DEBUG on, Django shows everything: the key is in the report.
        with override_settings(DEBUG=True):
            self.assertIn(API_KEY, error_report(request, check))
        report = error_report(request, check)

        self.assertIn('unexpected', report)
        self.assertNotIn(API_KEY, report)

    def test_failed_signup_does_not_show_the_passwords(self):
        data = signup_data(password1=SIGNUP_PASSWORD_1, password2=SIGNUP_PASSWORD_2)
        request = RequestFactory().post('/accounts/signup/', data)

        with patch_lookups(), patch('accounts.views.SignupForm.is_valid', return_value=True), \
                patch('accounts.views.SignupForm.save', side_effect=DatabaseError('database unavailable')):
            report = error_report(request, lambda: views.signup_view(request))

        self.assertIn('database unavailable', report)
        self.assertIn('password1', report)
        self.assertNotIn(SIGNUP_PASSWORD_1, report)
        self.assertNotIn(SIGNUP_PASSWORD_2, report)

    def test_failed_rate_limit_check_does_not_show_the_login_password(self):
        request = RequestFactory().post('/accounts/login/', {'username': 'detective', 'password': PASSWORD})

        with patch('django.core.cache.backends.locmem.LocMemCache.add',
                   side_effect=RuntimeError('cache unavailable')):
            report = error_report(request, lambda: views.login_view(request))

        self.assertIn('cache unavailable', report)
        self.assertIn('password', report)
        self.assertNotIn(PASSWORD, report)


@override_settings(CACHES=TEST_CACHES)
@patch('accounts.views.get_saved_key', return_value=None)
class AccountPageViewTests(SimpleTestCase):
    url = '/accounts/'

    def setUp(self):
        cache.clear()
        self.user = user_with_pk()

    def saved_key(self):
        return AnthropicKey(user=self.user, encrypted_key=api_keys.encrypt(API_KEY), last_four='abcd',
                            updated_at=datetime(2026, 12, 1, 15, 0, tzinfo=timezone.utc))

    def test_no_key_saved(self, get_saved_key):
        with signed_in_as(self.user):
            response = self.client.get(self.url)

        self.assertContains(response, 'name="api_key"')
        self.assertContains(response, 'Save key')
        self.assertContains(response, 'href="https://platform.claude.com/dashboard"')
        self.assertNotContains(response, 'Last saved')
        self.assertNotContains(response, 'action="/accounts/api-key/remove/"')

    def test_saved_key_shows_only_last_four(self, get_saved_key):
        get_saved_key.return_value = self.saved_key()

        with signed_in_as(self.user):
            response = self.client.get(self.url)

        self.assertContains(response, 'Last saved: <strong>Dec 1, 2026</strong>')
        self.assertContains(response, 'sk-ant-…abcd')
        self.assertContains(response, 'action="/accounts/api-key/remove/"')
        # Replacing a key means removing it first, so there's no key field.
        self.assertNotContains(response, 'name="api_key"')
        self.assertNotContains(response, API_KEY)
        self.assertNotContains(response, get_saved_key.return_value.encrypted_key)

    @patch('accounts.api_keys.check_with_anthropic')
    def test_key_must_look_like_an_anthropic_key(self, check, get_saved_key):
        with signed_in_as(self.user):
            response = self.client.post(self.url, {'api_key': 'not-a-key'})

        self.assertContains(response, 'Anthropic API keys start with')
        check.assert_not_called()

    @patch('accounts.api_keys.check_with_anthropic')
    def test_oversized_or_malformed_key_is_rejected_before_anthropic(self, check, get_saved_key):
        cases = {
            'too long': (API_KEY + 'x' * API_KEY_MAX_LENGTH, 'at most 512 characters'),
            'space inside': ('sk-ant-abc def', 'spaces or control characters'),
            'tab inside': ('sk-ant-abc\tdef', 'spaces or control characters'),
            'newline inside': ('sk-ant-abc\ndef', 'spaces or control characters'),
            'control character': ('sk-ant-abc\x07def', 'spaces or control characters'),
            'null character': ('sk-ant-abc\x00def', 'Null characters are not allowed'),
        }
        for name, (value, error) in cases.items():
            with self.subTest(name), signed_in_as(self.user), \
                    patch.object(AnthropicKey, 'objects') as objects:
                cache.clear()  # More cases than the 5-an-hour save limit.
                response = self.client.post(self.url, {'api_key': value})

                self.assertContains(response, error)
                objects.update_or_create.assert_not_called()
        check.assert_not_called()

    @patch('accounts.api_keys.check_with_anthropic')
    def test_signed_out_save_goes_to_login_without_checking_or_saving(self, check, get_saved_key):
        with patch.object(AnthropicKey, 'objects') as objects:
            response = self.client.post(self.url, {'api_key': API_KEY})

        self.assertRedirects(response, '/accounts/login/?next=/accounts/', fetch_redirect_response=False)
        check.assert_not_called()
        objects.update_or_create.assert_not_called()

    @patch('accounts.api_keys.check_with_anthropic')
    def test_save_without_csrf_token_is_refused(self, check, get_saved_key):
        client = Client(enforce_csrf_checks=True)
        with signed_in_as(self.user), patch.object(AnthropicKey, 'objects') as objects:
            response = client.post(self.url, {'api_key': API_KEY})

        self.assertEqual(response.status_code, 403)
        check.assert_not_called()
        objects.update_or_create.assert_not_called()

    @patch('accounts.api_keys.check_with_anthropic')
    def test_save_ignores_another_users_id_in_the_form(self, check, get_saved_key):
        other_id = '6b0e00000000000000000002'
        with signed_in_as(self.user), patch.object(AnthropicKey, 'objects') as objects:
            self.client.post(self.url, {'api_key': API_KEY, 'user': other_id, 'user_id': other_id,
                                        'pk': other_id})

        objects.update_or_create.assert_called_once()
        saved_for = objects.update_or_create.call_args.kwargs['user']
        self.assertEqual(saved_for, self.user)
        self.assertEqual(saved_for.pk, self.user.pk)
        self.assertEqual(set(objects.update_or_create.call_args.kwargs), {'user', 'defaults'})
        self.assertEqual(set(objects.update_or_create.call_args.kwargs['defaults']),
                         {'encrypted_key', 'last_four'})

    @patch('accounts.api_keys.check_with_anthropic')
    def test_page_is_never_cached(self, check, get_saved_key):
        with signed_in_as(self.user):
            responses = {
                'GET': self.client.get(self.url),
                'invalid POST': self.client.post(self.url, {'api_key': 'not-a-key'}),
                'password change': self.client.get('/accounts/password/'),
            }
        for name, response in responses.items():
            with self.subTest(name):
                self.assertIn('no-store', response['Cache-Control'])
                self.assertIn('private', response['Cache-Control'])

    @patch('accounts.api_keys.check_with_anthropic')
    def test_longest_allowed_key_is_accepted(self, check, get_saved_key):
        key = API_KEY + 'x' * (API_KEY_MAX_LENGTH - len(API_KEY))

        with signed_in_as(self.user), patch.object(AnthropicKey, 'objects') as objects:
            response = self.client.post(self.url, {'api_key': key})

        self.assertRedirects(response, self.url, fetch_redirect_response=False)
        check.assert_called_once_with(key)
        objects.update_or_create.assert_called_once()

    def test_rejected_or_unchecked_key_is_not_saved(self, get_saved_key):
        for error, text in ((api_keys.KeyRejected, "Anthropic didn&#x27;t accept that key."),
                            (api_keys.KeyCheckUnavailable, 'Couldn&#x27;t reach Anthropic to check the key.')):
            with self.subTest(error=error.__name__), signed_in_as(self.user), \
                    patch('accounts.api_keys.check_with_anthropic', side_effect=error), \
                    patch.object(AnthropicKey, 'objects') as objects:
                response = self.client.post(self.url, {'api_key': API_KEY})

                self.assertContains(response, text)
                self.assertNotContains(response, API_KEY)
                objects.update_or_create.assert_not_called()

    @patch('accounts.api_keys.check_with_anthropic')
    def test_valid_key_is_saved_encrypted(self, check, get_saved_key):
        with signed_in_as(self.user), patch.object(AnthropicKey, 'objects') as objects:
            response = self.client.post(self.url, {'api_key': f'  {API_KEY}  '})

        self.assertRedirects(response, self.url, fetch_redirect_response=False)
        check.assert_called_once_with(API_KEY)
        kwargs = objects.update_or_create.call_args.kwargs
        self.assertEqual(kwargs['user'], self.user)
        self.assertEqual(kwargs['defaults']['last_four'], 'abcd')
        self.assertNotIn(API_KEY, kwargs['defaults']['encrypted_key'])
        self.assertEqual(api_keys.decrypt(kwargs['defaults']['encrypted_key']), API_KEY)
        with signed_in_as(self.user):
            self.assertContains(self.client.get(self.url), 'API key saved.')

    @patch('accounts.api_keys.check_with_anthropic', side_effect=api_keys.KeyRejected)
    def test_sixth_save_in_an_hour_is_limited(self, check, get_saved_key):
        with signed_in_as(self.user):
            for attempt in range(5):
                with self.subTest(attempt=attempt):
                    self.assertEqual(self.client.post(self.url, {'api_key': API_KEY}).status_code, 200)

            response = self.client.post(self.url, {'api_key': API_KEY})

            self.assertContains(response, 'Too many attempts.', status_code=429)
            self.assertEqual(check.call_count, 5)
            self.assertEqual(self.client.get(self.url).status_code, 200)

    @patch('accounts.api_keys.check_with_anthropic')
    def test_missing_or_bad_encryption_key_is_a_form_error(self, check, get_saved_key):
        for value in ('', 'not-a-fernet-key'):
            with self.subTest(value=value), signed_in_as(self.user), \
                    override_settings(API_KEY_ENCRYPTION_KEY=value), \
                    patch.object(AnthropicKey, 'objects') as objects, \
                    self.assertLogs('accounts.views', 'ERROR') as logs:
                response = self.client.post(self.url, {'api_key': API_KEY})

                self.assertContains(response, 'Saving API keys isn&#x27;t set up on this server yet.',
                                    status_code=503)
                self.assertNotContains(response, API_KEY, status_code=503)
                objects.update_or_create.assert_not_called()
                self.assertIn('API_KEY_ENCRYPTION_KEY', logs.output[0])
                self.assertNotIn(API_KEY, logs.output[0])


class ApiKeyRemoveTests(SimpleTestCase):
    url = '/accounts/api-key/remove/'

    def test_post_removes_the_key(self):
        user = user_with_pk()
        with signed_in_as(user), patch.object(AnthropicKey, 'objects') as objects:
            response = self.client.post(self.url)

        self.assertRedirects(response, '/accounts/', fetch_redirect_response=False)
        objects.filter.assert_called_once_with(user=user)
        objects.filter.return_value.delete.assert_called_once()

    def test_remove_ignores_another_users_id_in_the_form(self):
        user = user_with_pk()
        other_id = '6b0e00000000000000000002'
        with signed_in_as(user), patch.object(AnthropicKey, 'objects') as objects:
            self.client.post(self.url, {'user': other_id, 'user_id': other_id, 'pk': other_id})

        objects.filter.assert_called_once_with(user=user)

    def test_get_is_not_allowed(self):
        with signed_in_as(user_with_pk()), patch.object(AnthropicKey, 'objects') as objects:
            response = self.client.get(self.url)

        self.assertEqual(response.status_code, 405)
        objects.filter.assert_not_called()

    def test_post_without_csrf_token_is_refused(self):
        client = Client(enforce_csrf_checks=True)
        with signed_in_as(user_with_pk()), patch.object(AnthropicKey, 'objects') as objects:
            response = client.post(self.url)

        self.assertEqual(response.status_code, 403)
        objects.filter.assert_not_called()

    def test_signed_out_post_goes_to_login(self):
        response = self.client.post(self.url)

        self.assertRedirects(response, '/accounts/login/?next=/accounts/api-key/remove/',
                             fetch_redirect_response=False)


@override_settings(CACHES=TEST_CACHES)
class AccountDeleteTests(SimpleTestCase):
    url = '/accounts/delete/'

    def setUp(self):
        cache.clear()
        self.user = user_with_pk()
        self.delete = self.enterContext(patch.object(self.user, 'delete'))

    def test_requires_login(self):
        for method in (self.client.get, self.client.post):
            with self.subTest(method=method.__name__):
                response = method(self.url)
                self.assertRedirects(response, '/accounts/login/?next=/accounts/delete/',
                                     fetch_redirect_response=False)
        self.delete.assert_not_called()

    def test_get_shows_confirmation_without_deleting(self):
        with signed_in_as(self.user):
            response = self.client.get(self.url)

        self.assertTemplateUsed(response, 'accounts/account_delete.html')
        self.assertContains(response, 'Current password')
        self.assertContains(response, 'csrfmiddlewaretoken')
        self.assertContains(response, '<a href="/accounts/">Cancel</a>')
        self.assertIn('no-store', response.headers['Cache-Control'])
        self.delete.assert_not_called()

    def test_requires_csrf_token(self):
        client = Client(enforce_csrf_checks=True)
        with signed_in_as(self.user):
            response = client.post(self.url, {'password': PASSWORD})

        self.assertEqual(response.status_code, 403)
        self.delete.assert_not_called()

    def test_rejects_missing_or_incorrect_password(self):
        with signed_in_as(self.user):
            for password, error in (('', 'This field is required.'),
                                    ('wrong password', 'Your current password is incorrect.')):
                with self.subTest(error=error):
                    response = self.client.post(self.url, {'password': password})
                    self.assertFormError(response.context['form'], 'password', error)

        self.delete.assert_not_called()

    @patch('accounts.views.logout', wraps=views.logout)
    def test_valid_password_deletes_the_signed_in_user_and_logs_out(self, logout):
        client = Client(enforce_csrf_checks=True)
        with signed_in_as(self.user):
            client.get(self.url)
            response = client.post(self.url, {
                'password': PASSWORD,
                'csrfmiddlewaretoken': client.cookies['csrftoken'].value,
                'user_id': str(ObjectId()),
            })

        self.delete.assert_called_once_with()
        logout.assert_called_once()
        self.assertRedirects(response, reverse('accounts:login'), fetch_redirect_response=False)
        self.assertContains(client.get(reverse('accounts:login')), 'Your account has been deleted.')

    def test_limits_deletion_attempts(self):
        with signed_in_as(self.user):
            for _ in range(5):
                response = self.client.post(self.url, {'password': 'wrong password'})
                self.assertEqual(response.status_code, 200)
            response = self.client.post(self.url, {'password': PASSWORD})

        self.assertContains(response, 'Too many deletion attempts.', status_code=429)
        self.delete.assert_not_called()

    @patch('accounts.views.logout')
    def test_database_failure_keeps_the_session_and_shows_an_error(self, logout):
        self.delete.side_effect = DatabaseError('write failed')
        with signed_in_as(self.user), self.assertLogs('accounts.views', level='ERROR'):
            response = self.client.post(self.url, {'password': PASSWORD})

        self.assertContains(response, 'Account deletion could not be completed.', status_code=503)
        logout.assert_not_called()


class PasswordChangeTests(SimpleTestCase):
    url = '/accounts/password/'

    def test_needs_login(self):
        response = self.client.get(self.url)

        self.assertRedirects(response, '/accounts/login/?next=/accounts/password/',
                             fetch_redirect_response=False)

    def test_form_asks_for_current_and_new_password(self):
        with signed_in_as(make_user()):
            response = self.client.get(self.url)

        form = response.context['form']
        self.assertEqual(list(form.fields), ['old_password', 'new_password1', 'new_password2'])


class PasswordHashingTests(SimpleTestCase):
    def test_new_passwords_use_argon2(self):
        hashed = make_password('blackwood-manor-42')

        self.assertTrue(hashed.startswith('argon2$'))
        self.assertTrue(check_password('blackwood-manor-42', hashed))
        self.assertFalse(check_password('wrong-password', hashed))


@skipUnless(RUN_MONGODB_TESTS, 'Requires a dedicated local MongoDB test server')
@override_settings(CACHES=TEST_CACHES)
class MongoDBSignupTests(TransactionTestCase):
    databases = {'default'} if RUN_MONGODB_TESTS else set()

    def setUp(self):
        cache.clear()

    def test_signup_creates_user_and_logs_in(self):
        response = self.client.post('/accounts/signup/', signup_data())

        self.assertRedirects(response, '/accounts/', fetch_redirect_response=False)
        user = User.objects.get(username='detective')
        self.assertEqual(user.email, 'detective@example.com')
        self.assertTrue(user.password.startswith('argon2$'))
        self.assertTrue(user.check_password('blackwood-manor-42'))
        self.assertEqual(self.client.session['_auth_user_id'], str(user.pk))
        self.assertContains(self.client.get('/accounts/'), 'Signed in as <b>detective</b>')

    def test_same_email_in_different_case_is_rejected(self):
        self.client.post('/accounts/signup/', signup_data())
        self.client.logout()

        response = self.client.post('/accounts/signup/', signup_data(
            username='inspector', email='DETECTIVE@Example.com'))

        self.assertContains(response, 'An account with this email already exists.')
        self.assertEqual(User.objects.count(), 1)

    def test_log_in_with_username_or_email(self):
        self.client.post('/accounts/signup/', signup_data())
        user = User.objects.get(username='detective')

        for identifier in ('detective', 'DETECTIVE@Example.com'):
            with self.subTest(identifier=identifier):
                self.client.logout()
                response = self.client.post('/accounts/login/', {
                    'username': identifier, 'password': 'blackwood-manor-42'})

                self.assertRedirects(response, '/accounts/', fetch_redirect_response=False)
                self.assertEqual(self.client.session['_auth_user_id'], str(user.pk))

        self.client.logout()
        response = self.client.post('/accounts/login/', {
            'username': 'detective', 'password': 'wrong-password'})
        self.assertContains(response, 'Please enter a correct username and password.')
        self.assertNotIn('_auth_user_id', self.client.session)

        user.is_active = False
        user.save()
        response = self.client.post('/accounts/login/', {
            'username': 'detective', 'password': 'blackwood-manor-42'})
        self.assertEqual(response.status_code, 200)
        self.assertNotIn('_auth_user_id', self.client.session)

    def test_logout_needs_post(self):
        self.client.post('/accounts/signup/', signup_data())
        user = User.objects.get(username='detective')

        response = self.client.get('/accounts/logout/')
        self.assertContains(response, 'Log out of detective?')
        self.assertEqual(self.client.session['_auth_user_id'], str(user.pk))

        response = self.client.post('/accounts/logout/')
        self.assertRedirects(response, '/accounts/login/', fetch_redirect_response=False)
        self.assertNotIn('_auth_user_id', self.client.session)
        self.assertContains(self.client.get('/accounts/login/'), 'You have been logged out.')

    def test_password_reset_by_email(self):
        mail.outbox = []
        self.client.post('/accounts/signup/', signup_data())
        self.client.post('/accounts/logout/')

        self.client.post('/accounts/password-reset/', {'email': 'DETECTIVE@example.com'})
        self.assertEqual(len(mail.outbox), 1)
        link = RESET_LINK.search(mail.outbox[0].body).group(1)

        response = self.client.get(link, follow=True)
        form_url = response.redirect_chain[-1][0]
        self.assertContains(response, 'new_password2')
        response = self.client.post(form_url, {
            'new_password1': 'a-new-manor-key-77', 'new_password2': 'a-new-manor-key-77'})
        self.assertRedirects(response, '/accounts/login/', fetch_redirect_response=False)

        response = self.client.post('/accounts/login/', {
            'username': 'detective', 'password': 'blackwood-manor-42'})
        self.assertContains(response, 'Please enter a correct username and password.')
        response = self.client.post('/accounts/login/', {
            'username': 'detective', 'password': 'a-new-manor-key-77'})
        self.assertRedirects(response, '/accounts/', fetch_redirect_response=False)

        self.client.post('/accounts/logout/')
        self.assertContains(self.client.get(link),
                            'This reset link is invalid, has expired or was already used.')

    @patch('accounts.api_keys.check_with_anthropic')
    def test_save_replace_and_remove_api_key(self, check):
        self.client.post('/accounts/signup/', signup_data())
        user = User.objects.get(username='detective')

        self.client.post('/accounts/', {'api_key': API_KEY})
        saved = AnthropicKey.objects.get(user=user)
        self.assertNotIn(API_KEY, saved.encrypted_key)
        self.assertEqual(saved.get_api_key(), API_KEY)
        self.assertEqual(saved.last_four, 'abcd')
        self.assertContains(self.client.get('/accounts/'), 'sk-ant-…abcd')

        self.client.post('/accounts/', {'api_key': 'sk-ant-api03-another-key-wxyz'})
        self.assertEqual(AnthropicKey.objects.filter(user=user).count(), 1)
        self.assertEqual(AnthropicKey.objects.get(user=user).last_four, 'wxyz')

        self.client.post('/accounts/api-key/remove/')
        self.assertFalse(AnthropicKey.objects.filter(user=user).exists())

    def test_database_refuses_a_second_key_record_for_one_user(self):
        self.client.post('/accounts/signup/', signup_data())
        user = User.objects.get(username='detective')
        AnthropicKey.objects.create(user=user, encrypted_key=api_keys.encrypt(API_KEY), last_four='abcd')

        with self.assertRaises(IntegrityError):
            AnthropicKey.objects.create(user=user, encrypted_key=api_keys.encrypt(API_KEY),
                                        last_four='abcd')
        self.assertEqual(AnthropicKey.objects.filter(user=user).count(), 1)

    def test_game_link_persists_approval_and_issues_one_token(self):
        self.client.post(reverse('accounts:signup'), signup_data())
        user = User.objects.get(username='detective')
        response = self.client.post(reverse('accounts:game_link_start'))
        self.assertEqual(response.status_code, 201)
        data = response.json()
        wrong_code = '00000000' if data['confirmation_code'] != '00000000' else '11111111'
        response = self.client.post(data['approval_path'], {'confirmation_code': wrong_code})
        self.assertEqual(response.status_code, 400)
        self.assertIsNone(GameLink.objects.get().user_id)
        self.assertEqual(GameLink.objects.get().failed_attempts, 1)

        response = self.client.post(data['approval_path'], {'confirmation_code': data['confirmation_code']})
        self.assertRedirects(response, reverse('accounts:home'), fetch_redirect_response=False)
        self.assertContains(self.client.get(reverse('accounts:home')), 'Game approved.')
        game = Client()
        poll = {'poll_secret': data['poll_secret']}
        response = game.post(data['poll_path'], poll, content_type='application/json')
        self.assertEqual(response.status_code, 200)
        authorization = f"Bearer {response.json()['access_token']}"
        request = RequestFactory().get('/', HTTP_AUTHORIZATION=authorization)
        authenticated_user, token = GameBearerAuthentication().authenticate(request)
        self.assertEqual(authenticated_user.pk, user.pk)
        self.assertEqual(game.post(data['poll_path'], poll, content_type='application/json').status_code, 409)
        self.assertEqual(GameToken.objects.count(), 1)

        token.revoked_at = django_timezone.now()
        token.save(update_fields=['revoked_at'])
        with self.assertRaises(AuthenticationFailed):
            GameBearerAuthentication().authenticate(request)

    def test_account_deletion_removes_related_data_and_invalidates_access(self):
        self.client.post(reverse('accounts:signup'), signup_data())
        user_id = User.objects.get(username='detective').pk
        AnthropicKey.objects.create(
            user_id=user_id, encrypted_key=api_keys.encrypt(API_KEY), last_four='abcd')
        session_id = uuid4()
        DialogueExchange.objects.create(
            user_id=user_id, game_session_id=session_id, npc_id='arthur',
            player_message='Where were you?', npc_reply='In the study.')
        anonymous_exchange = DialogueExchange.objects.create(
            game_session_id=session_id, npc_id='arthur',
            player_message='What did you see?', npc_reply='Nothing unusual.')

        link = self.client.post(reverse('accounts:game_link_start')).json()
        approval = self.client.post(link['approval_path'], {
            'confirmation_code': link['confirmation_code'],
        })
        self.assertRedirects(approval, reverse('accounts:home'), fetch_redirect_response=False)
        game = Client()
        poll = game.post(link['poll_path'], {'poll_secret': link['poll_secret']},
                         content_type='application/json')
        self.assertEqual(poll.status_code, 200)
        authorization = f"Bearer {poll.json()['access_token']}"

        response = self.client.post(reverse('accounts:account_delete'), {'password': PASSWORD})

        self.assertRedirects(response, reverse('accounts:login'), fetch_redirect_response=False)
        self.assertNotIn('_auth_user_id', self.client.session)
        self.assertContains(self.client.get(reverse('accounts:login')), 'Your account has been deleted.')
        self.assertFalse(User.objects.filter(pk=user_id).exists())
        for model in (AnthropicKey, GameLink, GameToken, DialogueExchange):
            with self.subTest(model=model.__name__):
                self.assertFalse(model.objects.filter(user_id=user_id).exists())
        self.assertTrue(DialogueExchange.objects.filter(pk=anonymous_exchange.pk).exists())

        response = game.post(reverse('dialogue:message'), {}, content_type='application/json',
                             HTTP_AUTHORIZATION=authorization)
        self.assertEqual(response.status_code, 401)
        self.assertEqual(response.json()['error']['code'], 'game_token_invalid')

    def test_change_password_keeps_user_signed_in(self):
        self.client.post('/accounts/signup/', signup_data())

        response = self.client.post('/accounts/password/', {
            'old_password': 'blackwood-manor-42',
            'new_password1': 'a-new-manor-key-77', 'new_password2': 'a-new-manor-key-77'})

        self.assertRedirects(response, '/accounts/', fetch_redirect_response=False)
        self.assertContains(self.client.get('/accounts/'), 'Your password has been changed.')

        self.client.post('/accounts/logout/')
        response = self.client.post('/accounts/login/', {
            'username': 'detective', 'password': 'blackwood-manor-42'})
        self.assertContains(response, 'Please enter a correct username and password.')
        response = self.client.post('/accounts/login/', {
            'username': 'detective', 'password': 'a-new-manor-key-77'})
        self.assertRedirects(response, '/accounts/', fetch_redirect_response=False)
