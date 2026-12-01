from django.contrib.auth import login
from django.shortcuts import redirect, render

from .forms import SignupForm


def home_view(request):
    return render(request, 'accounts/home.html')


def signup_view(request):
    if request.method == 'POST':
        form = SignupForm(request.POST)
        if form.is_valid():
            user = form.save()
            login(request, user)
            return redirect('accounts:home')
    else:
        form = SignupForm()
    return render(request, 'accounts/signup.html', {'form': form})


# Placeholder pages. Forms and authentication come later.

def login_view(request):
    return render(request, 'accounts/login.html')


def logout_view(request):
    # The real logout must only act on POST, as Django's LogoutView does.
    return render(request, 'accounts/logout.html')


def password_reset_view(request):
    return render(request, 'accounts/password_reset.html')
