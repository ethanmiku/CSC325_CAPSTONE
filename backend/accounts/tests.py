from django.test import SimpleTestCase
from django.urls import reverse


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
