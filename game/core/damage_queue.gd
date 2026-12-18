class_name DamageQueue
extends RefCounted
## One tick's damage packets (combat-systems.md §2). Every hit - melee, projectile, ability, DoT -
## is pushed here and applied in one place, in push order, so combat stays deterministic and has
## a single spot for rules and logging. Fixed capacity, no allocation.

const CAPACITY: int = 4096
const SRC_MELEE: int = 0
const SRC_PROJECTILE: int = 1
const SRC_ABILITY: int = 2
const SRC_DOT: int = 3

var count: int = 0
var target := PackedInt32Array()
var target_id := PackedInt32Array() # id snapshot: a packet whose target row was recycled is dropped
var amount := PackedFloat32Array()
var dtype := PackedByteArray()      # RuneDef.Element (NONE = physical)
var src := PackedByteArray()
## On-hit rune payload, read by the packet's element (dtype): Fire = Burning dps for status_s
## seconds; Frost = Chilled for status_s seconds; Holy = Smite, status_amt extra Holy damage.
var status_amt := PackedFloat32Array()
var status_s := PackedFloat32Array()
## Who dealt it (SimMetrics.who: kind << 16 | index), for the metrics only.
var who := PackedInt32Array()
## Packets lost because the queue was full (raise CAPACITY if this is ever non-zero).
var overflow: int = 0


func _init() -> void:
	target.resize(CAPACITY)
	target_id.resize(CAPACITY)
	amount.resize(CAPACITY)
	dtype.resize(CAPACITY)
	src.resize(CAPACITY)
	status_amt.resize(CAPACITY)
	status_s.resize(CAPACITY)
	who.resize(CAPACITY)


func push(t: int, t_id: int, amt: float, d_type: int = RuneDef.Element.NONE, source: int = SRC_MELEE,
		p_status_amt: float = 0.0, p_status_s: float = 0.0, p_who: int = 0) -> void:
	if count >= CAPACITY:
		overflow += 1
		return
	target[count] = t
	target_id[count] = t_id
	amount[count] = amt
	dtype[count] = d_type
	src[count] = source
	status_amt[count] = p_status_amt
	status_s[count] = p_status_s
	who[count] = p_who
	count += 1


func clear() -> void:
	count = 0
