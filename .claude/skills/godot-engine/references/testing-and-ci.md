# Testing and CI

The most valuable things to test here are pure logic: gate math, crowd sim invariants, the spatial grid,
damage and counter rules (holy vs skeletons, fire vs trolls), save migration and seeded level
generation. Keep that logic in `core/` and in `RefCounted` classes so tests don't need scenes. Test
scenes lightly (smoke tests: instance, step N frames, assert no errors).

## 1. Pick one framework

| | **GUT** (bitwes/Gut) | **gdUnit4** (godot-gdunit-labs/gdUnit4) |
|---|---|---|
| Latest (Dec 2026) | **v9.7.1** (Jul 2026, the 9.7.x line is for Godot 4.7+; **installed in this project**). v9.6.1 is the Godot 4.6 line | v6.2.3 (Nov 2026; 6.x requires Godot 4.5+) |
| Style | `extends GutTest`, `assert_eq`, `assert_true`, doubles, stubs, `watch_signals`, parameterized tests | `extends GdUnitTestSuite`, fluent `assert_that(x).is_equal(y)`, scene runner (simulate input and frames), mocks, spies, fuzzers, C# support |
| CLI | `addons/gut/gut_cmdln.gd` | `addons/gdUnit4/runtest.sh` / `runtest.cmd` |
| CI | Plain `godot --headless` command | Official GitHub Action `godot-gdunit-labs/gdUnit4-action@v1` |
| Pick if | You want the simplest setup and widely documented examples | You want input-simulation scene tests and an off-the-shelf CI action |

**Default for this project: GUT.** It's simple and the tests are mostly pure logic. Before upgrading
Godot, confirm the framework has a release for that minor version. GUT releases track Godot minors (9.6
→ 4.6). If no 4.8 build exists yet, either stay on the matching Godot minor or try the latest GUT on 4.8
and pin it once it works.

Install from AssetLib (or copy into `res://addons/gut/`) and enable it in Project Settings > Plugins.

## 2. GUT examples

`res://tests/unit/test_spatial_grid.gd`:

```gdscript
extends GutTest

var grid: SpatialGrid
var out := PackedInt32Array()


func before_each() -> void:
	grid = SpatialGrid.new(1.0, 16, 16)
	out.resize(64)


func test_query_finds_close_items_only() -> void:
	var pts := PackedVector3Array([Vector3(0, 0, 0), Vector3(0.5, 0, 0.2), Vector3(6, 0, 6)])
	grid.rebuild(pts, pts.size(), Vector3.ZERO)
	var n: int = grid.query(Vector3.ZERO, 0.9, out)
	var found: Array[int] = []
	for i in n:
		found.append(out[i])
	assert_has(found, 0)
	assert_has(found, 1)
	assert_does_not_have(found, 2)


func test_nearest_respects_radius() -> void:
	var pts := PackedVector3Array([Vector3(3, 0, 0), Vector3(1, 0, 0)])
	grid.rebuild(pts, pts.size(), Vector3.ZERO)
	assert_eq(grid.nearest(Vector3.ZERO, 2.0, pts), 1)
	assert_eq(grid.nearest(Vector3.ZERO, 0.5, pts), -1)
```

`res://tests/unit/test_crowd_sim.gd`:

