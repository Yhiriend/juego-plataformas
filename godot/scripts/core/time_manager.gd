extends Node
## Estado global de la época actual y capas de física.
##
## Capas de colisión (1-based, como en el editor de Godot):
##   1 = sólido compartido   2 = sólido del Pasado   3 = sólido del Presente
##   4 = jugador
##   5 = peligro compartido  6 = peligro del Pasado  7 = peligro del Presente
##   8 = eco (plataforma que repite tus movimientos)

signal era_changed(era: int)

enum Era { PRESENT, PAST }

const LAYER_SHARED := 1
const LAYER_PAST := 2
const LAYER_PRESENT := 3
const LAYER_PLAYER := 4
const LAYER_HAZARD_SHARED := 5
const LAYER_HAZARD_PAST := 6
const LAYER_HAZARD_PRESENT := 7
const LAYER_ECHO := 8

var era: int = Era.PRESENT


static func bit(layer: int) -> int:
	return 1 << (layer - 1)


func other_era() -> int:
	return Era.PRESENT if era == Era.PAST else Era.PAST


func solid_layer(e: int) -> int:
	return LAYER_PAST if e == Era.PAST else LAYER_PRESENT


func hazard_layer(e: int) -> int:
	return LAYER_HAZARD_PAST if e == Era.PAST else LAYER_HAZARD_PRESENT


func set_era(e: int) -> void:
	if e == era:
		return
	era = e
	era_changed.emit(era)


func era_name(e: int = era) -> String:
	return "PASADO" if e == Era.PAST else "PRESENTE"
