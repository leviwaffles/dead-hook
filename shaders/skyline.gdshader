// Distant towers dissolving into the fog.
shader_type spatial;
render_mode unshaded, shadows_disabled;
#include "common.gdshaderinc"
global uniform float g_flash;
varying vec3 wp; varying vec3 lp; varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz; wn = NORMAL; lp = VERTEX; }
void fragment() {
	float dist = length(VERTEX); vec2 uv = abs(wn.x) > .5 ? lp.zy : lp.xy; vec2 id = floor(uv / vec2(2.6, 3.6)); vec2 f = fract(uv / vec2(2.6, 3.6)); float h = hash12(id + COLOR.r * 91.); float on = step(.86, h) * step(.2, f.x) * step(f.x, .75) * step(.25, f.y) * step(f.y, .8);
	float hz = clamp(1. - exp(-dist * .0065), 0., 1.) ; float up = smoothstep(0., 90., wp.y); vec3 fog = mix(vec3(.046, .043, .043), vec3(.016, .019, .024), up); vec3 c = vec3(.004, .006, .009) + mix(vec3(1., .62, .28), vec3(.6, .8, 1.), step(.95, h)) * on * .22 * (1. - up * .3);
	ALBEDO = mix(c, fog, hz) + vec3(.10, .13, .20) * g_flash * .4 * (1. - hz * .5);
}
