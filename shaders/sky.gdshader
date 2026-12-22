// Low rain cloud lit from below by the city, with lightning.
shader_type sky;
render_mode use_quarter_res_pass;
#include "common.gdshaderinc"
global uniform float g_flash;
void sky() {
	vec3 d = EYEDIR; float h = max(d.y, 0.); vec2 p = d.xz / (h + .18); float n = fbm(p * 1.1 + TIME * .006), m = fbm(p * 3.1 - TIME * .01 + n);
	vec3 low = vec3(.052, .050, .052) + vec3(.030, .015, .003) * smoothstep(.35, .0, h); vec3 hi = vec3(.010, .014, .020); vec3 c = mix(low, hi, smoothstep(0., .75, h)) * mix(.55, 1.35, n * .7 + m * .3);
	c += vec3(.55, .68, 1.) * g_flash * (.10 + .9 * smoothstep(.35, .75, n)) * .9; COLOR = c;
}