```gdscript
extends GutTest

var militia: UnitDef
var archer: UnitDef


func before_each() -> void:
	militia = UnitDef.new()
	militia.max_hp = 10
	militia.role = UnitDef.Role.MELEE
	archer = UnitDef.new()
	archer.max_hp = 6
	archer.role = UnitDef.Role.RANGED


func test_spawn_respects_capacity() -> void:
	var sim := CrowdSim.new(10, [militia, archer] as Array[UnitDef])
	assert_eq(sim.spawn(0, 25, Vector3.ZERO), 10)
	assert_eq(sim.count, 10)


func test_kill_swaps_last_into_slot() -> void:
	var sim := CrowdSim.new(8, [militia, archer] as Array[UnitDef])
	sim.spawn(0, 3, Vector3.ZERO)
	sim.spawn(1, 1, Vector3.ZERO)
	sim.kill(0)
	assert_eq(sim.count, 3)
	assert_eq(sim.type_id[0], 1, "last unit (archer) moved into slot 0")


func test_melee_forms_in_front_of_ranged() -> void:
	var sim := CrowdSim.new(64, [militia, archer] as Array[UnitDef])
	sim.spawn(1, 10, Vector3.ZERO)
	sim.spawn(0, 10, Vector3.ZERO)
	for i in 120:
		sim.step(1.0 / 60.0, Vector3.ZERO)
	var melee_z: float = 0.0
	var ranged_z: float = 0.0
	for i in sim.count:
		if sim.type_id[i] == 0:
			melee_z += sim.pos[i].z
		else:
			ranged_z += sim.pos[i].z
	assert_lt(melee_z / 10.0, ranged_z / 10.0, "melee average z is further forward (-Z)")


func test_gate_signal_emitted() -> void:
	var gate_def := GateDef.new()
	gate_def.op = GateDef.Op.ADD
	gate_def.amount = 12
	assert_eq(gate_def.display_text(), "+12")
```

Useful GUT features: `watch_signals(obj)` + `assert_signal_emitted(obj, "passed")`,
`add_child_autofree(node)` / `autofree(obj)` for cleanup, `double()` / `stub()` for fakes,
`await wait_physics_frames(10)` (newer GUT) or `await wait_frames(10)` for scene tests,
and parameterized tests with `params = use_parameters([...])`.

`.gutconfig.json` at the project root:

```json
{
  "dirs": ["res://tests/unit", "res://tests/integration"],
  "include_subdirs": true,
  "prefix": "test_",
  "suffix": ".gd",
  "should_exit": true,
  "junit_xml_file": "user://gut_junit.xml",
  "log_level": 1
}
```

## 3. Headless runs (local and CI)

```bash
# 1. Import assets once (fresh checkout / CI has no .godot/ cache)
godot --headless --path . --import

# 2a. GUT
godot --headless --path . -s addons/gut/gut_cmdln.gd -gconfig=res://.gutconfig.json -gexit

# 2b. gdUnit4 (Linux/macOS; use runtest.cmd on Windows)
GODOT_BIN=/path/to/godot ./addons/gdUnit4/runtest.sh --add res://tests

# 3. Export builds (preset names from export_presets.cfg)
godot --headless --path . --export-release "Windows Desktop" build/win/warband.exe
godot --headless --path . --export-debug   "Android" build/android/warband-debug.apk
godot --headless --path . --export-release "Android" build/android/warband.aab
```

- `--headless` uses the dummy renderer and audio driver, so it works on CI machines without a GPU. Rendering
  can't be tested this way, but all logic can. Note: MultiMesh buffers, instance colors and custom data read back
  as identity/zero under the dummy renderer, so tests that read rendering data back need `--rendering-method mobile`
  without `--headless` (or a GPU on CI).
- On Windows, use the `_console.exe` build (for example `Godot_v4.x-stable_win64_console.exe`) so output
  and exit codes reach the terminal.
- A non-zero exit code means failures. GUT exits with code 1 on failures when `-gexit` / `should_exit`
  is used.
- Script parse errors make Godot print errors but may not fail the run. Grep the log for
  `SCRIPT ERROR` / `Parse Error` and fail the job if any are found.
- A quick syntax check of a single script: `godot --headless --check-only -s res://path/script.gd`. Note
  that `--check-only` needs `-s`, and global `class_name`s resolve only after an import.

## 4. CI workflow (GitHub Actions example)

