// 1990s instrument cluster: speedometer, fuel, temperature, warning lamps.
shader_type spatial;
instance uniform float speed : instance_index(12) = 0.; instance uniform float rpm : instance_index(13) = 0.; instance uniform float lit : instance_index(14) = 1.; const float warn = 0.;
float ring(vec2 p, float r, float w) { return smoothstep(w, w * .3, abs(length(p) - r)); }
float seg(vec2 p, vec2 a, vec2 b, float w) { vec2 pa = p - a, ba = b - a; float h = clamp(dot(pa, ba) / dot(ba, ba), 0., 1.); return smoothstep(w, w * .4, length(pa - ba * h)); }
vec2 dial(vec2 p, float r, float v, float n) { float a = atan(p.x, -p.y) / 3.14159; float t = (a * .5 + .5); float s = (t - .12) / .76; float tick = 0.; if (s > -.01 && s < 1.01) { float k = abs(fract(s * n + .5) - .5) / n * r * 4.8; float major = step(.5, fract(floor(s * n + .5) * .5 + .25)); tick = smoothstep(.007, .003, k) * step(r * (major > .5 ? .78 : .86), length(p)) * step(length(p), r * .95); } float an = (.12 + clamp(v, 0., 1.) * .76) * 6.28318 - 3.14159; vec2 d = vec2(sin(an), -cos(an)); return vec2(tick, seg(p, -d * r * .15, d * r * .82, .012) + smoothstep(.05, .04, length(p) / 1.)); }
void fragment() {
	vec2 p = (UV - .5) * vec2(3.4, 1.); p.y = p.y; vec3 c = vec3(.006); vec3 e = vec3(0.);
	vec2 s = dial(p - vec2(-.32, .03), .46, speed, 24.); vec2 r = dial(p - vec2(.68, .03), .40, rpm, 14.); vec2 f = dial(p - vec2(-1.22, .03), .34, .38, 8.); vec2 t = dial(p - vec2(1.40, .03), .22, .55, 6.);
	e += vec3(.55, .95, .62) * (s.x + r.x + f.x + t.x) * .55; e += vec3(1., .30, .06) * clamp(s.y + r.y + f.y + t.y, 0., 1.) * .9; e += vec3(.4, .7, .45) * (ring(p - vec2(-.32, .03), .485, .01) + ring(p - vec2(.68, .03), .425, .01)) * .18;
	float od = step(abs(p.x + .32), .13) * step(abs(p.y - .24), .035); e += vec3(.5, .8, .55) * od * step(.4, fract(p.x * 23.)) * .5; e += vec3(1., .1, .02) * smoothstep(.04, .02, length(p - vec2(.18, .40))) * warn * 2.;
	ALBEDO = c; EMISSION = e * lit * 1.1; ROUGHNESS = .12; SPECULAR = .6;
}
