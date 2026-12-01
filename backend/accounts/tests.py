import os
from unittest import skipUnless
from unittest.mock import patch

from django.contrib.auth.hashers import check_password, make_password
from django.contrib.auth.models import User
from django.core.cache import cache
from django.test import SimpleTestCase, TransactionTestCase, override_settings
from django.urls import reverse

from .forms import SignupForm

RUN_MONGODB_TESTS = os.environ.get('RUN_MONGODB_TESTS') == '1'

# Rate-limit counts live in the cache, so each test gets its own empty one.
TEST_CACHES = {'default': {'BACKEND': 'django.core.cache.backends.locmem.LocMemCache',
                           'LOCATION': 'accounts-tests'}}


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
        'home': ('/accounts/', 'accounts/home.html'),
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

    def test_home_says_signed_out_for_anonymous_user(self):
        response = self.client.get('/accounts/')

        self.assertContains(response, 'You are not signed in.')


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
        self.assertContains(self.client.get('/accounts/'), 'Signed in as detective.')

    def test_same_email_in_different_case_is_rejected(self):
        self.client.post('/accounts/signup/', signup_data())
        self.client.logout()

        response = self.client.post('/accounts/signup/', signup_data(
            username='inspector', email='DETECTIVE@Example.com'))

        self.assertContains(response, 'An account with this email already exists.')
        self.assertEqual(User.objects.count(), 1)
