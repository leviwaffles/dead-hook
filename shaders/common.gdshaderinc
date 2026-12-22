// Shared helpers: noise, triplanar scanned-texture sampling, rain and wetness.
global uniform float g_wet;
global uniform float g_rain;
float hash12(vec2 p) { vec3 q = fract(vec3(p.xyx) * .1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
vec2 hash22(vec2 p) { vec3 q = fract(vec3(p.xyx) * vec3(.1031, .1030, .0973)); q += dot(q, q.yzx + 33.33); return fract((q.xx + q.yz) * q.zy); }
float vnoise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3. - 2. * f); return mix(mix(hash12(i), hash12(i + vec2(1, 0)), f.x), mix(hash12(i + vec2(0, 1)), hash12(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { float a = .5, s = 0.; for (int i = 0; i < 4; i++) { s += a * vnoise(p); p = p * 2.03 + 17.1; a *= .5; } return s; }
// concentric ripples from random drops; returns a tangent-space slope
vec2 ripples(vec2 p, float t) {
	vec2 s = vec2(0.);
	for (int k = 0; k < 2; k++) {
		vec2 q = p * (k == 0 ? 5.5 : 8.7) + float(k) * 3.7; vec2 id = floor(q); vec2 f = fract(q) - .5;
		vec2 h = hash22(id + float(k) * 11.); float ph = fract(t * (1.1 + h.x * .6) + h.y); vec2 c = (h - .5) * .22 + (hash22(id + floor(t * (1.1 + h.x * .6) + h.y)) - .5) * .16;
		vec2 d = f - c; float r = length(d); float w = r - ph * .36; float a = sin(w * 62.) * exp(-w * w * 520.) * (1. - ph) * smoothstep(.38, .26, r) * smoothstep(.5, .42, max(abs(f.x), abs(f.y)));
		s += d / max(r, .001) * a;
	}
	return s;
}
// thin film of water crawling down a vertical surface: slope in xy, mask in z
vec3 runnels(vec2 p, float t) {
	p.x *= 9.; float cell_x = floor(p.x); float h = hash12(vec2(cell_x, 3.)); p.x += sin(p.y * 7. + h * 40.) * .16; float x = fract(p.x) - .5;
	float y = p.y * (1.2 + h) + t * (.35 + h * .8) + h * 13.; float d = fract(y); float trail = smoothstep(0., .06, d) * smoothstep(1., .1, d); float w = .16 * trail * step(.45, h);
	float m = smoothstep(w, w * .3, abs(x)); return vec3(sign(x) * m * smoothstep(0., w + .001, abs(x)) * .5, 0., m);
}
