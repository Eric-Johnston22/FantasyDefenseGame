extends SceneTree
## Headless balance bots (G26): plays the siege with several bot policies over many seeds and
## writes the metrics (G25, core/sim_metrics.gd) for every run, plus CSV tables and a summary
## report, to <repo>/metrics/<tag>/ (git-ignored; copy the report into docs/balance/ to keep it).
##
##   Godot_console.exe --headless --path game --script res://tools/bot_runner.gd -- [--seeds 8]
##       [--policies smart,towers,soldiers,fire,first] [--tag name] [--no-json]
##
## Policies (card picks; all but "first" use Brace / Volley / Charge and sound the retreat when the
## vanguard is down to RETREAT_AT soldiers):
##   smart    counters the next wave: ballista for engines and big enemies, Fire Arrows for trolls
##            and engines, Blessed Blades for skeletons, Masons when the wall is low, else towers,
##            then Frost Arrows, then soldiers; two towers on the standing wall, the rest on the next
##   towers   towers first, then soldiers, then runes
##   soldiers soldiers first, then towers, then runes
##   fire     runes first, then towers, then soldiers
##   first    always the first card, no abilities, never retreats (the floor)
##
## --tweak "target.property=value;..." changes data for this batch only (nothing is saved), to
## measure what a lever is worth before editing the .tres files. Targets: `config`, or the id of an
## enemy, unit, tower or card. Values are Godot literals, e.g.
##   --tweak "skeleton.reassemble_chance=0.5;config.ring_hp=PackedInt32Array(1200,1500,1800)"

const RUN_PATH := "res://data/runs/siege_run.tres"
const RETREAT_AT: int = 30
const MAX_TICKS: int = 30 * 60 * 40 # 40 minutes of siege: a stuck run ends as "timeout"

var _seeds: int = 8
var _policies: PackedStringArray = ["smart", "towers", "soldiers", "fire", "first"]
var _tag: String = ""
var _json: bool = true
var _out: String = ""
var _tweaks: String = ""


func _init() -> void:
	_parse_args()
	var run: RunDef = load(RUN_PATH)
	_apply_tweaks(run)
	if _tag.is_empty():
		_tag = Time.get_datetime_string_from_system().replace(":", "-")
	_out = ProjectSettings.globalize_path("res://").path_join("../metrics").simplify_path().path_join(_tag)
	DirAccess.make_dir_recursive_absolute(_out.path_join("runs"))
	var results: Array[Dictionary] = []
	var t0: int = Time.get_ticks_msec()
	for policy in _policies:
		for s in _seeds:
			var r := _play(run, policy, 1000 + s)
			results.append(r)
			print("%-9s seed %d: %s at wave %d (%d s sim)" % [policy, 1000 + s, r.result, r.wave, r.ticks / 30])
	_write_tables(results)
	var report := _report(results)
	_write(_out.path_join("report.md"), report)
	print("\n" + report)
	print("bot_runner: %d runs in %.1f s -> %s" % [results.size(), (Time.get_ticks_msec() - t0) / 1000.0, _out])
	quit()


func _parse_args() -> void:
	var a := OS.get_cmdline_user_args()
	var i := 0
	while i < a.size():
		match a[i]:
			"--seeds":
				i += 1
				_seeds = int(a[i])
			"--policies":
				i += 1
				_policies = a[i].split(",")
			"--tag":
				i += 1
				_tag = a[i]
			"--no-json":
				_json = false
			"--tweak":
				i += 1
				_tweaks = a[i]
		i += 1


## Applies --tweak to the loaded (cached) resources; the files on disk are untouched.
func _apply_tweaks(run: RunDef) -> void:
	if _tweaks.is_empty():
		return
	var by_id: Dictionary = {"config": run.config}
	# Cards first: a card and its tower share an id (ballista), and the tower should win. A card is
	# still reachable as card:<id>.
	for dir in ["cards", "runes", "units", "enemies", "towers"]:
		for f in DirAccess.get_files_at("res://data/" + dir):
			if f.ends_with(".tres"):
				var r: Resource = load("res://data/%s/%s" % [dir, f])
				by_id[String(r.get("id"))] = r
				if dir == "cards":
					by_id["card:" + String(r.get("id"))] = r
	for t in _tweaks.split(";", false):
		var eq: int = t.find("=")
		var lhs: String = t.substr(0, eq).strip_edges()
		var dot: int = lhs.find(".")
		var target: String = lhs.substr(0, dot)
		var prop: String = lhs.substr(dot + 1)
		var value: Variant = str_to_var(t.substr(eq + 1).strip_edges())
		if not by_id.has(target) or not prop in by_id[target]:
			printerr("tweak: no %s.%s" % [target, prop])
			quit(1)
			return
		by_id[target].set(prop, value)
		print("tweak: %s.%s = %s" % [target, prop, str(by_id[target].get(prop))])


