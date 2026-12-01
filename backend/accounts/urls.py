from django.urls import path

from . import views

app_name = 'accounts'

urlpatterns = [
    path('', views.home_view, name='home'),
    path('api-key/remove/', views.api_key_remove_view, name='api_key_remove'),
    path('password/', views.password_change_view, name='password_change'),
    path('login/', views.login_view, name='login'),
    path('signup/', views.signup_view, name='signup'),
    path('logout/', views.logout_view, name='logout'),
    path('password-reset/', views.password_reset_view, name='password_reset'),
    path('password-reset/sent/', views.password_reset_done_view, name='password_reset_done'),
    path('password-reset/<uidb64>/<token>/', views.password_reset_confirm_view,
         name='password_reset_confirm'),
]
