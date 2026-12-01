from django.contrib.auth import login
from django.contrib.auth.views import LoginView
from django.shortcuts import redirect, render
from django_ratelimit.decorators import ratelimit

from .forms import LoginForm, SignupForm


def home_view(request):
    return render(request, 'accounts/home.html')


# Counts POSTs per client IP in Django's cache. Behind a reverse proxy the key
# must use the forwarded client address instead of REMOTE_ADDR.
@ratelimit(key='ip', rate='5/h', method='POST', block=False)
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


login_view = LoginView.as_view(
    template_name='accounts/login.html',
    authentication_form=LoginForm,
    redirect_authenticated_user=True,
)


# Placeholder pages. Forms and authentication come later.

def logout_view(request):
    # The real logout must only act on POST, as Django's LogoutView does.
    return render(request, 'accounts/logout.html')


def password_reset_view(request):
    return render(request, 'accounts/password_reset.html')
