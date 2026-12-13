class_name BoonDef
extends Resource
## A run upgrade picked at a checkpoint (1 of 3). Effects are a closed enum so the combat code
## handles each one explicitly (combat-systems.md: no script per boon).

enum Effect {
	BURNING_TAKEN_PCT,      ## burning enemies take +value% damage
	MILITIA_IGNITES,        ## militia attacks apply the fire status
	ARROW_PIERCE,           ## arrows pierce `value` extra targets
	KNIGHT_HEAVY_DR_PCT,    ## knights take -value% from slams and cleaves
	ADD_GATE_PCT,           ## add gates give +value% units
	ABILITY_CD_PCT_RADIUS,  ## hero ability cooldown -value%, radius +value_b m
}

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var effect: Effect = Effect.BURNING_TAKEN_PCT
@export var value: float = 0.0
@export var value_b: float = 0.0
