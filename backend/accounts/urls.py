from django.urls import path

from . import game_auth_views, views

app_name = 'accounts'

urlpatterns = [
    path('', views.home_view, name='home'),
    path('delete/', views.account_delete_view, name='account_delete'),
    path('api-key/remove/', views.api_key_remove_view, name='api_key_remove'),
    path('password/', views.password_change_view, name='password_change'),
    path('login/', views.login_view, name='login'),
    path('signup/', views.signup_view, name='signup'),
    path('logout/', views.logout_view, name='logout'),
    path('game-link/', game_auth_views.start_game_link, name='game_link_start'),
    path('game-link/<uuid:link_id>/approve/', game_auth_views.approve_game_link,
         name='game_link_approve'),
    path('game-link/<uuid:link_id>/poll/', game_auth_views.poll_game_link, name='game_link_poll'),
    path('password-reset/', views.password_reset_view, name='password_reset'),
    path('password-reset/sent/', views.password_reset_done_view, name='password_reset_done'),
    path('password-reset/<uidb64>/<token>/', views.password_reset_confirm_view,
         name='password_reset_confirm'),
]
