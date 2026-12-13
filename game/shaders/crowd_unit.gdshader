// crowd_unit.gdshader -- team-tinted, procedurally animated instanced unit (ALIVE variant, no discard).
// Use on a MultiMeshInstance3D for each unit type (militia, archers, knights...). See the include for
// the MultiMesh custom-data layout and the per-frame `sim_time` contract.
// Renderers: Forward+, Mobile, Compatibility.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "crowd_unit.gdshaderinc"
