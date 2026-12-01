from django.contrib.auth import login
from django.contrib.auth.views import LoginView
from django.shortcuts import redirect, render
from django_ratelimit.decorators import ratelimit

from .forms import LoginForm, SignupForm


def home_view(request):
    return render(request, 'accounts/home.html')


# Rate limits count POSTs in Django's cache. Behind a reverse proxy the 'ip'
# key must use the forwarded client address instead of REMOTE_ADDR.
# 20/h per IP leaves room for a class signing up from one campus network.
@ratelimit(key='ip', rate='20/h', method='POST', block=False)
def signup_view(request):
    if request.method == 'POST' and request.limited:
        # Unbound, so rendering it doesn't run validation or database lookups.
        form = SignupForm(initial={
            'username': request.POST.get('username', ''),
            'email': request.POST.get('email', ''),
        })
        context = {'form': form, 'limited': True}
        return render(request, 'accounts/signup.html', context, status=429)
    if request.method == 'POST':
        form = SignupForm(request.POST)
        if form.is_valid():
            user = form.save()
            login(request, user)
            return redirect('accounts:home')
    else:
        form = SignupForm()
    return render(request, 'accounts/signup.html', {'form': form})


_login_page = LoginView.as_view(
    template_name='accounts/login.html',
    authentication_form=LoginForm,
    redirect_authenticated_user=True,
)


def login_identifier(group, request):
    # The typed username or email, so guesses at one account are limited
    # however many IP addresses they come from.
    return request.POST.get('username', '').strip().lower()


@ratelimit(key=login_identifier, rate='5/15m', method='POST', block=False)
@ratelimit(key='ip', rate='30/h', method='POST', block=False)
def login_view(request):
    if request.method == 'POST' and request.limited:
        # Unbound, so rendering it doesn't run authentication.
        form = LoginForm(request, initial={'username': request.POST.get('username', '')})
        context = {'form': form, 'limited': True, 'next': request.POST.get('next', '')}
        return render(request, 'accounts/login.html', context, status=429)
    return _login_page(request)


# Placeholder pages. Forms and authentication come later.

def logout_view(request):
    # The real logout must only act on POST, as Django's LogoutView does.
    return render(request, 'accounts/logout.html')


def password_reset_view(request):
    return render(request, 'accounts/password_reset.html')
