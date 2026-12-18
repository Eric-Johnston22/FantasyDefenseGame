extends GutTest


func _setup(extra_militia: int) -> Array:
	var sim := GameSim.new(1, load("res://data/runs/greybox_run.tres") as RunDef)
	sim.warband.add_units(1, extra_militia, Vector2.ZERO) # type 1 = militia
	sim.step(InputCommand.make(0, 0))
	var p := CrowdPresenter.new()
	add_child_autofree(p)
	p.setup(sim.warband)
	p.update_view(0.5, sim.elapsed())
	return [sim, p]


func test_one_multimesh_per_type_with_counts() -> void:
	var r := _setup(0)
	var p: CrowdPresenter = r[1]
	assert_eq(p.get_child_count(), 4)
	assert_eq([p.drawn_count(0), p.drawn_count(1), p.drawn_count(2), p.drawn_count(3)], [1, 10, 0, 4])


func test_render_cap() -> void:
	var r := _setup(200)
	var p: CrowdPresenter = r[1]
	var sim: GameSim = r[0]
	assert_eq(sim.warband.count_of(1), 210)
	assert_eq(p.drawn_count(1), mini(210, CrowdPresenter.RENDER_CAP))