# --- Playing -------------------------------------------------------------------------------------

func _play(run: RunDef, policy: String, seed_value: int) -> Dictionary:
	var sim := GameSim.new(seed_value, run)
	var d := sim.director
	while d.phase != WaveDirector.Phase.WON and d.phase != WaveDirector.Phase.LOST and sim.tick < MAX_TICKS:
		var c := InputCommand.make(sim.tick, 0, _ability(sim, policy))
		match d.phase:
			WaveDirector.Phase.BUILD:
				c.build = InputCommand.build_value(_pick(sim, policy), _spot(sim) if policy == "smart" else InputCommand.NO_SPOT)
			WaveDirector.Phase.PREP:
				c.build = InputCommand.READY
		sim.step(c)
	var result := "won" if d.phase == WaveDirector.Phase.WON else ("lost" if d.phase == WaveDirector.Phase.LOST else "timeout")
	var m := sim.metrics.to_dict()
	m["policy"] = policy
	m["seed"] = seed_value
	m["result"] = result
	m["wave"] = d.wave + 1
	m["ticks"] = sim.tick
	m["picks"] = Array(d.picked).map(func(k: int) -> String: return String(run.card_pool[k].id))
	if _json:
		_write(_out.path_join("runs/%s_%d.json" % [policy, seed_value]), JSON.stringify(m, "\t"))
	return m


func _ability(sim: GameSim, policy: String) -> int:
	if policy == "first" or sim.director.phase != WaveDirector.Phase.FIGHT:
		return InputCommand.NO_ABILITY
	var c := sim.combat
	if sim.vanguard == GameSim.Vanguard.HOLDING:
		if sim.warband.field_count() <= RETREAT_AT:
			return InputCommand.ABILITY_RETREAT
		if c.charge_cooldown <= 0.0 and c.enemies_on_army >= 6:
			return InputCommand.ABILITY_CHARGE
		if c.brace_cooldown <= 0.0 and c.brace_t <= 0.0 and c.enemies_on_army >= 20:
			return InputCommand.ABILITY_BRACE
	if c.volley_cooldown <= 0.0 and c.volley_t <= 0.0 and _enemies_near(sim, 26.0) >= 15:
		return InputCommand.ABILITY_VOLLEY
	return InputCommand.NO_ABILITY


func _enemies_near(sim: GameSim, metres: float) -> int:
	var h := sim.horde
	var z: float = sim.fortress.standing_z() - metres
	var n: int = 0
	for e in h.count:
		if h.ustate[e] == Horde.UState.ALIVE and h.pos[e].y > z:
			n += 1
	return n


func _pick(sim: GameSim, policy: String) -> int:
	var d := sim.director
	var E := CardDef.Effect
	match policy:
		"first":
			return 0
		"towers":
			return _first_of(sim, [E.TOWER, E.ADD_UNITS, E.PROMOTE, E.RUNE, E.MASONS])
		"soldiers":
			return _first_of(sim, [E.ADD_UNITS, E.PROMOTE, E.TOWER, E.RUNE, E.MASONS])
		"fire":
			return _first_of(sim, [E.RUNE, E.TOWER, E.ADD_UNITS, E.PROMOTE, E.MASONS])
	# smart: counter what's coming.
	var next := d.current_wave()
	var engines := false
	var big := false
	var trolls := false
	var skeletons := false
	for part in next.parts:
		for g in part.groups:
			if g.enemy.has_trait(EnemyDef.Trait.REASSEMBLE):
				skeletons = true
			if g.enemy.siege != EnemyDef.Siege.NONE:
				engines = true
			if g.enemy.armor_type == DamageTable.Armor.HEAVY:
				big = true
			if g.enemy.regen_per_sec > 0.0:
				trolls = true
	var f := sim.fortress
	var wall_low: bool = f.hp[f.ring] < f.max_hp[f.ring] * 0.6
	var want: Array[StringName] = []
	if wall_low:
		want.append(&"masons")
	if engines or big:
		want.append(&"ballista")
	var ranged_free: bool = sim.runes_by_role[UnitDef.Role.RANGED] == null
	if (trolls or engines) and ranged_free:
		want.append(&"fire_arrows")
	if skeletons and sim.runes_by_role[UnitDef.Role.MELEE] == null:
		want.append(&"blessed_blades")
	want.append_array([&"archer_tower", &"ballista"])
	if ranged_free:
		want.append_array([&"frost_arrows", &"fire_arrows"])
	if sim.runes_by_role[UnitDef.Role.MELEE] == null:
		want.append(&"blessed_blades")
	want.append_array([&"knights_hall", &"archer_company", &"militia_muster", &"masons"])
	for id in want:
		for k in d.offer.size():
			if sim.run.card_pool[d.offer[k]].id == id:
				return k
	return 0


