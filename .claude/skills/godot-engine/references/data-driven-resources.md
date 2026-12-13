# Data-driven tuning with custom Resources

All balance numbers for units, gates, enemies, bosses, boons and levels live in `.tres` files under
`res://data/`. Designers tweak them in the Inspector, and they diff cleanly in git. Scripts read them and
never hard-code stats.

## Why Resources (vs JSON or CSV)

- Typed fields, inspector editing (ranges, enums, sub-resources, previews), drag and drop of meshes and
  scenes, and `preload` with static typing.
- A loaded Resource is **cached and shared**. Every `load("res://data/units/militia.tres")` returns the same
  object. That's perfect for read-only definitions, and dangerous if you mutate one (see below).
- Big tables (for example 200 endless-mode waves) can still come from CSV or JSON via an import or a tool
  script that **generates** `.tres` files. Keep the runtime path Resource-based.

## Definition classes (`res://data/defs/`)

```gdscript
# unit_def.gd
class_name UnitDef
extends Resource
## Static definition of a warband unit type. Never mutate at runtime.

enum Role { MELEE, RANGED, MAGIC }

@export var id: StringName = &""
@export var display_name_key: String = ""          # localization key
@export var role: Role = Role.MELEE
@export_range(1, 9999) var max_hp: int = 10
@export_range(0, 999) var damage: int = 2
@export_range(0.1, 10.0, 0.05, "suffix:s") var attack_interval: float = 1.0
@export_range(0.0, 40.0, 0.5, "suffix:m") var attack_range: float = 1.2
@export_range(0.0, 3.0, 0.05, "suffix:m") var radius: float = 0.35
@export var can_hit_air: bool = false
@export var promotes_to: UnitDef                    # Militia -> Knight
@export_group("Visuals")
@export var mesh: Mesh                              # used by the crowd MultiMesh
@export var lod_mesh: Mesh
@export var tint: Color = Color.WHITE
```

```gdscript
# gate_def.gd
class_name GateDef
extends Resource

enum Op { ADD, SUBTRACT, MULTIPLY, PROMOTE, RUNE }

@export var op: Op = Op.ADD
@export var unit: UnitDef                 # target type for ADD/MULTIPLY/PROMOTE (null = all)
@export var amount: float = 1.0           # +12, x2, -8
@export var rune: RuneDef                 # for Op.RUNE
@export var cursed: bool = false          # can flip when shot
@export var flip_to: GateDef              # what it becomes when cleansed
@export var color: Color = Color(0.3, 0.6, 1.0)


func display_text() -> String:
	match op:
		Op.ADD:
			return "+%d" % int(amount)
		Op.SUBTRACT:
			return "-%d" % int(amount)
		Op.MULTIPLY:
			return "x%s" % str(amount)
		Op.PROMOTE:
			return "PROMOTE"
		Op.RUNE:
			return rune.id if rune else "RUNE"
	return "?"
```

```gdscript
# rune_def.gd
class_name RuneDef
extends Resource

enum Element { FIRE, HOLY, FROST, LIGHTNING }

@export var id: String = ""
@export var element: Element = Element.FIRE
@export var applies_to_roles: Array[UnitDef.Role] = [UnitDef.Role.RANGED]
@export var bonus_damage_pct: float = 0.25
```

```gdscript
# enemy_def.gd
class_name EnemyDef
extends Resource

enum Trait { NONE = 0, FLYING = 1, REGEN = 2, REASSEMBLE = 4, SHIELD_FRONT = 8, CONVERTS = 16 }

@export var id: StringName
@export var max_hp: int = 5
@export var damage: int = 1
@export var speed: float = 3.0
@export_flags("Flying", "Regen", "Reassemble", "ShieldFront", "Converts") var traits: int = 0
@export var weak_to: Array[RuneDef.Element] = []    # e.g. skeletons: [HOLY, FIRE]
@export var regen_per_sec: float = 0.0
@export var mesh: Mesh


func has_trait(t: Trait) -> bool:
	return (traits & t) != 0
```

```gdscript
# level_def.gd
class_name LevelDef
extends Resource

@export var realm: StringName = &"elven_forest"
@export var segments: Array[SegmentDef] = []
@export var boss_scene: PackedScene
@export var starting_units: Dictionary[UnitDef, int] = {}
@export var run_seed: int = 0                       # 0 = random; daily run sets this
```

```gdscript
# segment_def.gd
class_name SegmentDef
extends Resource

@export var length_m: float = 120.0
@export var gate_pairs: Array[GatePairDef] = []
@export var waves: Array[WaveDef] = []
```