```yaml
name: ci
on: [push, pull_request]

env:
  GODOT_VERSION: "4.8"          # match the project's pinned version
  GODOT_STATUS: "stable"

jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with: { lfs: true }
      - name: Install Godot
        run: |
          set -e
          URL="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-${GODOT_STATUS}/Godot_v${GODOT_VERSION}-${GODOT_STATUS}_linux.x86_64.zip"
          curl -fsSL "$URL" -o godot.zip
          unzip -q godot.zip
          mv Godot_v${GODOT_VERSION}-${GODOT_STATUS}_linux.x86_64 /usr/local/bin/godot
      - name: Import
        run: godot --headless --path . --import 2>&1 | tee import.log
      - name: Unit tests (GUT)
        run: |
          godot --headless --path . -s addons/gut/gut_cmdln.gd -gconfig=res://.gutconfig.json -gexit 2>&1 | tee test.log
          ! grep -E "SCRIPT ERROR|Parse Error" test.log import.log

  export-android:
    needs: test
    if: github.ref == 'refs/heads/main'
    runs-on: ubuntu-latest
    env:
      GODOT_ANDROID_KEYSTORE_RELEASE_PATH: ${{ github.workspace }}/release.keystore
      GODOT_ANDROID_KEYSTORE_RELEASE_USER: ${{ secrets.ANDROID_KEY_ALIAS }}
      GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD: ${{ secrets.ANDROID_KEY_PASSWORD }}
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-java@v4
        with: { distribution: temurin, java-version: "17" }
      - uses: android-actions/setup-android@v3
      # Install Godot (as above), then export templates:
      #   download Godot_v${GODOT_VERSION}-${GODOT_STATUS}_export_templates.tpz
      #   unzip into ~/.local/share/godot/export_templates/${GODOT_VERSION}.${GODOT_STATUS}/
      - name: Decode keystore
        run: echo "${{ secrets.ANDROID_KEYSTORE_B64 }}" | base64 -d > release.keystore
      - name: Export AAB
        run: |
          godot --headless --path . --import
          mkdir -p build/android
          godot --headless --path . --export-release "Android" build/android/warband.aab
      - uses: actions/upload-artifact@v4
        with: { name: android-aab, path: build/android/warband.aab }
```

- The export template folder name is `<version>.<status>` (for example `4.8.stable`). On Linux it lives
  in `~/.local/share/godot/export_templates/`.
- Community alternatives: the `barichello/godot-ci` Docker images (Godot + templates + Android SDK
  preinstalled) and the `chickensoft-games/setup-godot` action. Check that they've published the pinned
  version.
- gdUnit4 users can replace the test step with:

```yaml
      - uses: godot-gdunit-labs/gdUnit4-action@v1
        with:
          godot-version: "4.8"
          paths: "res://tests"
          timeout: 10
```

- iOS builds need a macOS runner with Xcode: export the Xcode project headless, then use `xcodebuild
  archive` + `-exportArchive` with signing secrets. Leave this until the iOS milestone.
- Cache `.godot/imported` between runs keyed on a hash of `**/*.import`, to speed up imports.

## 5. What to automate first (greybox milestone)

1. Gate math table test: for each `GateDef` in `res://data/gates/`, the result army composition is as
   expected (parameterized).
2. Crowd sim invariants: count never exceeds capacity, no NaN positions after 1000 steps with random
   spawns and kills, and formation ordering.
3. Seeded level generation is deterministic: the same seed gives the same gate and wave list.
4. Save round-trip plus migration from version 0 fixtures in `res://tests/fixtures/`.
5. A smoke scene test: instance `level.tscn`, run 300 physics frames headless, and assert no errors and
   that the warband has moved.

## Sources

- https://gut.readthedocs.io/en/latest/
- https://gut.readthedocs.io/en/latest/Command-Line.html
- https://github.com/bitwes/Gut/releases
- https://github.com/godot-gdunit-labs/gdUnit4
- https://godot-gdunit-labs.github.io/gdUnit4/latest
- https://github.com/godot-gdunit-labs/gdUnit4-action
- https://docs.godotengine.org/en/stable/tutorials/editor/command_line_tutorial.html
- https://docs.godotengine.org/en/stable/tutorials/export/exporting_projects.html
- https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html (keystore env vars)
- https://github.com/abarichello/godot-ci
- https://github.com/chickensoft-games/setup-godot
