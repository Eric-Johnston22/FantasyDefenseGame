// spell_orbit_particles.gdshader -- custom GPUParticles3D *process* shader: particles spawn on a ring,
// spiral inward (or outward) around the emitter while rising, e.g. Holy Nova charge-up, Meteor
// impact embers, Lich King soul-drain. Pair with vfx_flipbook_billboard.gdshader as the draw material.
// Tip: to learn the built-in behavior, right-click a ParticleProcessMaterial > "Convert to ShaderMaterial"
// and read the generated code; this shader follows the same conventions:
//   CUSTOM.x = rotation (rad), CUSTOM.y = age fraction 0..1, CUSTOM.z = flipbook progress 0..1,
//   CUSTOM.w = lifetime scale -> the draw shader reads them as INSTANCE_CUSTOM.
// Renderers: Forward+, Mobile, Compatibility (GPU particles run as transform-feedback in GL).
// Original code.
shader_type particles;
render_mode disable_force;

uniform float ring_radius = 2.0;
uniform float radius_jitter = 0.3;
uniform float inward_speed = 1.5;      // negative = expand outward
uniform float orbit_speed = 3.0;       // tangential speed (units/sec)
uniform float rise_speed = 0.8;
uniform float scale_min = 0.25;
uniform float scale_max = 0.5;
uniform float spin_speed = 4.0;        // sprite rotation (rad/sec)
uniform float lifetime_jitter : hint_range(0.0, 1.0) = 0.3;
uniform vec4 start_color : source_color = vec4(1.0, 0.85, 0.4, 1.0);
uniform vec4 end_color : source_color = vec4(1.0, 0.3, 0.1, 0.0);

// Integer hash (lowbias32-style), returns [0,1). Deterministic per particle per emission cycle.
float rand01(inout uint s) {
	s ^= s >> 16u;
	s *= 2146121005u;
	s ^= s >> 15u;
	s *= 2221713035u;
	s ^= s >> 16u;
	return float(s & 16777215u) / 16777216.0;
}

void start() {
	uint seed = NUMBER * 747796405u + RANDOM_SEED;
	float r_ang = rand01(seed) * TAU;
	float r_rad = ring_radius + (rand01(seed) - 0.5) * 2.0 * radius_jitter;
	float r_scale = mix(scale_min, scale_max, rand01(seed));

	if (RESTART_ROT_SCALE) {
		TRANSFORM[0].xyz = vec3(r_scale, 0.0, 0.0);
		TRANSFORM[1].xyz = vec3(0.0, r_scale, 0.0);
		TRANSFORM[2].xyz = vec3(0.0, 0.0, r_scale);
	}
	if (RESTART_POSITION) {
		vec3 local = vec3(cos(r_ang) * r_rad, 0.0, sin(r_ang) * r_rad);
		TRANSFORM[3].xyz = (EMISSION_TRANSFORM * vec4(local, 1.0)).xyz;
	}
	if (RESTART_VELOCITY) {
		VELOCITY = vec3(0.0);
	}
	if (RESTART_COLOR) {
		COLOR = start_color;
	}
	if (RESTART_CUSTOM) {
		CUSTOM = vec4(rand01(seed) * TAU, 0.0, 0.0, 1.0 - rand01(seed) * lifetime_jitter);
	}
}

void process() {
	// Age (fraction of the particle's possibly-shortened lifetime).
	CUSTOM.y += DELTA / LIFETIME;
	float age = clamp(CUSTOM.y / max(CUSTOM.w, 0.01), 0.0, 1.0);
	CUSTOM.z = age;                          // flipbook progress
	CUSTOM.x += spin_speed * DELTA;          // sprite spin

	// Orbit around the emitter's current position (world space when local_coords is off).
	vec3 center = EMISSION_TRANSFORM[3].xyz;
	vec3 to_c = center - TRANSFORM[3].xyz;
	to_c.y = 0.0;
	float dist = length(to_c);
	vec3 inward = dist > 1e-4 ? to_c / dist : vec3(0.0);
	vec3 tangent = vec3(-inward.z, 0.0, inward.x);
	// Slow down the inward pull near the center so particles don't overshoot and jitter.
	float pull = inward_speed * smoothstep(0.0, 0.4, dist);
	VELOCITY = inward * pull + tangent * orbit_speed + vec3(0.0, rise_speed, 0.0);

	COLOR = mix(start_color, end_color, age);
	if (CUSTOM.y > CUSTOM.w) {
		ACTIVE = false;
	}
}
