extends Node

signal changed

const DEFAULT_VOLUME := 100.0
const DEFAULT_SFX_ENABLED := true
const DEFAULT_DIALOGUE_SPEED := 1
const DIALOGUE_RATES := [15.0, 30.0, 90.0]

var master_volume := DEFAULT_VOLUME
var sfx_volume := DEFAULT_VOLUME
var sfx_enabled := DEFAULT_SFX_ENABLED
var dialogue_speed := DEFAULT_DIALOGUE_SPEED

func _ready() -> void:
	restore_defaults()

func apply_settings(master: float, sfx: float, enabled: bool, speed: int) -> void:
	master_volume = master
	sfx_volume = sfx
	sfx_enabled = enabled
	dialogue_speed = speed
	AudioServer.set_bus_volume_linear(0, master_volume / 100.0)
	var sfx_bus := AudioServer.get_bus_index("SFX")
	if sfx_bus != -1:
		AudioServer.set_bus_volume_linear(sfx_bus, sfx_volume / 100.0)
		AudioServer.set_bus_mute(sfx_bus, not sfx_enabled)
	changed.emit()

func restore_defaults() -> void:
	apply_settings(DEFAULT_VOLUME, DEFAULT_VOLUME, DEFAULT_SFX_ENABLED, DEFAULT_DIALOGUE_SPEED)

func dialogue_characters_per_second() -> float:
	return DIALOGUE_RATES[dialogue_speed]
