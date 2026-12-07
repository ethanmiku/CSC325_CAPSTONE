from django import forms
from django.contrib.auth.forms import (
    AuthenticationForm,
    PasswordChangeForm,
    PasswordResetForm,
    SetPasswordForm,
    UserCreationForm,
)
from django.contrib.auth.hashers import check_password
from django.contrib.auth.models import User
from django.views.decorators.debug import sensitive_variables

from . import api_keys


class NoLabelSuffix:
    """Labels without Django's trailing colon, as in the site's design."""

    def __init__(self, *args, **kwargs):
        kwargs.setdefault('label_suffix', '')
        super().__init__(*args, **kwargs)


class SignupForm(NoLabelSuffix, UserCreationForm):
    email = forms.EmailField(required=True)

    class Meta(UserCreationForm.Meta):
        model = User
        fields = ('username', 'email')

    def clean_email(self):
        email = self.cleaned_data['email'].strip()
        if User.objects.filter(email__iexact=email).exists():
            raise forms.ValidationError('An account with this email already exists.')
        return email


class LoginForm(NoLabelSuffix, AuthenticationForm):
    # Django's own error message is kept: it doesn't say whether the account exists.
    def __init__(self, *args, **kwargs):
        super().__init__(*args, **kwargs)
        self.fields['username'].label = 'Username or email'
        self.fields['username'].widget.attrs['placeholder'] = 'Enter username'
        self.fields['password'].widget.attrs['placeholder'] = 'Enter password'


class AccountDeleteForm(NoLabelSuffix, forms.Form):
    password = forms.CharField(
        label='Current password',
        strip=False,
        widget=forms.PasswordInput(attrs={'autocomplete': 'current-password'}),
    )

    def __init__(self, user, *args, **kwargs):
        super().__init__(*args, **kwargs)
        self.user = user

    @sensitive_variables()
    def clean_password(self):
        password = self.cleaned_data['password']
        # Verify without writing a hash upgrade to the account being deleted.
        if not check_password(password, self.user.password):
            raise forms.ValidationError('Your current password is incorrect.')
        return password


# A generous bound, not Anthropic's key format: it only stops oversized input
# from being sent to Anthropic.
API_KEY_MAX_LENGTH = 512


class ApiKeyForm(NoLabelSuffix, forms.Form):
    # PasswordInput doesn't echo the key back into the page after an error.
    # strip=True removes spaces around a pasted key; spaces inside it are an error.
    api_key = forms.CharField(label='API key', strip=True, max_length=API_KEY_MAX_LENGTH,
                              widget=forms.PasswordInput(attrs={'placeholder': 'sk-ant-...'}))

    @sensitive_variables('key')
    def clean_api_key(self):
        key = self.cleaned_data['api_key']
        if not key.startswith('sk-ant-'):
            raise forms.ValidationError('Anthropic API keys start with "sk-ant-".')
        if any(ch.isspace() or not ch.isprintable() for ch in key):
            raise forms.ValidationError("API keys can't contain spaces or control characters.")
        try:
            api_keys.check_with_anthropic(key)
        except api_keys.KeyRejected:
            raise forms.ValidationError("Anthropic didn't accept that key.") from None
        except api_keys.KeyCheckUnavailable:
            raise forms.ValidationError("Couldn't reach Anthropic to check the key. Try again.") from None
        return key


# Django's own forms for the password pages, with the same labels.
class ThemedPasswordChangeForm(NoLabelSuffix, PasswordChangeForm):
    pass


class ThemedPasswordResetForm(NoLabelSuffix, PasswordResetForm):
    pass


class ThemedSetPasswordForm(NoLabelSuffix, SetPasswordForm):
    pass
