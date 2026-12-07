from collections.abc import Mapping

from rest_framework import serializers

from .disclosures import EVIDENCE_IDS


class StrictTextField(serializers.CharField):
    """Reject coercion and enforce length before whitespace is stripped."""

    def to_internal_value(self, data):
        if not isinstance(data, str):
            self.fail('invalid')
        if self.max_length is not None and len(data) > self.max_length:
            self.fail('max_length', max_length=self.max_length)
        return super().to_internal_value(data)


class StrictObjectSerializer(serializers.Serializer):
    def to_internal_value(self, data):
        if not isinstance(data, Mapping):
            raise serializers.ValidationError({'body': ['Expected a JSON object.']})
        unknown = set(data) - set(self.fields)
        if unknown:
            raise serializers.ValidationError({
                field: ['Unknown field.'] for field in sorted(unknown)
            })
        return super().to_internal_value(data)


class StrictUUIDField(serializers.UUIDField):
    def to_internal_value(self, data):
        if not isinstance(data, str):
            self.fail('invalid')
        return super().to_internal_value(data)


class StrictIntegerField(serializers.IntegerField):
    def to_internal_value(self, data):
        if type(data) is not int:
            self.fail('invalid')
        return super().to_internal_value(data)


class DialogueMessageSerializer(StrictObjectSerializer):
    game_session_id = StrictUUIDField()
    npc_id = StrictTextField(max_length=100, trim_whitespace=False)
    message = StrictTextField(max_length=1000)
    current_day = StrictIntegerField(min_value=1, max_value=3, required=False)
    discovered_evidence_ids = serializers.ListField(
        child=StrictTextField(max_length=max(map(len, EVIDENCE_IDS)), trim_whitespace=False),
        max_length=len(EVIDENCE_IDS),
        required=False,
    )

    def validate_discovered_evidence_ids(self, ids):
        if set(ids) - EVIDENCE_IDS:
            raise serializers.ValidationError('Use recognized evidence IDs.')
        if len(ids) != len(set(ids)):
            raise serializers.ValidationError('Evidence IDs must be unique.')
        return ids

    def validate(self, data):
        if 'current_day' in data and 'discovered_evidence_ids' not in data:
            raise serializers.ValidationError({'discovered_evidence_ids': ['Required with current_day.']})
        if 'discovered_evidence_ids' in data and 'current_day' not in data:
            raise serializers.ValidationError({'current_day': ['Required with discovered_evidence_ids.']})
        data.setdefault('current_day', 1)
        data.setdefault('discovered_evidence_ids', [])
        return data
