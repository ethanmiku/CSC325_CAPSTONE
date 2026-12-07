import django.db.models.deletion
from django.conf import settings
from django.db import migrations, models


class Migration(migrations.Migration):
    dependencies = [
        ('dialogue', '0002_dialogueexchange'),
        migrations.swappable_dependency(settings.AUTH_USER_MODEL),
    ]

    operations = [
        migrations.AddField(
            model_name='dialogueexchange',
            name='user',
            field=models.ForeignKey(
                db_index=False, null=True, on_delete=django.db.models.deletion.CASCADE,
                to=settings.AUTH_USER_MODEL,
            ),
        ),
        migrations.AddIndex(
            model_name='dialogueexchange',
            index=models.Index(
                fields=['user', 'game_session_id', 'npc_id', '-created_at', '-id'],
                name='dialogue_user_history_idx',
            ),
        ),
        migrations.RemoveIndex(
            model_name='dialogueexchange', name='dialogue_exchange_history_idx',
        ),
    ]
