class_name SimMetrics
extends RefCounted
## Balance metrics for one run (G25): who dealt how much damage to whom, per wave; what hurt the
## soldiers and the walls; kills, losses, healing, reassembly; wave snapshots and the full event
## timeline. Pure data, fed by CombatSystem and GameSim; never read by the sim, so it can't change
## a run (and it is not part of the state hash). tools/bot_runner.gd writes it out as JSON / CSV.
##
## A damage source is a `who` code: kind << 16 | index (see the K_* kinds). Packets carry it
## through DamageQueue and Projectiles.

const K_NONE: int = 0
const K_UNIT: int = 1      # index = warband type (melee swings, arrows, lobs)
const K_TOWER: int = 2     # index = tower type (tower_types)
const K_HERO_GUN: int = 3
const K_CHARGE: int = 4    # index = warband type
const K_BURN: int = 5      # Burning ticks (Fire)
const K_SMITE: int = 6     # Holy Smite on top of a hit
const K_ENEMY: int = 7     # index = horde type (swings, cleaves, wall blows)
const K_ROCK: int = 8      # index = horde type (catapult rocks: wall and splash)
const K_WALL_TARGET: int = -1

var unit_types: Array[UnitDef] = []
var enemy_types: Array[EnemyDef] = []
var tower_types: Array[TowerDef] = []
var _tower_index: Dictionary = {}

## The wave the next records belong to (GameSim keeps it current; 0-based).
var wave: int = 0
## key -> [damage that landed, overkill, hits, kills]. Key: (wave, who, target type).
var dealt: Dictionary = {}
## Damage to soldiers: key (wave, who, unit type) -> [damage, overkill, hits, deaths].
var taken: Dictionary = {}
## Damage to the walls: key (wave, who) -> [damage, hits].
var walls: Dictionary = {}
## Per wave, per enemy type: [spawned, collapses, healed, escaped].
var enemy_stats: Dictionary = {}
## Snapshots of the run's state (wave start / end, ring falls, the retreat, the end).
var snapshots: Array[Dictionary] = []
## Every rare event, in order (copied from SimEvents as it is pushed).
var timeline: Array[Dictionary] = []
## Peaks per wave: [enemies alive, enemies inside the standing wall].
var peaks: Dictionary = {}
var abilities_used: Dictionary = {}


func _init(units: Array[UnitDef] = [], enemies: Array[EnemyDef] = []) -> void:
	unit_types = units
	enemy_types = enemies


static func who(kind: int, index: int = 0) -> int:
	return (kind << 16) | index


func tower_key(def: TowerDef) -> int:
	if not _tower_index.has(def):
		_tower_index[def] = tower_types.size()
		tower_types.append(def)
	return who(K_TOWER, _tower_index[def])


func _key(w: int, target: int) -> int:
	return (wave << 40) | (w << 8) | (target + 1)


static func _add(d: Dictionary, key: int, values: Array) -> void:
	var cur: Array = d.get(key, [])
	if cur.is_empty():
		cur.resize(values.size())
		cur.fill(0.0)
		d[key] = cur
	for k in values.size():
		cur[k] += values[k]


## An enemy of type `etype` took `amount` (hp before the hit: `hp_before`); `died` = this hit killed it.
func enemy_hit(w: int, etype: int, amount: float, hp_before: float, died: bool) -> void:
	var landed: float = minf(amount, maxf(hp_before, 0.0))
	_add(dealt, _key(w, etype), [landed, amount - landed, 1.0, 1.0 if died else 0.0])


func unit_hit(w: int, utype: int, amount: float, hp_before: float, died: bool) -> void:
	var landed: float = minf(amount, maxf(hp_before, 0.0))
	_add(taken, _key(w, utype), [landed, amount - landed, 1.0, 1.0 if died else 0.0])


func wall_hit(w: int, amount: float) -> void:
	_add(walls, _key(w, K_WALL_TARGET), [amount, 1.0])


func enemy_stat(etype: int, field: int, amount: float = 1.0) -> void:
	var v := [0.0, 0.0, 0.0, 0.0]
	v[field] = amount
	_add(enemy_stats, _key(0, etype), v)


const STAT_SPAWNED: int = 0
const STAT_COLLAPSED: int = 1
const STAT_HEALED: int = 2
const STAT_ESCAPED: int = 3


func peak(alive: int, inside: int) -> void:
	var p: Array = peaks.get(wave, [0, 0])
	p[0] = maxi(p[0], alive)
	p[1] = maxi(p[1], inside)
	peaks[wave] = p


func ability(name: StringName) -> void:
	var k := "%d:%s" % [wave, name]
	abilities_used[k] = int(abilities_used.get(k, 0)) + 1


func source_name(w: int) -> String:
	var kind: int = w >> 16
	var i: int = w & 0xFFFF
	match kind:
		K_UNIT:
			return String(unit_types[i].id) if i < unit_types.size() else "unit?"
		K_TOWER:
			return String(tower_types[i].id) if i < tower_types.size() else "tower?"
		K_HERO_GUN:
			return "hero_gun"
		K_CHARGE:
			return "charge:" + (String(unit_types[i].id) if i < unit_types.size() else "?")
		K_BURN:
			return "burning"
		K_SMITE:
			return "smite"
		K_ENEMY:
			return String(enemy_types[i].id) if i < enemy_types.size() else "enemy?"
		K_ROCK:
			return "rock:" + (String(enemy_types[i].id) if i < enemy_types.size() else "?")
	return "unknown"


## Rows for CSV / JSON: one per (wave, source, target).
func rows(d: Dictionary, target_names: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var keys: Array = d.keys()
	keys.sort()
	for key: int in keys:
		var t: int = (key & 0xFF) - 1
		var v: Array = d[key]
		var row := {
			"wave": (key >> 40) + 1,
			"source": source_name((key >> 8) & 0xFFFFFFFF),
			"target": "wall" if t < 0 else (String(target_names[t].id) if t < target_names.size() else "?"),
		}
		var fields: Array = ["damage", "overkill", "hits", "kills"] if v.size() == 4 else ["damage", "hits"]
		for k in v.size():
			row[fields[k]] = snappedf(v[k], 0.01)
		out.append(row)
	return out


func enemy_stat_rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for key: int in enemy_stats:
		var t: int = (key & 0xFF) - 1
		var v: Array = enemy_stats[key]
		out.append({"wave": (key >> 40) + 1, "enemy": String(enemy_types[t].id), "spawned": v[0], "collapses": v[1],
			"healed": snappedf(v[2], 0.1), "escaped": v[3]})
	return out


func to_dict() -> Dictionary:
	return {
		"dealt": rows(dealt, enemy_types),
		"taken": rows(taken, unit_types),
		"walls": rows(walls, []),
		"enemies": enemy_stat_rows(),
		"snapshots": snapshots,
		"peaks": peaks,
		"abilities": abilities_used,
		"timeline": timeline,
	}
