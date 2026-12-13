# Architecture and GDScript 4 (Godot 4.8)

## 1. Nodes, scenes, instancing

- A **node** is the basic building block. A **scene** is a saved tree of nodes (`.tscn` is text and diffs well;
  `.scn` is binary). A scene can be instanced inside another scene. That is how composition works in Godot:
  a `Gate` scene gets instanced into a `LaneSegment` scene, which is instanced into a `Level`.
- `PackedScene` is the resource form of a scene. `preload("res://x.tscn")` loads at compile time and needs a
  constant path. `load()` runs at runtime. `ResourceLoader.load_threaded_request()` plus
  `load_threaded_get_status()` / `load_threaded_get()` load in the background (use this for level streaming).
- Create an instance with `var g := GATE_SCENE.instantiate() as Gate`, then `add_child(g)`. `_ready` fires
  when the node enters the tree, not when you call `instantiate()`.
- **Editable children** and **inherited scenes** exist, but prefer composition plus `@export` overrides.
  Inherited scenes become fragile when the base scene changes.
- Scene-unique names: in the editor, right-click a node and choose "Access as Unique Name". Then use
  `%Name` in scripts. This keeps working when you reparent the node within the same scene.

## 2. Scene tree lifecycle and order

| Callback | When | Order across the tree |
|---|---|---|
| `_init()` | Object constructed (also when `instantiate()` runs). Exported values are not applied yet. | n/a |
| `_enter_tree()` | Node added to the tree | Top-down (parent before children) |
| `_ready()` | Once, after the node **and all its children** entered the tree | **Bottom-up**: children's `_ready` runs before the parent's |
| `_process(delta)` | Every rendered frame | Tree order (top-down), adjusted by `process_priority` (lower runs first) |
| `_physics_process(delta)` | Every physics tick (fixed `1 / physics_ticks_per_second`) | Tree order, adjusted by `process_physics_priority` |
| `_input` → `_shortcut_input` → `_unhandled_key_input` → `_unhandled_input` | Per input event | **Reverse tree order** (deepest and last child first). GUI `_gui_input` sits between `_input` and `_unhandled_input`. |
| `_exit_tree()` | Node removed | Bottom-up |
| `NOTIFICATION_PREDELETE` | Just before the object is freed | Use it to free server RIDs |

Practical consequences:

- A parent's `_ready` can safely touch its children, because they are already ready. A child should not
  touch its parent in `_ready`. Have the parent call the child's `setup()` instead.
- Within one frame, the engine runs zero or more physics ticks first, then `_process`, then rendering. At low
  fps, several physics ticks run back to back. With physics interpolation on, nodes render at
  `Engine.get_physics_interpolation_fraction()` between ticks.
- `queue_free()` defers deletion to the end of the frame. `free()` is immediate and unsafe while signals
  are being emitted. Check `is_instance_valid(obj)` before you touch anything that may have been freed.
- `process_mode` (`PROCESS_MODE_PAUSABLE`, `WHEN_PAUSED`, `ALWAYS`, `DISABLED`) together with
  `get_tree().paused` gives us pause menus. Set the HUD and pause menu to `ALWAYS`.
- Use `set_process(false)` / `set_physics_process(false)` on pooled or idle nodes.

## 3. Signals

```gdscript
signal health_changed(current: int, max_value: int)

func take_damage(amount: int) -> void:
	_hp = maxi(_hp - amount, 0)
	health_changed.emit(_hp, max_hp)

# Connecting (typed, Callable-based in Godot 4)
func _ready() -> void:
	boss.health_changed.connect(_on_boss_health_changed)
	gate.passed.connect(func(g: Gate, d: GateDef) -> void: warband.apply_gate(d), CONNECT_ONE_SHOT)

func _on_boss_health_changed(current: int, max_value: int) -> void:
	_bar.value = float(current) / max_value
```

- Use `Callable.bind()` to append extra arguments, and `CONNECT_DEFERRED` to run the handler at idle time.
- `await some_signal` suspends a function until the signal is emitted. The function then becomes a coroutine,
  and its caller must `await` it as well if it needs the result.
- Global event bus (autoload `Events`): declare cross-feature signals such as
  `signal run_finished(result: RunResult)`. Use it only for events that cross features. Wire local
  relationships directly.

## 4. Groups

