import logging
import re

from django.conf import settings
from django.contrib import admin, messages
from django.contrib.auth import login, logout
from django.contrib.auth.decorators import login_required
from django.contrib.auth.views import (
    LoginView,
    LogoutView,
    PasswordChangeView,
    PasswordResetConfirmView,
    PasswordResetDoneView,
    PasswordResetView,
)
from django.core.exceptions import ImproperlyConfigured
from django.db import DatabaseError
from django.http import HttpResponse
from django.shortcuts import redirect, render
from django.urls import reverse_lazy
from django.utils.http import url_has_allowed_host_and_scheme
from django.views.decorators.cache import never_cache
from django.views.decorators.csrf import csrf_protect
from django.views.decorators.debug import sensitive_post_parameters, sensitive_variables
from django.views.decorators.http import require_http_methods
from django_ratelimit.decorators import ratelimit

from . import api_keys
from .forms import (
    AccountDeleteForm,
    ApiKeyForm,
    LoginForm,
    SignupForm,
    ThemedPasswordChangeForm,
    ThemedPasswordResetForm,
    ThemedSetPasswordForm,
)
from .models import AnthropicKey

logger = logging.getLogger(__name__)


def get_saved_key(user):
    return AnthropicKey.objects.filter(user=user).first()


# Model IDs like claude-haiku-5-5, optionally with a date snapshot (claude-haiku-4-5-20251001).
_MODEL_ID = re.compile(r'claude-(?P<family>[a-z]+)-(?P<version>\d{1,2}(?:-\d{1,2})*)(?:-\d{8})?')


def model_display_name(model_id):
    """The dialogue model's name for people to read: claude-haiku-5-5 -> Claude Haiku 5.5.

    None when no model is set. An ID in any other format is returned as it is.
    """
    model_id = (model_id or '').strip()
    if not model_id:
        return None
    match = _MODEL_ID.fullmatch(model_id)
    if not match:
        return model_id
    version = match['version'].replace('-', '.')
    return f"Claude {match['family'].capitalize()} {version}"


def _account_page(request, form, status=200, limited=False):
    context = {
        'form': form,
        'saved_key': get_saved_key(request.user),
        'limited': limited,
        'model_name': model_display_name(settings.ANTHROPIC_MODEL),
    }
    return render(request, 'accounts/home.html', context, status=status)


# Saving a key calls Anthropic, so it's limited per user: otherwise the page
# could be used to test whether stolen keys work.
# The sensitive_* decorators keep the key out of Django's error reports.
# never_cache stops browsers and proxies keeping a copy of this signed-in page,
# error responses included.
@never_cache
@sensitive_post_parameters('api_key')
@login_required
@ratelimit(key='user', rate='5/h', method='POST', block=False)
@sensitive_variables('key')
def home_view(request):
    if request.method == 'POST' and request.limited:
        return _account_page(request, ApiKeyForm(), status=429, limited=True)
    if request.method == 'POST':
        form = ApiKeyForm(request.POST)
        if form.is_valid():
            key = form.cleaned_data['api_key']
            try:
                encrypted_key = api_keys.encrypt(key)
            except ImproperlyConfigured as error:
                # A form error rather than a 500, so no error page (which shows
                # the key when DEBUG is on) is ever produced for it.
                logger.error("Couldn't save an API key: %s", error)
                form.add_error(None, "Saving API keys isn't set up on this server yet.")
                return _account_page(request, form, status=503)
            AnthropicKey.objects.update_or_create(
                user=request.user,
                defaults={'encrypted_key': encrypted_key, 'last_four': key[-4:]},
            )
            messages.info(request, 'API key saved.')
            return redirect('accounts:home')
        return _account_page(request, form)
    return _account_page(request, ApiKeyForm())


class _PasswordChange(PasswordChangeView):
    # Django requires login, asks for the current password and keeps the user
    # signed in afterwards (update_session_auth_hash).
    template_name = 'accounts/password_change.html'
    form_class = ThemedPasswordChangeForm
    success_url = reverse_lazy('accounts:home')

    def form_valid(self, form):
        response = super().form_valid(form)
        messages.info(self.request, 'Your password has been changed.')
        return response


# Django's view doesn't set never_cache itself.
password_change_view = never_cache(_PasswordChange.as_view())


@require_http_methods(['POST'])
@login_required
def api_key_remove_view(request):
    AnthropicKey.objects.filter(user=request.user).delete()
    messages.info(request, 'API key removed.')
    return redirect('accounts:home')


@never_cache
@sensitive_post_parameters('password')
@login_required
@require_http_methods(['GET', 'POST'])
@csrf_protect
@ratelimit(key='user', rate='5/h', method='POST', block=False)
@sensitive_variables('form')
def account_delete_view(request):
    template = 'accounts/account_delete.html'
    if request.method == 'POST' and request.limited:
        return render(request, template, {'limited': True}, status=429)

    form = AccountDeleteForm(request.user, request.POST if request.method == 'POST' else None)
    if form.is_valid():
        try:
            request.user.delete()
        except DatabaseError:
            logger.exception('Account deletion failed.')
            form.add_error(None, 'Account deletion could not be completed. Please try again.')
            return render(request, template, {'form': form}, status=503)

        logout(request)
        messages.success(request, 'Your account has been deleted.')
        return redirect('accounts:login')

    return render(request, template, {'form': form})


