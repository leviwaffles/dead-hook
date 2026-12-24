// Automotive glass: tinted, reflective, rain drops and runnels outside, wiped arcs on the windscreen.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx, diffuse_burley;
#include "common.gdshaderinc"
#include "cardent.gdshaderinc"
#include "street.gdshaderinc"
uniform bool screen = false;       // windscreen: UV x -.75...75, y to the same scale
instance uniform float wiper : instance_index(9) = 0.; // sweep angle 0..1
instance uniform vec4 cracked : instance_index(10) = vec4(0.); // up to four blows, each packed in one number: where on the car and how hard
const float tint_a = .42;
instance uniform float inside : instance_index(11) = 0.; // 1 while the camera sits in this car
varying vec3 lp; varying vec3 ln;
// The cracks one blow leaves: a crushed spot, rays of uneven length, and broken rings between them.
float cracks(float code, float wide) {
	if (code < .5) return 0.;
	uint n = uint(code + .5); vec3 h = vec3(float(n & 63u) / 63. * 2.6 - 1.3, float((n >> 6u) & 63u) / 63. * 2.6 + .5, float((n >> 12u) & 511u) / 511. * 10.4 - 5.2); float s = float(n >> 21u) / 7.;
	vec3 q = lp - h; vec2 c = abs(ln.x) > .6 ? vec2(q.z, q.y) : vec2(q.x, q.y / max(abs(ln.z), .3)); if (abs(ln.x) > .6 ? abs(q.x) > .5 : abs(q.z) > 1.1) return 0.; // not the pane that was hit
	float R = mix(.13, .85, s * s * .6 + s * .4); float r = length(c); if (r > R) return 0.;
	float seed = fract(code * .0137) * 40.; float ck = 0.; float ang = atan(c.y, c.x) / 6.28318 + .5;
	for (int j = 0; j < 2; j++) { // long rays, then short fine ones close in
		float N = floor(j == 0 ? mix(9., 19., s) : mix(17., 37., s)); float a = ang + (vnoise(c * 16. + seed) - .5) * .018 + (vnoise(c * 70. + seed) - .5) * .004 / max(r * 8., .3); float k = floor(a * N); vec2 u = hash22(vec2(mod(k, N) + float(j) * 50., seed)); float f = fract(a * N) - .22 - .56 * u.x;
		float len = R * (j == 0 ? .3 + .7 * u.y : .12 + .3 * u.y); float ray = smoothstep(wide, wide * .3, abs(f) / N * 6.28318 * r) * smoothstep(len, len * .55, r) * (j == 0 ? 1. : .7); ck = max(ck, ray);
		if (j == 0) { // chords from ray to ray, most of them close to the middle
			float dev = (fract(a * N) - .5) / N * 6.28318; float t = pow(r * cos(dev) / R, .6) * (4. + 5. * s) + (u.x - .5) * .7 * (fract(a * N) - .5) + u.y * .3; vec2 v = hash22(vec2(floor(t) + 3., mod(k, N) + seed)); float slope = max(.6 * (4. + 5. * s) * pow(r / R, -.4) / R, 1.); ck = max(ck, smoothstep(wide, wide * .3, abs(fract(t) - .5) / slope) * step(.42, v.x) * smoothstep(R * .62, R * .2, r) * .7);
		}
	}
	float core = smoothstep(.012 + .035 * s, .004, r + (vnoise(c * 90. + seed) - .5) * .022) * (.55 + .45 * vnoise(c * 260.));
	return clamp(max(ck * mix(1., .55, r / R), core), 0., 1.);
}
// Inside the hole of a window that was knocked out, with a ragged edge.
bool gone(float code) {
	uint n = uint(code + .5); if (n >> 21u < 7u) return false;
	vec3 h = vec3(float(n & 63u) / 63. * 2.6 - 1.3, float((n >> 6u) & 63u) / 63. * 2.6 + .5, float((n >> 12u) & 511u) / 511. * 10.4 - 5.2); vec3 q = lp - h; bool flank = abs(ln.x) > .6; if (flank ? abs(q.x) > .5 : abs(q.z) > 1.1) return false;
	vec2 c = flank ? q.zy : q.xy; float a = atan(c.y, c.x); return length(c) < .30 + (vnoise(vec2(a * 5., code * .01)) - .5) * .20 + (vnoise(vec2(a * 17., 3.)) - .5) * .10;
}
void vertex() { lp = VERTEX; ln = NORMAL; float dh = dents(lp); if (dh > 0.) VERTEX = dented(lp, dh); }
void fragment() {
	float cd = length(VERTEX); float near = smoothstep(11., 3., cd); vec2 p = screen ? UV : lp.zy; float clean = 0.;
	if (screen) { for (int i = 0; i < 2; i++) { vec2 o = vec2(i == 0 ? -.30 : .10, -.03); vec2 d = p - o; float r = length(d); float a = atan(d.y, d.x) / 3.14159; float sw = mix(.04, .72, wiper); float reach = smoothstep(.60, .575, r) * smoothstep(.10, .13, r) * smoothstep(.02, .05, a) * smoothstep(.75, .72, a); clean = max(clean, reach * mix(.80, .97, smoothstep(.32, .0, abs(a - sw)))); } }
	vec2 sl = vec2(0.); float m = 0.; float w = g_wet * g_rain;
	for (int k = 0; k < 3; k++) { vec2 q = p * (k == 0 ? 34. : (k == 1 ? 62. : 110.)); vec2 id = floor(q); vec2 h = hash22(id + float(k) * 7.); float life = fract(TIME * (.05 + h.x * .12) + h.y); vec2 f = fract(q) - .5 - (h - .5) * .55; f.y *= .85; float rad = (.12 + .25 * h.x) * smoothstep(0., .1, life) * smoothstep(1., .7, life); float d = length(f); float b = smoothstep(rad, rad * .7, d) * step(k == 0 ? .55 : .35, h.y); m = max(m, b); sl += f / max(rad, .02) * b; }
	vec3 run = runnels(p * vec2(1.3, 1.3), TIME); float dyn = (1. - clean); m = max(m, run.z * .8) * dyn * w; sl = (sl + run.xy * 1.5) * dyn * w * near;
	float ck = 0.; if (cracked != vec4(0.)) { if (!screen) for (int i = 0; i < 4; i++) if (gone(cracked[i])) discard; float wide = max(.0015, cd * .00085); for (int i = 0; i < 4; i++) ck = max(ck, cracks(cracked[i], wide)); }
	float fres = pow(1. - abs(dot(normalize(VIEW), NORMAL)), 4.); ALBEDO = mix(vec3(.008, .010, .011), vec3(.5), ck * .7); METALLIC = 0.; SPECULAR = .62; ROUGHNESS = mix(.03, .22, ck);
	float haze = (1. - clean) * w * .10 * near; ALPHA = clamp((inside < .5 ? (screen ? tint_a : .88) : .07) + fres * mix(.45, .12, inside) + m * .16 + ck * .62 + haze, 0., 1.); vec3 n = NORMAL; NORMAL = normalize(n + (VIEW_MATRIX * MODEL_MATRIX * vec4(screen ? vec3(sl.x, sl.y, 0.) : vec3(0., sl.y, sl.x), 0.)).xyz * .5);
	EMISSION = vec3(.012, .013, .015) * haze * 2. + vec3(.085, .088, .095) * ck * inside;
	if (inside < .5) { // outside, a window is mostly a mirror of the street
		vec3 wn = normalize((INV_VIEW_MATRIX * vec4(n, 0.)).xyz); vec3 wv = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.)).xyz); if (dot(wn, wv) < 0.) wn = -wn; float fr = .07 + .93 * pow(1. - dot(wn, wv), 4.);
		vec3 e = street_env(reflect(-wv, wn), (INV_VIEW_MATRIX * vec4(VERTEX, 1.)).xyz, .06 + ck * .6) * fr; EMISSION += e; ALPHA = clamp(ALPHA + dot(e, vec3(.33)), 0., 1.);
	}
}
