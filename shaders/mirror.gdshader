// The mirrors of the car the camera sits in: a piece of the picture taken backwards, as seen from the driver's eye.
shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "common.gdshaderinc"
uniform sampler2D view : hint_default_black, filter_linear, repeat_disable;
uniform vec3 eye; uniform vec3 at[3]; uniform vec2 span = vec2(.66, .30); // tangents of half the picture's angles
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	int k = abs(lp.x) < .4 ? 2 : (lp.x < 0. ? 0 : 1); vec3 v = normalize(lp - eye); vec3 c = normalize(at[k] - eye);
	vec3 aim = normalize(vec3(k == 2 ? 0. : (k == 0 ? -.17 : .20), k == 2 ? -.03 : -.05, 1.)); vec3 n = normalize(aim - c); // set by the driver to look straight back
	vec3 r = reflect(v, n); vec3 off = r - aim; r = normalize(aim + off * (k == 1 ? 1.9 : 1.45)); // slightly domed glass
	vec2 uv = vec2(-r.x, -r.y) / max(r.z, .05) / span * .5 + .5; vec3 col = texture(view, uv).rgb;
	float wet = k == 2 ? 0. : g_wet * g_rain; vec2 q = lp.xy * 95.; vec2 h = hash22(floor(q)); float drop = smoothstep(.42 * h.x, .25 * h.x, length(fract(q) - .5)) * step(.45, h.y) * wet;
	col = mix(col, texture(view, uv + (fract(q) - .5) * .22).rgb * .8, drop);
	ALBEDO = vec3(0.); METALLIC = 0.; ROUGHNESS = 1.; EMISSION = col * .86;
}
