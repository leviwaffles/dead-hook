// Short wet fur in thin layers over the skin. Every layer shows only where a hair reaches it; hairs are found from the place on the resting dog,
// which the mesh carries along, so they stay put however he moves. COLOR: the root of the coat's colour, and how long the hair is there.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "common.gdshaderinc"
uniform float layer = 0.; uniform float wet = .5; uniform float near = 1.; uniform float fluff = 1.55;
varying vec3 rest; varying float len; varying vec3 lie;
vec3 h33(vec3 p) { p = fract(p * vec3(.1031, .1030, .0973)); p += dot(p, p.yxz + 33.33); return fract((p.xxy + p.yxx) * p.zyx); }
void vertex() {
	rest = vec3(UV, UV2.x); len = COLOR.a * .02 * fluff; float h = layer;
	VERTEX += NORMAL * len * h * (1. - .42 * wet) + TANGENT * len * h * h * (1.1 + .5 * wet); lie = TANGENT;
}
void fragment() {
	vec3 coat = COLOR.rgb * COLOR.rgb; float dim = mix(.80, .50, wet); float grain = 1.;
	vec3 p = rest * 430.; float far = smoothstep(.55, 1.3, length(fwidth(p)) * .6);
	if (layer > 0.) {
		if (len < .0006) discard;
		vec3 g = rest * 95.; vec3 gi = floor(g); vec3 c = gi + .5 + (h33(gi) - .5) * .7; p += (rest * 95. - c) * 4.5 * wet * layer * layer * .75; // wet hairs lean together into tufts
		vec3 i = floor(p - .5); float best = 9.; float id = 0.;
		for (int k = 0; k < 8; k++) { vec3 q = i + vec3(float(k & 1), float((k >> 1) & 1), float(k >> 2)); vec3 r = h33(q); float d = length(p - q - .25 - r * .5); if (d < best) { best = d; id = r.x; } }
		float tall = .45 + .55 * id; float t = layer / tall; if (t > 1.) discard;
		if (best > mix(.62, .16, t * t) + far * .25) discard;
		grain = mix(.55 + .90 * fract(id * 7.3), 1., far) * mix(.55, 1.12, layer);
	} else { grain = len > .0006 ? mix(1., .62 + .38 * far, near) : 1.; }
	ALBEDO = coat * dim * grain; ROUGHNESS = mix(.82, len < .0006 ? .30 : .46, wet); SPECULAR = mix(.25, .5, wet); RIM = .18 * (1. - wet * .5); RIM_TINT = .6;
	ANISOTROPY = .0;
}
