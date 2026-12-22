// Fictional "EMPIRE" licence plate; the serial comes from the instance.
shader_type spatial;
#include "common.gdshaderinc"
instance uniform float serial : instance_index(15) = 1.;
void fragment() {
	vec2 u = UV; vec3 c = mix(vec3(.78, .76, .68), vec3(.70, .50, .12), step(u.y, .27)); float e = min(min(u.x, 1. - u.x) * 2., min(u.y, 1. - u.y)); c = mix(vec3(.10, .12, .3), c, smoothstep(.03, .05, e));
	float ch = 0.; float k = u.x * 7.6 - .3; float id = floor(k); if (id >= 0. && id < 7. && id != 3. && u.y > .34 && u.y < .88) { vec2 p = vec2(fract(k), (u.y - .34) / .54); vec2 g = floor(p * vec2(4., 6.)); float s = hash12(vec2(id * 3.1 + serial * 17.3, serial * 5.7)); float on = 0.; if (g.x < 3.) { vec2 m = vec2(abs(g.x - 1.), g.y); on = step(.42, hash12(vec2(m.x * 2.3 + s * 91., m.y * 1.7 + s * 37.))); if (m.x > .5) on = max(on, step(.3, hash12(vec2(s * 77., m.y)))); } ch = on; }
	c = mix(c, vec3(.05, .06, .20), ch); float sm = step(.08, u.y) * step(u.y, .20) * step(.28, u.x) * step(u.x, .72) * step(.35, fract(u.x * 27.)); c = mix(c, vec3(.08, .08, .22), sm);
	float d = fbm(u * vec2(7., 4.) + serial * 9.); ALBEDO = c * mix(.35, .95, smoothstep(.25, .6, d)); ROUGHNESS = .28; SPECULAR = .5;
}
