// crowd_unit_dying.gdshader -- same unit look plus a per-instance noise dissolve and sink.
// Use on a SMALL "dying" MultiMesh: when a unit dies, copy its transform/color/custom into this
// MultiMesh with custom.z = sim_time, remove it from the alive MultiMesh, and recycle the slot
// after `dissolve_duration`. Only this small batch pays the `discard` (late-Z) cost.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#define CROWD_DISSOLVE
#include "crowd_unit.gdshaderinc"