## Smart tower placement: two on the standing wall, then the next wall in (they outlive the first).
func _spot(sim: GameSim) -> int:
	var f := sim.fortress
	var on_front: int = 0
	for s in f.spot_pos.size():
		if f.spot_tower[s] != null and f.spot_ring[s] == f.ring:
			on_front += 1
	var want_ring: int = f.ring if on_front < 2 else f.ring + 1
	for r in [want_ring, f.ring, f.ring + 1, f.ring + 2]:
		for s in f.spot_pos.size():
			if f.spot_ring[s] == r and f.spot_tower[s] == null and f.spot_alive(s):
				return s
	return InputCommand.NO_SPOT


func _first_of(sim: GameSim, order: Array) -> int:
	var d := sim.director
	for eff in order:
		for k in d.offer.size():
			if sim.run.card_pool[d.offer[k]].effect == eff:
				return k
	return 0


# --- Output --------------------------------------------------------------------------------------

func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _csv(path: String, rows: Array, cols: Array) -> void:
	var lines := PackedStringArray([",".join(cols)])
	for r: Dictionary in rows:
		var cells := PackedStringArray()
		for c in cols:
			cells.append(str(r.get(c, "")))
		lines.append(",".join(cells))
	_write(path, "\n".join(lines) + "\n")


func _write_tables(results: Array[Dictionary]) -> void:
	var runs: Array = []
	var dealt: Array = []
	var taken: Array = []
	var walls: Array = []
	var enemies: Array = []
	for r in results:
		runs.append({"policy": r.policy, "seed": r.seed, "result": r.result, "wave": r.wave,
			"seconds": r.ticks / 30, "picks": " ".join(r.picks)})
		for key in ["dealt", "taken", "walls", "enemies"]:
			for row: Dictionary in r[key]:
				var x := row.duplicate()
				x["policy"] = r.policy
				x["seed"] = r.seed
				match key:
					"dealt": dealt.append(x)
					"taken": taken.append(x)
					"walls": walls.append(x)
					"enemies": enemies.append(x)
	_csv(_out.path_join("runs.csv"), runs, ["policy", "seed", "result", "wave", "seconds", "picks"])
	var dmg_cols := ["policy", "seed", "wave", "source", "target", "damage", "overkill", "hits", "kills"]
	_csv(_out.path_join("dealt.csv"), dealt, dmg_cols)
	_csv(_out.path_join("taken.csv"), taken, dmg_cols)
	_csv(_out.path_join("walls.csv"), walls, ["policy", "seed", "wave", "source", "damage", "hits"])
	_csv(_out.path_join("enemies.csv"), enemies, ["policy", "seed", "wave", "enemy", "spawned", "collapses", "healed", "escaped"])


## Sums `field` of rows grouped by the given keys, divided by `runs` (an average per run).
static func _group(rows_by_run: Array, keys: Array, field: String, runs: int) -> Dictionary:
	var out: Dictionary = {}
	for rows: Array in rows_by_run:
		for row: Dictionary in rows:
			var k: String = "|".join(keys.map(func(c: String) -> String: return str(row.get(c, ""))))
			out[k] = float(out.get(k, 0.0)) + float(row.get(field, 0.0)) / maxf(1.0, float(runs))
	return out


static func _top(d: Dictionary, prefix: String, n: int) -> Array:
	var items: Array = []
	for k: String in d:
		if k.begins_with(prefix) and absf(d[k]) >= 0.5:
			items.append([k.substr(prefix.length()), d[k]])
	items.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	return items.slice(0, n)