`GatePairDef` (left/right `GateDef` plus `z_offset`) and `WaveDef` (`enemy: EnemyDef`, `count: int`,
`z_offset: float`, `formation: StringName`) follow the same pattern.

Notes:

- Typed arrays of enums (`Array[UnitDef.Role]`) and typed dictionaries with Resource keys work in the
  inspector in 4.4+.
- Mark a field you want hidden but still saved with `@export_storage`.
- Use `@export_custom(PROPERTY_HINT_..., "...")` for rare hints.
- A Resource script must have a `class_name` (or be referenced by path) for typed `@export var x: UnitDef`
  fields to show the right picker.
- Since Godot 4.x, sub-resources can be "Local to Scene" (`resource_local_to_scene = true`). Each scene
  instance then gets its own copy, which is handy for per-gate overrides.

## Runtime state is separate

Definitions are immutable. Runtime state lives in plain arrays (the crowd) or in small `RefCounted` objects.

```gdscript
class_name BossState
extends RefCounted

var def: EnemyDef
var hp: int
var burned: bool = false


func _init(d: EnemyDef) -> void:
	def = d
	hp = d.max_hp
```

If you must tweak a definition for one run (for example a boon gives archers +20% damage), clone it:

```gdscript
var buffed: UnitDef = archer_def.duplicate() as UnitDef   # shallow; use duplicate(true) for sub-resources
buffed.damage = int(buffed.damage * 1.2)
```

Better still: keep modifiers in a `RunModifiers` object and compute the effective stat at use time:
`effective_damage = def.damage * mods.damage_mult(def.role)`. That keeps balance in one place and makes
the codebase easy to test.

## Registries and lookup

Saves and network data refer to definitions by `id`, never by path. Build a registry at startup:

```gdscript
# autoload "Defs" (no class_name)
extends Node

const UNIT_DIR: String = "res://data/units/"
var units: Dictionary[StringName, UnitDef] = {}


func _ready() -> void:
	for file: String in ResourceLoader.list_directory(UNIT_DIR):
		if file.ends_with(".tres"):
			var u := load(UNIT_DIR + file) as UnitDef
			if u != null:
				units[u.id] = u
```

- In exported builds, `.tres` files may be remapped or converted to binary. `DirAccess.get_files_at()` can
  then list `.remap` names, so use `ResourceLoader.list_directory()` (4.4+), which handles remaps.
  Alternatively, keep an explicit `@export var all_units: Array[UnitDef]` on a `DefsCatalog.tres`. That is
  the most robust option and needs no directory scanning, so it's the **recommended** way for shipping.

## Editor tooling

- An `@tool` script on a Resource can validate data in `_validate_property` or raise warnings. For node
  scripts, override `_get_configuration_warnings()` to show a warning triangle in the scene dock.
- Write a small `EditorScript` (File > Run in the script editor) to bulk-generate or rebalance `.tres`
  files. Save with `ResourceSaver.save(res, path)`.

```gdscript
@tool
extends EditorScript
# Bulk-generate gates from a CSV (keys: name,op,amount,unit_id)

func _run() -> void:
	var f := FileAccess.open("res://data/source/gates.csv", FileAccess.READ)
	f.get_csv_line()  # skip header
	while not f.eof_reached():
		var row: PackedStringArray = f.get_csv_line()
		if row.size() < 4:
			continue
		var g := GateDef.new()
		g.op = GateDef.Op.get(row[1].to_upper(), GateDef.Op.ADD)
		g.amount = row[2].to_float()
		g.unit = load("res://data/units/%s.tres" % row[3]) as UnitDef
		ResourceSaver.save(g, "res://data/gates/%s.tres" % row[0])
```

## Tuning loop for "find the fun"

1. Keep all prototype numbers in `.tres` files from day one, even greybox ones.
2. Add a debug hotkey (or a user arg read with `OS.get_cmdline_user_args()`) that reloads definitions:
   `ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE)`.
3. Seeded runs (`rng.seed = level.run_seed` on a `RandomNumberGenerator`) make balance changes comparable, and the daily
   seeded run comes almost for free.

## Sources

- https://docs.godotengine.org/en/stable/tutorials/scripting/resources.html
- https://docs.godotengine.org/en/stable/classes/class_resource.html
- https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/gdscript_exports.html
- https://docs.godotengine.org/en/stable/classes/class_resourceloader.html
- https://docs.godotengine.org/en/stable/classes/class_resourcesaver.html
- https://docs.godotengine.org/en/stable/classes/class_editorscript.html
- https://docs.godotengine.org/en/stable/tutorials/plugins/running_code_in_the_editor.html
- https://docs.godotengine.org/en/stable/tutorials/io/saving_games.html (why not to load untrusted .tres)
