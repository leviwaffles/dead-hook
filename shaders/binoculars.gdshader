// The view through the binoculars on the roof: two circles that run into each other, a soft edge, and drops that crawl down the glass.
shader_type canvas_item;
uniform sampler2D scr : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float aspect = 1.777; uniform float rain = 0.;
float h12(vec2 p) { vec3 q = fract(vec3(p.xyx) * .1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
vec2 h22(vec2 p) { return vec2(h12(p), h12(p + 41.7)); }
void fragment() {
	vec2 uv = SCREEN_UV; vec2 p = (uv - .5) * vec2(aspect, 1.); vec2 off = vec2(0.); float wet = 0.;
	for (int k = 0; k < 3; k++) {
		float sc = 2.6 + float(k) * 2.9; vec2 q = p * sc + float(k) * 7.7; vec2 id = floor(q); vec2 h = h22(id + float(k) * 19.);
		float per = 6. + h.x * 9.; float life = fract(TIME / per + h.y); vec2 g = h22(id + floor(TIME / per + h.y) * 3.1);
		if (g.x < rain * .5) {
			vec2 c = .25 + g.yx * .5; c.y += pow(max(0., life - .5), 2.) * 1.1; vec2 f = fract(q) - c; f.x *= 1.15;
			float r = (.05 + .11 * g.y * g.y) * smoothstep(0., .04, life) * smoothstep(1., .75, life); float d = length(f);
			float m = smoothstep(r, r * .5, d); off -= f / max(r, .001) * m * .05 * (d / max(r, .001)); wet = max(wet, m);
		}
	}
	float d = min(length(p - vec2(.17, 0.)), length(p + vec2(.17, 0.)));
	vec3 c; float fringe = smoothstep(.2, .45, d) * .0025; vec2 n = normalize(p + 1e-5);
	c.r = textureLod(scr, uv + off + n * fringe, wet * 2.2).r; c.g = textureLod(scr, uv + off, wet * 2.2).g; c.b = textureLod(scr, uv + off - n * fringe, wet * 2.2).b;
	c = mix(c, c * vec3(1.02, 1.05, .93), .6) + wet * .006;
	c *= 1. - .55 * smoothstep(.30, .455, d);
	COLOR = vec4(c * smoothstep(.462, .446, d), 1.);
}
