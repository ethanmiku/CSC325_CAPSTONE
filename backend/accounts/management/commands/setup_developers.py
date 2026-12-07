from django.contrib.auth.models import Group, Permission
from django.contrib.contenttypes.models import ContentType
from django.core.management.base import BaseCommand, CommandError

from accounts.dev_permissions import DEVELOPER_GROUP, DEV_CONSOLE_CODENAME
from accounts.models import GameToken


class Command(BaseCommand):
    help = 'Grant console access to the Developers group. Run after migrate.'

    def handle(self, *args, **options):
        content_type = ContentType.objects.get_for_model(GameToken)
        permission = Permission.objects.filter(
            content_type_id=content_type.pk, codename=DEV_CONSOLE_CODENAME,
        ).first()
        if permission is None:
            raise CommandError('Console permission is missing. Run migrate first.')
        group, _ = Group.objects.get_or_create(name=DEVELOPER_GROUP)
        group.permissions.add(permission)
        self.stdout.write(self.style.SUCCESS('Developers group has console access.'))
