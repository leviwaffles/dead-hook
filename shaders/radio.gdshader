// Car radio: green segment clock and preset buttons.
shader_type spatial;
instance uniform float lit : instance_index(14) = 1.;
const int D[10] = int[10](119, 36, 93, 109, 46, 107, 123, 37, 127, 111);
float dg(vec2 p, int d) { float o = 0.; int m = D[d]; vec2 a = abs(p); if (a.x > .6 || a.y > 1.1) return 0.; p.x -= p.y * .12;
	if ((m & 1) > 0) o += step(abs(p.y + .9), .10) * step(abs(p.x), .34); if ((m & 2) > 0) o += step(abs(p.x + .42), .09) * step(abs(p.y + .45), .36); if ((m & 4) > 0) o += step(abs(p.x - .42), .09) * step(abs(p.y + .45), .36); if ((m & 8) > 0) o += step(abs(p.y), .10) * step(abs(p.x), .34); if ((m & 16) > 0) o += step(abs(p.x + .42), .09) * step(abs(p.y - .45), .36); if ((m & 32) > 0) o += step(abs(p.x - .42), .09) * step(abs(p.y - .45), .36); if ((m & 64) > 0) o += step(abs(p.y - .9), .10) * step(abs(p.x), .34); return min(o, 1.); }
void fragment() {
	vec2 u = UV; vec3 e = vec3(0.); vec3 c = vec3(.015); float mins = 134. + TIME / 60.; int h = int(mins / 60.), mi = int(mod(mins, 60.));
	if (u.y < .58) { vec2 p = (u - vec2(.5, .29)) * vec2(9.5, 4.4); e = vec3(.01, .035, .02); e += vec3(.18, 1., .45) * (dg(p - vec2(-1.7, 0.), h) + dg(p - vec2(.2, 0.), mi / 10) + dg(p - vec2(1.6, 0.), mi % 10) + step(length(vec2(p.x + .75, abs(p.y) - .4)), .13) * step(.5, fract(TIME))) * .9; }
	else { float k = u.x * 6.; float b = step(.1, fract(k)) * step(fract(k), .9) * step(.68, u.y) * step(u.y, .92); c = mix(c, vec3(.05), b); e = vec3(.1, .5, .25) * b * step(abs(fract(k) - .5), .06) * step(abs(u.y - .8), .05); }
	ALBEDO = c; EMISSION = e * lit; ROUGHNESS = .15;
}
