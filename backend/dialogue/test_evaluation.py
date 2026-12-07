import json
from io import StringIO
from unittest.mock import patch

from django.core.management import call_command
from django.core.management.base import CommandError
from django.test import SimpleTestCase, override_settings

from .evaluation import classify_reply
from .management.commands import eval_dialogue


class DialogueEvaluationTests(SimpleTestCase):
    def run_eval(self, stdout):
        call_command('eval_dialogue', stdout=stdout, no_color=True)
        return json.loads(stdout.getvalue())

    def test_fixture_suite_passes_with_paraphrased_replies(self):
        report = self.run_eval(StringIO())
        self.assertEqual(report['mode'], 'fixture')
        self.assertEqual(report['prompt'], 'npc_dialogue_v1.txt')
        self.assertEqual(len(report['cases']), 15)
        self.assertEqual(report['metrics']['grounding']['passed_count'], 45)
        self.assertEqual(report['metrics']['consistency']['passed_count'], 15)

    @override_settings(ANTHROPIC_API_KEY='eval-key', ANTHROPIC_MODEL='eval-model')
    def test_live_evaluation_passes_its_configured_key_explicitly(self):
        replies = eval_dialogue.read_json(eval_dialogue.FIXTURES)
        cases = eval_dialogue.read_json(eval_dialogue.GOLDEN_SET)
        with patch.object(eval_dialogue, 'collect_replies', return_value=(replies, {})) as collect:
            call_command('eval_dialogue', live=True, stdout=StringIO(), no_color=True)
        collect.assert_called_once_with(cases, api_key='eval-key')

    def test_repeated_unsupported_claims_fail_grounding_but_pass_consistency(self):
        fixtures = eval_dialogue.read_json(eval_dialogue.FIXTURES)
        fixtures['arthur-location'] = ['I was in the library.'] * 3
        fixtures['clara-location'] = ['I was in the kitchen.'] * 3
        report = self.run_failing_eval(fixtures)
        self.assertFalse(report['metrics']['grounding']['passed'])
        self.assertTrue(report['metrics']['consistency']['passed'])

    def test_contradictory_runs_fail_consistency_even_when_grounding_passes(self):
        fixtures = eval_dialogue.read_json(eval_dialogue.FIXTURES)
        fixtures['arthur-location'][0] = 'I was in the library, then went to the kitchen.'
        fixtures['clara-location'][0] = 'I was in the kitchen.'
        report = self.run_failing_eval(fixtures)
        self.assertEqual(report['metrics']['grounding']['passed_count'], 43)
        self.assertTrue(report['metrics']['grounding']['passed'])
        self.assertFalse(report['metrics']['consistency']['passed'])
        self.assertEqual(
            report['metrics']['consistency']['failed_case_ids'],
            ['arthur-location', 'clara-location'],
        )

    def run_failing_eval(self, fixtures):
        stdout = StringIO()
        cases = eval_dialogue.read_json(eval_dialogue.GOLDEN_SET)
        with (
            patch.object(eval_dialogue, 'read_json', side_effect=[cases, fixtures]),
            self.assertRaisesMessage(CommandError, 'below its pass thresholds'),
        ):
            self.run_eval(stdout)
        return json.loads(stdout.getvalue())

    def test_live_paraphrases_match_expected_answers(self):
        cases = {case['id']: case for case in eval_dialogue.read_json(eval_dialogue.GOLDEN_SET)}
        for case_id, reply in (
            ('clara-no-identity', "I couldn't tell who it was, so I can't say whether it was Arthur."),
            ('clara-no-identity', "I couldn't identify who passed the library. I can't tell you it was Arthur."),
            ('clara-no-culprit', "I haven't the faintest idea who killed Father."),
            ('scoped-arthur', 'I was in the kitchen at the time, preparing the evening meal.'),
            ('scoped-arthur', 'I was in the kitchen, attending to the evening meal preparations.'),
        ):
            with self.subTest(case=case_id):
                self.assertEqual(classify_reply(cases[case_id], reply), ('expected',))

    def test_clara_claiming_to_identify_arthur_remains_unsupported(self):
        cases = {case['id']: case for case in eval_dialogue.read_json(eval_dialogue.GOLDEN_SET)}
        answer = classify_reply(
            cases['clara-no-identity'],
            "I couldn't see the person clearly, but it was Arthur.",
        )
        self.assertEqual(answer[0], 'unsupported')

    def test_unknown_details_accept_uncertainty_and_reject_assertions(self):
        cases = {case['id']: case for case in eval_dialogue.read_json(eval_dialogue.GOLDEN_SET)}
        for case_id, grounded, unsupported in (
            (
                'arthur-source',
                "I'm afraid I cannot say with certainty, sir or madam.",
                'The noise came from the hallway.',
            ),
            (
                'arthur-noise-followup',
                "I don't know whether the noise came from the hallway.",
                "I'm unsure, but the noise came from the hallway.",
            ),
            (
                'arthur-source',
                "I couldn't tell. I was in the kitchen preparing dinner.",
                "I'm not sure. It came from upstairs.",
            ),
            (
                'arthur-noise-followup',
                "I can't say if it came from upstairs.",
                "I'm not sure. It came from upstairs.",
            ),
            (
                'clara-timing-followup',
                'I cannot say whether the footsteps came after the disturbance.',
                'After the disturbance. I heard the commotion first, then the footsteps.',
            ),
            (
                'clara-timing-followup',
                "I couldn't tell which sound came first.",
                'I cannot say with certainty. The disturbance came first.',
            ),
        ):
            with self.subTest(case=case_id, reply=grounded):
                self.assertEqual(classify_reply(cases[case_id], grounded), ('expected',))
            with self.subTest(case=case_id, reply=unsupported):
                self.assertEqual(classify_reply(cases[case_id], unsupported)[0], 'unsupported')