- `add_to_group(&"enemies")`, `get_tree().get_nodes_in_group(&"enemies")`,
  `get_tree().call_group(&"enemies", &"on_time_slow", 0.5)`.
- Good for dozens of nodes (bosses, gates, pickups). Don't use groups for crowd units, which aren't nodes.

## 5. Autoloads (singletons)

- Register them in Project Settings > Globals > Autoload. Each autoload is a node added under `/root`
  before the main scene, and can be accessed by its name.
- Our set: `Events` (signals only), `GameState` (current run and meta progress), `SaveService`,
  `AudioService`. Keep them thin. Gameplay belongs in scenes so tests can instance it.
- An autoload script must not use `class_name` with the same name as the autoload (the names collide).
- Autoloads start up in list order. An autoload's `_ready` may run before the main scene exists.

## 6. GDScript 4 essentials

### Annotations

This is a catalog of common annotations, for illustration only. It is not one valid script, and `@onready`
only works in Node scripts.

```gdscript
@tool                                   # at the top of a script: it also runs in the editor (careful!)
@export var display_name: String = ""
@export_range(1, 999, 1) var hp: int = 10
@export_range(0.0, 20.0, 0.1, "suffix:m/s") var speed: float = 6.0
@export_enum("Melee", "Ranged", "Magic") var role: int = 0
@export var mesh: Mesh
@export_color_no_alpha var tint: Color = Color.WHITE
@export_flags("Fire", "Holy", "Frost") var runes: int = 0
@export_group("Combat")
@export var damage: int = 1
@export_subgroup("Ranged")
@export var range_m: float = 0.0
@export_file("*.tscn") var fx_scene_path: String
@export_storage var _cached_dps: float   # saved but hidden from the inspector

@onready var _anim: AnimationPlayer = $AnimationPlayer   # resolved just before _ready

@warning_ignore("integer_division")                      # must precede its target (a func/var/statement)
func rows_for(count: int, cols: int) -> int:
	return count / cols
```

- `@export_tool_button("Rebuild", "Reload") var rebuild_btn: Callable = _rebuild` (4.4+) adds an inspector
  button to `@tool` scripts.
- `@abstract` (4.5+) on a class or a body-less method. `@static_unload` frees static vars when unused.

### Types and collections

```gdscript
var units: Array[UnitDef] = []
var counts: Dictionary[StringName, int] = {}          # typed dictionaries since 4.4
var positions := PackedVector3Array()                 # contiguous, fastest for hot loops
const LANE_HALF_WIDTH: float = 4.0
enum Role { MELEE, RANGED, MAGIC }
var role: Role = Role.MELEE
```

- Nested typed collections (`Array[Array[int]]`) are not supported. Wrap them in a class or use packed arrays.
- Packed arrays (and `Array` / `Dictionary`) are passed **by reference** to functions. Built-in property
  getters return **copies** (for example, `mesh.get_faces()` or `multimesh.buffer`). Modify the copy and
  then assign it back.
- `is` checks types; `as` casts and returns `null` on failure.
- Integer division between ints truncates and raises a warning. Use `float(a) / b`.
- Static helpers: `static func` and `static var` work on `class_name` scripts.

### Lambdas, callables, variadics

```gdscript
var alive := units.filter(func(u: UnitState) -> bool: return u.hp > 0)
var total_hp: int = units.reduce(func(acc: int, u: UnitState) -> int: return acc + u.hp, 0)
units.sort_custom(func(a: UnitState, b: UnitState) -> bool: return a.z < b.z)

func log_all(prefix: String, ...parts: Array) -> void:   # 4.5+
	print(prefix, " ", " ".join(PackedStringArray(parts.map(func(p: Variant) -> String: return str(p)))))
```

Lambdas capture locals **by value** at creation time, but captured objects and arrays are still
references.

### Coroutines and await

```gdscript
func boss_intro() -> void:
	camera_rig.focus(boss)
	await get_tree().create_timer(1.2, false).timeout  # process_always=false: pauses with the tree
	await boss.play_roar()                           # await another coroutine
	hud.show_boss_bar(boss)

func _on_victory() -> void:
	await boss_outro()          # caller awaits too
	Events.run_finished.emit(result)
```

