// Lamp lens: ribbed coloured glass that glows. A lamp that has been smashed in goes dark.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, specular_schlick_ggx;
#include "common.gdshaderinc"
#include "cardent.gdshaderinc"
uniform vec4 tint : source_color = vec4(.8, .8, .8, .5); uniform float glow = 0.; uniform sampler2D t_n : hint_normal, filter_linear_mipmap, repeat_enable;
varying vec3 lp;
// Broken glass: x is the distance to the nearest crack, y a random number for the shard.
vec2 shards(vec2 p) {
	vec2 id = floor(p); float a = 9.; float b = 9.; float who = 0.;
	for (int y = -1; y < 2; y++) for (int x = -1; x < 2; x++) { vec2 c = id + vec2(float(x), float(y)); float d = length(c + hash22(c) - p); if (d < a) { b = a; a = d; who = hash12(c + 3.7); } else if (d < b) b = d; }
	return vec2(b - a, who);
}
void vertex() { lp = VERTEX; float h = dents(lp); if (h > 0.) VERTEX = dented(lp, h); }
void fragment() {
	vec3 n = texture(t_n, lp.xy * 6. + lp.z * 3.).xyz * 2. - 1.; float h = dents(lp); float dead = smoothstep(.20, .13, h); float ck = 0.; float hole = 0.; if (h > .05) { vec2 s = shards(vec2(lp.x + lp.z * .5, lp.y) * 17.); float amt = smoothstep(.05, .14, h); ck = smoothstep(.07, .02, s.x) * amt; hole = step(1. - amt * .45, s.y) * amt; }
	ALBEDO = mix(mix(tint.rgb, vec3(.55), ck * .6), vec3(.012), hole); ALPHA = mix(mix(tint.a, .85, ck), .90, hole); ROUGHNESS = .08 + max(ck, hole) * .6; SPECULAR = .7; NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(n.xy, 0., 0.)).xyz * .35); 
	float rib = .5 + .5 * cos(lp.x * 210. + lp.z * 60.); float row = smoothstep(.02, .10, abs(fract(lp.y * 16.) - .5)); float face = pow(clamp(dot(normalize(NORMAL), normalize(VIEW)), 0., 1.), 2.5); // fluted glass over a reflector: brightest looking into it
	EMISSION = tint.rgb * glow * dead * (1. - hole) * (.30 + .70 * rib) * (.55 + .45 * row) * mix(.22, 1.05, face);
}
