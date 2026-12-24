// Black harbor water: nearly a mirror, broken by two sets of ripples.
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform sampler2D ripples : hint_normal, repeat_enable, filter_linear_mipmap;
varying vec3 at;
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz; }
void fragment() {
	vec2 a = at.xz * .055 + TIME * vec2(.010, .006);
	vec2 b = at.xz * .145 + TIME * vec2(-.013, .011);
	vec3 n = texture(ripples, a).xyz + texture(ripples, b).xyz - 1.;
	NORMAL_MAP = n * .5 + .5;
	NORMAL_MAP_DEPTH = .55;
	ALBEDO = vec3(.004, .007, .009);
	ROUGHNESS = .13;
	METALLIC = .0;
	SPECULAR = .62;
}
