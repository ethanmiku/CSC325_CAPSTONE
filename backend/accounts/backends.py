from django.contrib.auth.backends import ModelBackend
from django.contrib.auth.models import User


class UsernameOrEmailBackend(ModelBackend):
    """Log in with a username, or with an email that belongs to one account.

    Usernames may contain '@', so an exact username match is tried first.
    Email is unique only through the signup form's check, not the database,
    so an email shared by two accounts is ambiguous and never logs in.
    """

    def authenticate(self, request, username=None, password=None, **kwargs):
        if username is None or password is None:
            return None

        user = self._find_user(username.strip())
        if user is None:
            # Hash anyway so a missing account takes as long as a wrong
            # password, as ModelBackend does (Django ticket #20760).
            User().set_password(password)
            return None

        if user.check_password(password) and self.user_can_authenticate(user):
            return user
        return None

    @staticmethod
    def _find_user(identifier):
        if not identifier:
            return None
        matches = list(User.objects.filter(username=identifier)[:1])
        if matches:
            return matches[0]
        matches = list(User.objects.filter(email__iexact=identifier)[:2])
        if len(matches) == 1:
            return matches[0]
        return None
