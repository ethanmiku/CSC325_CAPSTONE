"""Build server-controlled instructions separately from player messages."""

from pathlib import Path

from .disclosures import unlocked_facts


NPC_PROMPT_PATH = Path(__file__).resolve().parents[1] / 'prompts' / 'npc_dialogue_v1.txt'


def build_npc_prompt(npc, *, current_day=1, discovered_evidence_ids=()):
    template = NPC_PROMPT_PATH.read_text(encoding='utf-8').removesuffix('\n')
    facts = [*npc.known_facts, *unlocked_facts(npc.npc_id, current_day, discovered_evidence_ids)]
    return template.format(
        name=npc.name,
        personality=npc.personality,
        background=npc.background,
        facts='\n'.join(f'- {fact}' for fact in facts),
    )