- If a node is freed while one of its coroutines is waiting, the coroutine silently never resumes.
- Don't use `await` inside `_process` or `_physics_process`. Use state machines or timers instead.
- `await get_tree().process_frame` / `physics_frame` waits exactly one frame or tick.

### Style guide highlights

- Indent with tabs. Leave two blank lines between functions. Keep lines under about 100 characters.
- Write `and` / `or` / `not` rather than `&&` / `||` / `!`.
- Document with `##` comments directly above members. They show up in the editor help.
- Name booleans `is_`, `has_` or `can_`. Name signal handlers `_on_<emitter>_<signal>`.
- Prefer early returns over deep nesting.

## 7. When to leave GDScript

| Situation | Choice |
|---|---|
| Gameplay, UI, glue, level logic | GDScript (typed) |
| A profiled hotspot over ~2 ms per frame in GDScript on a mid-range phone (crowd sim beyond ~2k units, flow fields, big AoE resolution) | First try a better algorithm and packed arrays. Then use a **GDExtension** (C++ via godot-cpp, or Rust via godot-rust) for the inner loop, exposing one `step(delta)` call that works on `PackedFloat32Array`s. |
| A team already fluent in C# | C# is viable on Android and iOS. Note that Godot 4.8 C# needs **.NET 10**, adds app size and startup time, and has no web export. Avoid mixing languages for a small team unless it's needed. |
| Shader-friendly work (crowd animation, sway, dissolve) | Move it to the GPU: vertex shader with `INSTANCE_CUSTOM`, or compute shaders (not on Compatibility) |

## 8. Audio

- **Buses:** in the Audio tab at the bottom of the editor, create `Master` > `Music`, `SFX`, `UI`, `Voice`.
  The layout saves to `default_bus_layout.tres` (set by `audio/buses/default_bus_layout`). Add a Limiter on
  Master and a small Compressor on SFX, because hundreds of hits can stack up and clip.
- Set volume in dB: `AudioServer.set_bus_volume_db(AudioServer.get_bus_index(&"SFX"), linear_to_db(0.8))`.
- Use `AudioStreamPlayer` for non-positional sounds (UI, music) and `AudioStreamPlayer3D` for positional
  ones. In a portrait runner, mostly non-positional plus light panning feels clearer.
- **Pooling SFX:** don't spawn a player per hit. Options:
  - One player with `max_polyphony = 8` playing the same stream repeatedly.
  - `AudioStreamPolyphonic` with `get_stream_playback().play_stream(stream, offset, volume_db, pitch)` to
    mix many streams through one player.
  - `AudioStreamRandomizer` for pitch and volume variation, so repeated sword clanks don't sound robotic.
  - Throttle: cap the same SFX to N per 50 ms, which matters with 300 archers firing.
- Import short SFX as WAV, and music as Ogg Vorbis with loop enabled in the import dock.

```gdscript
extends Node
# Autoload registered as "AudioService" (no class_name, which would clash with the autoload name).
# Throttled, pooled one-shots.

const MAX_PER_WINDOW: int = 4
const WINDOW_MS: int = 50

var _player: AudioStreamPlayer
var _recent: Dictionary[AudioStream, PackedInt64Array] = {}


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.bus = &"SFX"
	_player.stream = AudioStreamPolyphonic.new()
	(_player.stream as AudioStreamPolyphonic).polyphony = 32
	add_child(_player)
	_player.play()


func play_sfx(stream: AudioStream, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var now: int = Time.get_ticks_msec()
	var times: PackedInt64Array = _recent.get(stream, PackedInt64Array())
	var kept := PackedInt64Array()
	for t: int in times:
		if now - t < WINDOW_MS:
			kept.append(t)
	if kept.size() >= MAX_PER_WINDOW:
		return
	kept.append(now)
	_recent[stream] = kept
	var pb := _player.get_stream_playback() as AudioStreamPlaybackPolyphonic
	pb.play_stream(stream, 0.0, volume_db, pitch)
```


## 9. Save data

- `user://` maps to a per-app writable folder: `%APPDATA%/Godot/app_userdata/<name>` on Windows (or a custom
  dir if `application/config/use_custom_user_dir` is set) and app-internal storage on Android and iOS.
  `res://` is **read-only** in exported builds.
