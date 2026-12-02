"""Build server-controlled instructions separately from player messages."""

from pathlib import Path


NPC_PROMPT_PATH = Path(__file__).resolve().parents[1] / 'prompts' / 'npc_dialogue_v1.txt'


def build_npc_prompt(npc):
    template = NPC_PROMPT_PATH.read_text(encoding='utf-8').removesuffix('\n')
    return template.format(
        name=npc.name,
        personality=npc.personality,
        background=npc.background,
        facts='\n'.join(f'- {fact}' for fact in npc.known_facts),
    )
