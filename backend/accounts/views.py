from django.shortcuts import render


# Placeholder pages. Forms and authentication come later.

def login_view(request):
    return render(request, 'accounts/login.html')


def signup_view(request):
    return render(request, 'accounts/signup.html')


def logout_view(request):
    # The real logout must only act on POST, as Django's LogoutView does.
    return render(request, 'accounts/logout.html')


def password_reset_view(request):
    return render(request, 'accounts/password_reset.html')
