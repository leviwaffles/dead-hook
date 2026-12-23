// Automotive glass: tinted, reflective, rain drops and runnels outside, wiped arcs on the windscreen.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx, diffuse_burley;
#include "common.gdshaderinc"
#include "cardent.gdshaderinc"
uniform bool screen = false;       // windscreen: UV x -.75...75, y to the same scale
instance uniform float wiper : instance_index(9) = 0.; // sweep angle 0..1
instance uniform float cracked : instance_index(10) = 0.;
instance uniform float tint_a : instance_index(11) = .42;
varying vec3 lp; varying float from_out;
void vertex() { lp = VERTEX; float dh = dents(lp); if (dh > 0.) VERTEX = dented(lp, dh); vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.)).xyz; from_out = step(.90, max(abs(eye.x) / .95, max(eye.y / 1.5, abs(eye.z) / 2.2))); }
void fragment() {
	float cd = length(VERTEX); float near = smoothstep(11., 3., cd); vec2 p = screen ? UV : lp.zy; float clean = 0.;
	if (screen) { for (int i = 0; i < 2; i++) { vec2 o = vec2(i == 0 ? -.30 : .10, -.03); vec2 d = p - o; float r = length(d); float a = atan(d.y, d.x) / 3.14159; float sw = mix(.04, .72, wiper); float reach = smoothstep(.60, .575, r) * smoothstep(.10, .13, r) * smoothstep(.02, .05, a) * smoothstep(.75, .72, a); clean = max(clean, reach * mix(.80, .97, smoothstep(.32, .0, abs(a - sw)))); } }
	vec2 sl = vec2(0.); float m = 0.; float w = g_wet * g_rain;
	for (int k = 0; k < 3; k++) { vec2 q = p * (k == 0 ? 34. : (k == 1 ? 62. : 110.)); vec2 id = floor(q); vec2 h = hash22(id + float(k) * 7.); float life = fract(TIME * (.05 + h.x * .12) + h.y); vec2 f = fract(q) - .5 - (h - .5) * .55; f.y *= .85; float rad = (.12 + .25 * h.x) * smoothstep(0., .1, life) * smoothstep(1., .7, life); float d = length(f); float b = smoothstep(rad, rad * .7, d) * step(k == 0 ? .55 : .35, h.y); m = max(m, b); sl += f / max(rad, .02) * b; }
	vec3 run = runnels(p * vec2(1.3, 1.3), TIME); float dyn = (1. - clean); m = max(m, run.z * .8) * dyn * w; sl = (sl + run.xy * 1.5) * dyn * w * near;
	float ck = 0.; if (cracked > 0.) { vec2 c = p - vec2(-.05, .3); float a = atan(c.y, c.x); float r = length(c); ck = smoothstep(.0045, .0, abs(fract(a * 2.2 + vnoise(c * 7.) * .22) - .5) * r * 2.) * smoothstep(.46, .0, r) + smoothstep(.0028, .0, abs(fract(r * 11. + vnoise(c * 6.) * .25) - .5) * .12) * smoothstep(.5, .1, r) * .6; ck *= cracked; }
	float fres = pow(1. - abs(dot(normalize(VIEW), NORMAL)), 4.); ALBEDO = mix(vec3(.008, .010, .011), vec3(.5), ck * .7); METALLIC = 0.; SPECULAR = .62; ROUGHNESS = mix(.03, .22, ck);
	float haze = (1. - clean) * w * .10 * near; ALPHA = clamp((from_out > .5 ? (screen ? tint_a : .88) : tint_a * .35) + fres * .45 + m * .16 + ck * .45 + haze, 0., 1.); vec3 n = NORMAL; NORMAL = normalize(n + (VIEW_MATRIX * MODEL_MATRIX * vec4(screen ? vec3(sl.x, sl.y, 0.) : vec3(0., sl.y, sl.x), 0.)).xyz * .5);
	EMISSION = vec3(.012, .013, .015) * haze * 2.;
}
