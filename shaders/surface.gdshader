// World-mapped scanned surface with grime, streaks, tint variation and rain. Used on every building and street prop surface.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "common.gdshaderinc"
uniform sampler2D t_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_r : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_grime : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float scale = 2.0;
uniform vec4 tint : source_color = vec4(1.);
uniform float desat = 0.0;
uniform float normal_power = 1.0;
uniform float rough_mul = 1.0;
uniform float metal = 0.0;
uniform float grime = 0.6;
uniform float expose = 1.0; // how much rain reaches it
uniform float even = 0.0; // fresh paint: how much of the stains is gone
uniform bool local_uv = false;
varying vec3 wp; varying vec3 wn; varying vec3 lp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); lp = local_uv ? VERTEX : wp; }
void fragment() {
	vec3 n = normalize(wn); vec3 an = abs(n); vec2 uv; vec3 T, B;
	if (local_uv) { uv = UV; T = TANGENT; B = BINORMAL; }
	else if (an.y > .6) { uv = lp.xz; T = vec3(1., 0., 0.); B = vec3(0., 0., 1.); }
	else if (an.x > an.z) { uv = vec2(lp.z * sign(n.x), -lp.y); T = vec3(0., 0., sign(n.x)); B = vec3(0., -1., 0.); uv.x = -uv.x; T = -T; }
	else { uv = vec2(lp.x * sign(n.z), -lp.y); T = vec3(sign(n.z), 0., 0.); B = vec3(0., -1., 0.); }
	vec2 suv = uv / scale; vec3 c = texture(t_c, suv).rgb; vec3 nm = texture(t_n, suv).xyz * 2. - 1.; vec3 r = texture(t_r, suv).rgb;
	if (even > 0.) { c = mix(c, vec3(.25), even); r = mix(r, vec3(1., .75, r.b), even); }
	nm.z = sqrt(max(0., 1. - dot(nm.xy, nm.xy)));
	float big = fbm(uv * .23 + 5.), mid = texture(t_grime, uv * .11).r;
	c = mix(c, vec3(dot(c, vec3(.3, .59, .11))), desat) * tint.rgb * COLOR.rgb; c *= mix(.72, 1.18, big);
	bool wall = an.y < .5;
	float str = wall ? smoothstep(.45, .95, vnoise(vec2(uv.x * 3.1, uv.y * .16)) * .6 + vnoise(vec2(uv.x * 11., uv.y * .32)) * .4) : 0.;
	float low = wall ? smoothstep(1.7, 0., wp.y + big * .8 - .2) : 0.;
	float g = clamp((str * .7 + low * .8 + smoothstep(.55, .2, mid) * .5) * grime, 0., 1.); c = mix(c, c * vec3(.26, .24, .22), g);
	float wet = g_wet * expose * (wall ? clamp(.35 + str * .8 + low, 0., 1.) : 1.);
	vec2 sl = nm.xy * normal_power; float ro = clamp(r.g * rough_mul + g * .15, .05, 1.);
	if (wall && g_rain > 0.) { vec3 run = runnels(uv, TIME) * expose; sl += run.xy * .5 * wet; ro = mix(ro, .12, run.z * wet * .7); }
	c *= mix(1., .58, wet); ro = mix(ro, ro * .42 + .06, wet); 
	if (!wall && n.y > 0.) { float pud = smoothstep(.52, .66, big + (r.r - .5) * .2) * wet; float cd = length(VERTEX); sl = mix(sl, ripples(uv, TIME) * .5 * g_rain * smoothstep(26., 8., cd), pud); ro = mix(ro, .04, pud); c *= mix(1., .7, pud); }
	ALBEDO = c; ROUGHNESS = ro; METALLIC = metal * mix(r.b, 1., .6) * (1. - g * .5); AO = r.r; AO_LIGHT_AFFECT = .5; SPECULAR = mix(.4, .5, wet);
	vec3 N = local_uv ? normalize(T * sl.x + B * sl.y + NORMAL * nm.z) : normalize((VIEW_MATRIX * vec4(normalize(T * sl.x - B * sl.y * -1. + n * max(nm.z, .2)), 0.)).xyz);
	NORMAL = FRONT_FACING ? N : -N;
}
