// Final lens pass: motion blur, drops on the camera, chromatic fringe, grade, grain, vignette, damage and fades.
shader_type canvas_item;
uniform sampler2D scr : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform vec2 blur = vec2(0.); uniform float zoom_blur = 0.; uniform float roll = 0.; uniform float drops = .35; uniform float hurt = 0.; uniform float fade = 0.; uniform float grain = 1.; uniform float flash = 0.; uniform float gray = 0.; uniform float aspect = 1.777; uniform float bars = 0.;
float h12(vec2 p) { vec3 q = fract(vec3(p.xyx) * .1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
vec2 h22(vec2 p) { return vec2(h12(p), h12(p + 41.7)); }
void fragment() {
	vec2 uv = SCREEN_UV; vec2 off = vec2(0.); float mk = 0.; vec2 asp = vec2(aspect, 1.);
	if (drops > .01) for (int k = 0; k < 2; k++) { float sc = k == 0 ? 3.1 : 6.3; vec2 q = uv * asp * sc; vec2 id = floor(q); vec2 h = h22(id + float(k) * 19.); float per = 5. + h.x * 8.; float life = fract(TIME / per + h.y); float gen = floor(TIME / per + h.y); vec2 g = h22(id + gen * 3.1); if (g.x < drops * .42) { vec2 c = .25 + g.yx * .5; c.y += max(0., life - .45) * max(0., life - .45) * .9; vec2 f = fract(q) - c; float r = (.035 + .085 * g.y * g.y) * smoothstep(0., .03, life) * smoothstep(1., .72, life); f.y *= .86; float d = length(f); float m = smoothstep(r, r * .55, d); off -= f / max(r, .001) * m * .035 * (d / max(r, .001)); mk = max(mk, m); } }
	uv += off; vec2 cc = uv - .5; float rd = dot(cc * asp, cc * asp); vec2 v = blur + cc * zoom_blur * rd * 2.; vec3 c = vec3(0.);
	float lod = mk * 1.4;
	if (dot(v, v) > 1e-7) { float j = h12(FRAGCOORD.xy + TIME * 60.) - .5; for (int i = 0; i < 7; i++) c += textureLod(scr, uv + v * ((float(i) + j) / 6. - .5), lod).rgb; c /= 7.; }
	else { vec2 ca = cc * rd * .0032; c = vec3(textureLod(scr, uv + ca, lod).r, textureLod(scr, uv, lod).g, textureLod(scr, uv - ca, lod).b); }
	c += mk * vec3(.002, .003, .004); float l = dot(c, vec3(.2126, .7152, .0722));
	c = mix(vec3(l), c, .90); c = mix(c * vec3(.90, .985, 1.10), c * vec3(1.05, 1., .93), smoothstep(.04, .55, l)); c = mix(c, c * c * (3. - 2. * c), .22); c += vec3(.0015, .0030, .0050);
	c *= mix(1., .34, smoothstep(.18, 1.05, rd)); c = mix(c, vec3(dot(c, vec3(.33))), gray); c = mix(c, vec3(l * .55 + .02, 0., 0.), hurt * smoothstep(.06, .9, rd) * .85); c += flash;
	float g = h12(FRAGCOORD.xy + fract(TIME * 7.3) * 517.) - .5; c += g * .040 * grain * (1. - l * .7); float b = step(abs(SCREEN_UV.y - .5), .5 - bars); COLOR = vec4(c * (1. - fade) * b, 1.);
}