# Rate limits count POSTs in Django's cache. Behind a reverse proxy the 'ip'
# key must use the forwarded client address instead of REMOTE_ADDR.
# 20/h per IP leaves room for a class signing up from one campus network.
# sensitive_post_parameters is outermost so the passwords are hidden from error
# reports for anything that fails along the way, the rate limit included.
@sensitive_post_parameters('password1', 'password2')
@ratelimit(key='ip', rate='20/h', method='POST', block=False)
def signup_view(request):
    next_url = request.POST.get('next', '') if request.method == 'POST' else request.GET.get('next', '')
    if not next_url.startswith('/') or not url_has_allowed_host_and_scheme(
        next_url, allowed_hosts=set(),
    ):
        next_url = ''
    if request.method == 'POST' and request.limited:
        # Unbound, so rendering it doesn't run validation or database lookups.
        form = SignupForm(initial={
            'username': request.POST.get('username', ''),
            'email': request.POST.get('email', ''),
        })
        context = {'form': form, 'limited': True, 'next': next_url}
        return render(request, 'accounts/signup.html', context, status=429)
    if request.method == 'POST':
        form = SignupForm(request.POST)
        if form.is_valid():
            user = form.save()
            login(request, user)
            return redirect(next_url or 'accounts:home')
    else:
        form = SignupForm()
    return render(request, 'accounts/signup.html', {'form': form, 'next': next_url})


_login_page = LoginView.as_view(
    template_name='accounts/login.html',
    authentication_form=LoginForm,
    redirect_authenticated_user=True,
)


def login_identifier(group, request):
    # The typed username or email, so guesses at one account are limited
    # however many IP addresses they come from.
    return request.POST.get('username', '').strip().lower()


# The account login and the admin login share these counters, so trying
# passwords on one page uses up the allowance on the other too.
LOGIN_LIMIT_GROUP = 'accounts.login'


# LoginView hides the password only once it runs, so a failure in the rate
# limit (the cache being down, say) would show it without this.
@sensitive_post_parameters('password')
@ratelimit(group=LOGIN_LIMIT_GROUP, key=login_identifier, rate='5/15m', method='POST', block=False)
@ratelimit(group=LOGIN_LIMIT_GROUP, key='ip', rate='30/h', method='POST', block=False)
def login_view(request):
    if request.method == 'POST' and request.limited:
        # Unbound, so rendering it doesn't run authentication.
        form = LoginForm(request, initial={'username': request.POST.get('username', '')})
        context = {'form': form, 'limited': True, 'next': request.POST.get('next', '')}
        return render(request, 'accounts/login.html', context, status=429)
    return _login_page(request)


# /admin/login/ is routed here ahead of admin.site.urls (config/urls.py), so
# the admin login can't be used to get around the limits above.
@sensitive_post_parameters('password')
@ratelimit(group=LOGIN_LIMIT_GROUP, key=login_identifier, rate='5/15m', method='POST', block=False)
@ratelimit(group=LOGIN_LIMIT_GROUP, key='ip', rate='30/h', method='POST', block=False)
def admin_login_view(request):
    if request.method == 'POST' and request.limited:
        return HttpResponse('Too many login attempts. Try again later.',
                            status=429, content_type='text/plain')
    return admin.site.login(request)


class _LogoutPost(LogoutView):
    # Set here rather than as LOGOUT_REDIRECT_URL so /admin/ logout keeps its own page.
    next_page = 'accounts:login'

    def post(self, request, *args, **kwargs):
        was_signed_in = request.user.is_authenticated
        response = super().post(request, *args, **kwargs)
        if was_signed_in:
            # Messages use cookie storage, so this survives the cleared session.
            messages.info(request, 'You have been logged out.')
        return response


_logout_post = _LogoutPost.as_view()


@require_http_methods(['GET', 'POST'])
def logout_view(request):
    # Only POST logs out, so a link or a browser preloading pages can't sign
    # someone out. GET shows a page with the button.
    if request.method == 'POST':
        return _logout_post(request)
    return render(request, 'accounts/logout.html')


_reset_request_page = PasswordResetView.as_view(
    template_name='accounts/password_reset.html',
    form_class=ThemedPasswordResetForm,
    email_template_name='accounts/password_reset_email.txt',
    subject_template_name='accounts/password_reset_subject.txt',
    success_url=reverse_lazy('accounts:password_reset_done'),
)


def reset_email(group, request):
    # The typed email, so one inbox can't be flooded from many IP addresses.
    return request.POST.get('email', '').strip().lower()


# The limits apply whether or not the email has an account, so they reveal nothing.
@ratelimit(key=reset_email, rate='3/h', method='POST', block=False)
@ratelimit(key='ip', rate='10/h', method='POST', block=False)
def password_reset_view(request):
    if request.method == 'POST' and request.limited:
        # Unbound, so rendering it doesn't validate or send anything.
        form = ThemedPasswordResetForm(initial={'email': request.POST.get('email', '')})
        context = {'form': form, 'limited': True}
        return render(request, 'accounts/password_reset.html', context, status=429)
    return _reset_request_page(request)


password_reset_done_view = PasswordResetDoneView.as_view(
    template_name='accounts/password_reset_done.html',
)


class _ResetConfirm(PasswordResetConfirmView):
    # The user isn't logged in afterwards: they log in with the new password.
    template_name = 'accounts/password_reset_confirm.html'
    form_class = ThemedSetPasswordForm
    success_url = reverse_lazy('accounts:login')

    def form_valid(self, form):
        response = super().form_valid(form)
        messages.info(self.request, 'Your password has been reset. Log in with your new password.')
        return response


password_reset_confirm_view = _ResetConfirm.as_view()