func _report(results: Array[Dictionary]) -> String:
	var L := PackedStringArray()
	L.append("# Bot balance report: %s" % _tag)
	L.append("")
	L.append("%d seeds per policy. Targets (greybox-plan): run 1 win 30-45%%, reach the last wave 70%%." % _seeds)
	if not _tweaks.is_empty():
		L.append("")
		L.append("Tweaks for this batch: `%s`" % _tweaks)
	L.append("")
	L.append("## Results by policy")
	L.append("")
	L.append("| Policy | Wins | Reached wave (each run) | Avg wave |")
	L.append("|---|---|---|---|")
	var waves_total: int = 0
	for r in results:
		waves_total = maxi(waves_total, r.wave)
	for p in _policies:
		var mine := results.filter(func(r: Dictionary) -> bool: return r.policy == p)
		var wins := mine.filter(func(r: Dictionary) -> bool: return r.result == "won").size()
		var reached := mine.map(func(r: Dictionary) -> int: return r.wave)
		var avg: float = 0.0
		for w: int in reached:
			avg += float(w) / mine.size()
		L.append("| %s | %d/%d | %s | %.1f |" % [p, wins, mine.size(), str(reached), avg])
	# Per wave, over every run that played that wave (all policies but "first").
	var played := results.filter(func(r: Dictionary) -> bool: return r.policy != "first")
	var n: int = played.size()
	L.append("")
	L.append("## Where runs die (all policies but `first`)")
	L.append("")
	var deaths: Dictionary = {}
	for r in played:
		if r.result != "won":
			deaths[r.wave] = int(deaths.get(r.wave, 0)) + 1
	var dk := deaths.keys()
	dk.sort()
	for w in dk:
		L.append("- wave %d: %d of %d runs end here" % [w, deaths[w], n])
	var walls := _group(played.map(func(r: Dictionary) -> Array: return r.walls), ["wave", "source"], "damage", n)
	var dealt := _group(played.map(func(r: Dictionary) -> Array: return r.dealt), ["wave", "source"], "damage", n)
	var kills := _group(played.map(func(r: Dictionary) -> Array: return r.dealt), ["wave", "source"], "kills", n)
	var vs := _group(played.map(func(r: Dictionary) -> Array: return r.dealt), ["wave", "target"], "damage", n)
	var lost := _group(played.map(func(r: Dictionary) -> Array: return r.taken), ["wave", "target"], "kills", n)
	var killers := _group(played.map(func(r: Dictionary) -> Array: return r.taken), ["wave", "source"], "kills", n)
	var spawned := _group(played.map(func(r: Dictionary) -> Array: return r.enemies), ["wave", "enemy"], "spawned", n)
	var healed := _group(played.map(func(r: Dictionary) -> Array: return r.enemies), ["wave", "enemy"], "healed", n)
	var collapsed := _group(played.map(func(r: Dictionary) -> Array: return r.enemies), ["wave", "enemy"], "collapses", n)
	L.append("")
	L.append("## Per wave (average per run, all policies but `first`)")
	for w in range(1, waves_total + 1):
		var pre := "%d|" % w
		L.append("")
		L.append("### Wave %d" % w)
		L.append("- **Wall damage by source:** %s" % _fmt(_top(walls, pre, 8)))
		L.append("- **Damage dealt by source:** %s" % _fmt(_top(dealt, pre, 10)))
		L.append("- **Kills by source:** %s" % _fmt(_top(kills, pre, 10)))
		L.append("- **Damage taken by enemy type:** %s" % _fmt(_top(vs, pre, 10)))
		L.append("- **Soldiers lost by type:** %s" % _fmt(_top(lost, pre, 8)))
		L.append("- **Soldiers killed by:** %s" % _fmt(_top(killers, pre, 8)))
		L.append("- **Spawned:** %s" % _fmt(_top(spawned, pre, 10)))
		var extra := []
		for t in _top(healed, pre, 5):
			extra.append("%s healed %.0f" % t)
		for t in _top(collapsed, pre, 5):
			extra.append("%s collapsed %.1f" % t)
		if not extra.is_empty():
			L.append("- **Regen / reassembly:** %s" % ", ".join(extra))
	# Ring falls: when (seconds into the wave) and the wall's state.
	L.append("")
	L.append("## Ring falls (first 12)")
	L.append("")
	var shown: int = 0
	for r in played:
		for s: Dictionary in r.snapshots:
			if s.label == "ring_fell" and shown < 12:
				shown += 1
				L.append("- %s seed %d, wave %d at %ds: ring %d down; vanguard %s; units %s; enemies alive %d; towers %s" % [
					r.policy, r.seed, s.wave, s.tick / 30, s.ring - 1, s.vanguard, str(s.units), s.enemies_alive, str(s.towers)])
	return "\n".join(L) + "\n"


static func _fmt(items: Array) -> String:
	if items.is_empty():
		return "none"
	return ", ".join(items.map(func(t: Array) -> String: return "%s %.0f" % [t[0], t[1]]))