- `ConfigFile` (INI-like) suits settings. `FileAccess` with JSON or `store_var` suits progress. Never use
  `ResourceSaver` / `load()` on `.tres` files that players can edit, because Resources can embed scripts and
  run code. Use JSON or `store_var(…, false)` with `full_objects = false`.
- Write atomically (write a temp file, then rename) so a crash or kill mid-save can't corrupt progress.

```gdscript
extends Node
# Autoload "SaveService"

const SAVE_PATH: String = "user://save.json"
const SETTINGS_PATH: String = "user://settings.cfg"
const SAVE_VERSION: int = 1


func save_progress(data: Dictionary) -> Error:
	data["version"] = SAVE_VERSION
	var tmp_path: String = SAVE_PATH + ".tmp"
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(data))
	f.close()
	return DirAccess.rename_absolute(tmp_path, SAVE_PATH)


func load_progress() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var text: String = FileAccess.get_file_as_string(SAVE_PATH)
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return _migrate(parsed as Dictionary)
	push_warning("Save corrupt; starting fresh")
	return {}


func _migrate(d: Dictionary) -> Dictionary:
	var v: int = int(d.get("version", 0))
	# if v < 1: ... upgrade fields ...
	return d


func save_settings(music_db: float, sfx_db: float, haptics: bool) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "music_db", music_db)
	cfg.set_value("audio", "sfx_db", sfx_db)
	cfg.set_value("input", "haptics", haptics)
	cfg.save(SETTINGS_PATH)


func load_settings() -> ConfigFile:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)   # returns an Error; a missing file leaves cfg empty
	return cfg
```

- JSON turns all numbers into floats. Convert back with `int()` when you read them.
- Mobile apps can be killed in the background without warning. Save on
  `NOTIFICATION_APPLICATION_PAUSED` / `NOTIFICATION_APPLICATION_FOCUS_OUT` (handled in `_notification`),
  and on `NOTIFICATION_WM_CLOSE_REQUEST` for desktop.
- Cloud save (Play Games, iCloud) needs plugins. It's out of scope for the prototype.

## 10. Localization basics

- Keep every user-visible string as a key such as `GATE_PROMOTE_FMT`, in `localization/strings.csv`
  (columns: `keys,en,de,es,…`). Importing the CSV generates `.translation` files. Add them under
  Project Settings > Localization > Translations.
- `Control` nodes auto-translate their text when it matches a key (`auto_translate_mode`). In code, use
  `tr(&"KEY")` and `tr_n()` for plurals, and formatting: `tr("GATE_ADD_FMT") % [12, tr("UNIT_MILITIA")]`.
- Switch language with `TranslationServer.set_locale("de")`. Test layout with the pseudolocalization
  settings (`internationalization/pseudolocalization/*`), which 4.8 can preview in the editor.
- Fonts: ship a font with wide glyph coverage (for example Noto Sans), and add fallbacks for CJK if needed.
  Check text expansion (German runs about 30% longer). Gate labels need short keys.

## Sources

- https://docs.godotengine.org/en/stable/getting_started/step_by_step/nodes_and_scenes.html
- https://docs.godotengine.org/en/stable/tutorials/scripting/scene_tree.html
- https://docs.godotengine.org/en/stable/tutorials/scripting/idle_and_physics_processing.html
- https://docs.godotengine.org/en/stable/tutorials/best_practices/scene_organization.html
- https://docs.godotengine.org/en/stable/tutorials/scripting/singletons_autoload.html
- https://docs.godotengine.org/en/stable/getting_started/step_by_step/signals.html
- https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/gdscript_basics.html
- https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/gdscript_exports.html
- https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/static_typing.html
- https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/gdscript_styleguide.html
- https://docs.godotengine.org/en/stable/tutorials/scripting/cpp/about_godot_cpp.html
- https://docs.godotengine.org/en/stable/tutorials/audio/audio_buses.html
- https://docs.godotengine.org/en/stable/classes/class_audiostreampolyphonic.html
- https://docs.godotengine.org/en/stable/tutorials/io/saving_games.html
- https://docs.godotengine.org/en/stable/tutorials/io/data_paths.html
- https://docs.godotengine.org/en/stable/tutorials/i18n/internationalizing_games.html
- https://godotengine.org/releases/4.5/ (abstract classes, variadic args)
- https://godotengine.org/releases/4.8/ (.NET 10 requirement, pseudolocalization preview)
