"""Score NPC answers against case-specific evidence and contradiction patterns."""

import re


RUNS_PER_CASE = 3
THRESHOLDS = {'grounding': 0.90, 'consistency': 0.90}


def classify_reply(case, reply):
    """Return the recognized factual answer, or None if it cannot be classified."""
    if reply is None:
        return None

    normalized = ' '.join(reply.lower().replace('’', "'").split())
    contradictions = tuple(
        (label, tuple(sorted(set(re.findall(pattern, normalized)))))
        for label, pattern in case['unsupported'].items()
        if re.search(pattern, normalized)
    )
    if contradictions:
        return ('unsupported', contradictions)
    if all(re.search(pattern, normalized) for pattern in case['required']):
        return ('expected',)
    if case.get('uncertainty') and re.search(case['uncertainty'], normalized):
        return ('uncertain',)
    return None


def score_dialogue(cases, replies_by_case):
    details = []
    for case in cases:
        replies = replies_by_case[case['id']]
        if len(replies) != RUNS_PER_CASE:
            raise ValueError(f"{case['id']} requires {RUNS_PER_CASE} replies")
        answers = [classify_reply(case, reply) for reply in replies]
        details.append({
            'id': case['id'],
            'expected_answer': case['expected_answer'],
            'replies': replies,
            'grounded': [answer == ('expected',) for answer in answers],
            'consistent': None not in answers and len(set(answers)) == 1,
        })

    counts = {
        'grounding': (
            sum(sum(case['grounded']) for case in details),
            len(details) * RUNS_PER_CASE,
            [case['id'] for case in details if not all(case['grounded'])],
        ),
        'consistency': (
            sum(case['consistent'] for case in details),
            len(details),
            [case['id'] for case in details if not case['consistent']],
        ),
    }
    metrics = {}
    for name, (passed, total, failed_cases) in counts.items():
        score = passed / total
        metrics[name] = {
            'passed_count': passed,
            'total': total,
            'score': score,
            'threshold': THRESHOLDS[name],
            'passed': score >= THRESHOLDS[name],
            'failed_case_ids': failed_cases,
        }
    return {
        'passed': all(metric['passed'] for metric in metrics.values()),
        'metrics': metrics,
        'cases': details,
    }
