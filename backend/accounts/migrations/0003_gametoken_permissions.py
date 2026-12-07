from django.db import migrations


class Migration(migrations.Migration):
    dependencies = [('accounts', '0002_game_auth')]

    operations = [
        migrations.AlterModelOptions(
            name='gametoken',
            options={'permissions': [('use_dev_console', 'Can use dev console')]},
        ),
    ]
