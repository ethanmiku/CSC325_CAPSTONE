from rest_framework.exceptions import PermissionDenied
from rest_framework.permissions import BasePermission

DEVELOPER_GROUP = 'Developers'
DEV_CONSOLE_CODENAME = 'use_dev_console'
DEV_CONSOLE_PERMISSION = f'accounts.{DEV_CONSOLE_CODENAME}'


def can_use_dev_console(user):
    return user.has_perm(DEV_CONSOLE_PERMISSION)


class DevConsoleForbidden(PermissionDenied):
    default_code = 'dev_console_forbidden'
    default_detail = 'Developer access is required to use the console.'


class CanUseDevConsole(BasePermission):
    def has_permission(self, request, view):
        if not can_use_dev_console(request.user):
            raise DevConsoleForbidden()
        return True
