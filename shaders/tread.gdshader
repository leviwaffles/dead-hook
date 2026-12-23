// Checker plate on decks, steps and load beds: raised lozenges turned left and right, bright where boots wear them.
shader_type spatial;
render_mode cull_disabled;
#include "common.gdshaderinc"
varying vec3 lp; varying vec3 ln;
void vertex() { lp = VERTEX; ln = NORMAL; }
float bar(vec2 p, float s) { p = vec2(p.x + p.y * s, p.y - p.x * s) * .7071; return smoothstep(1., .55, length(p / vec2(.40, .115))); }
float plate(vec2 p) { vec2 c = floor(p); vec2 f = fract(p) - .5; float s = mod(c.x + c.y, 2.) < .5 ? 1. : -1.; return bar(f, s); }
void fragment() {
	vec3 a = abs(ln); vec2 p = (a.y > .5 ? lp.xz : (a.x > a.z ? lp.zy : lp.xy)) * 26.; float cd = length(VERTEX); float far = smoothstep(9., 4., cd);
	float h = plate(p); vec2 e = vec2(.06, 0.); vec2 g = (vec2(plate(p + e.xy), plate(p + e.yx)) - h) / .06 * far; h *= mix(.4, 1., far);
	float n = fbm(lp.xz * 2.3 + lp.y); float wear = smoothstep(.35, .75, n); vec3 c = mix(vec3(.085, .087, .09), vec3(.30, .30, .31), h * mix(.35, 1., wear)); c = mix(c, vec3(.06, .048, .038), smoothstep(.55, .8, fbm(lp.xz * 5. + 9.)) * .55 * (1. - h));
	ALBEDO = c; METALLIC = .55; ROUGHNESS = mix(.62, .36, h * wear) * mix(1., .6, g_wet); SPECULAR = .5;
	vec3 t = a.y > .5 ? vec3(-g.x, 0., -g.y) : (a.x > a.z ? vec3(0., -g.y, -g.x) : vec3(-g.x, -g.y, 0.)); NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(t, 0.)).xyz * .22);
}
