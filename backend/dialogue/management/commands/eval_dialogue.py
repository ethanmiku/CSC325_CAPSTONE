"""Run the golden suite using fixture replies or the configured Claude service."""

import json
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch

from django.conf import settings
from django.core.management.base import BaseCommand, CommandError
from django.test import override_settings
from django.views.decorators.debug import sensitive_variables

from dialogue.management.commands.seed_npc_profiles import SEED_PROFILES
from dialogue.evaluation import RUNS_PER_CASE, score_dialogue
from dialogue.prompts import NPC_PROMPT_PATH
from dialogue.services import (
    AIInvalidResponse, AIKeyRejected, AIRateLimited, AITimeout, AIUnavailable, generate_reply,
)


EVAL_DIR = Path(__file__).resolve().parents[3] / 'evals'
GOLDEN_SET = EVAL_DIR / 'npc_dialogue_golden_v1.json'
FIXTURES = EVAL_DIR / 'npc_dialogue_fixture_v1.json'


def read_json(path):
    return json.loads(path.read_text(encoding='utf-8'))


def seed_profile(npc_id):
    return SimpleNamespace(npc_id=npc_id, **SEED_PROFILES[npc_id])


@sensitive_variables('api_key')
def collect_replies(cases, *, api_key):
    replies = {}
    provider_errors = {}
    for case in cases:
        case_replies = []
        for run in range(1, RUNS_PER_CASE + 1):
            try:
                reply = generate_reply(case['npc_id'], case['question'], case.get('history', []), api_key=api_key)
            except (AIInvalidResponse, AIKeyRejected, AIRateLimited, AITimeout, AIUnavailable) as error:
                provider_errors.setdefault(case['id'], {})[run] = error.default_code
                reply = None
            case_replies.append(reply)
        replies[case['id']] = case_replies
    return replies, provider_errors


class Command(BaseCommand):
    help = 'Evaluate NPC dialogue against the golden set. Uses response fixtures by default.'

    def add_arguments(self, parser):
        parser.add_argument('--live', action='store_true', help='Use configured Claude credentials.')
        parser.add_argument('--output', type=Path, help='Also write the JSON report to this path.')

    @sensitive_variables('key')
    def handle(self, *args, **options):
        cases = read_json(GOLDEN_SET)
        case_ids = {case['id'] for case in cases}
        if len(case_ids) != len(cases) or len(cases) < 15:
            raise CommandError('The golden set needs at least 15 cases with unique IDs.')

        with patch('dialogue.services.get_npc', side_effect=seed_profile):
            if options['live']:
                model = settings.ANTHROPIC_MODEL.strip()
                key = settings.ANTHROPIC_API_KEY.strip()
                if not key or not model or key.startswith('replace-with-') or model.startswith('replace-with-'):
                    raise CommandError('Live evaluation requires ANTHROPIC_API_KEY and ANTHROPIC_MODEL.')
                mode = 'live'
                replies, provider_errors = collect_replies(cases, api_key=key)
            else:
                mode = 'fixture'
                model = 'fixture-model'
                fixtures = read_json(FIXTURES)
                if fixtures.keys() != case_ids or any(
                    len(responses) != RUNS_PER_CASE for responses in fixtures.values()
                ):
                    raise CommandError('Supply exactly three fixture replies for each golden case.')
                with (
                    override_settings(ANTHROPIC_MODEL=model),
                    patch('dialogue.services.anthropic.Anthropic') as constructor,
                ):
                    client = constructor.return_value.__enter__.return_value
                    client.messages.create.side_effect = [
                        SimpleNamespace(
                            content=[SimpleNamespace(type='text', text=reply)],
                            stop_reason='end_turn',
                        )
                        for case in cases for reply in fixtures[case['id']]
                    ]
                    replies, provider_errors = collect_replies(cases, api_key='fixture-key')

        report = {
            'mode': mode,
            'model': model,
            'prompt': NPC_PROMPT_PATH.name,
            'golden_set': GOLDEN_SET.name,
            'runs_per_case': RUNS_PER_CASE,
            'provider_errors': provider_errors,
            **score_dialogue(cases, replies),
        }
        rendered = json.dumps(report, ensure_ascii=True, indent=2)
        if options['output']:
            options['output'].write_text(rendered + '\n', encoding='utf-8')
        self.stdout.write(rendered)
        if not report['passed']:
            raise CommandError('Dialogue evaluation fell below its pass thresholds.')
