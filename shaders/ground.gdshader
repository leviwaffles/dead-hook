// Wet asphalt: cracks, tar seams, patches, puddles with rain ripples, oil sheen, tyre tracks, worn paint.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "common.gdshaderinc"
uniform sampler2D t_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_r : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t2_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t2_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_grime : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform bool paint = false;
uniform vec4 paint_color : source_color = vec4(.75, .73, .66, 1.);
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz; }
void fragment() {
	vec2 uv = wp.xz; float cd = length(VERTEX); float big = fbm(uv * .17), mid = fbm(uv * .9 + 30.), gr = texture(t_grime, uv * .07).r;
	vec3 a = texture(t_c, uv / 3.4).rgb, b = texture(t2_c, uv.yx / 2.3).rgb; a = mix(vec3(dot(a, vec3(.33))), a, .5); b = mix(vec3(dot(b, vec3(.33))), b, .3);
	vec3 na = texture(t_n, uv / 3.4).xyz * 2. - 1., nb = texture(t2_n, uv.yx / 2.3).xyz * 2. - 1.; float rr = texture(t_r, uv / 3.4).g;
	// rectangular utility-cut patches
	vec2 pc = floor(uv / vec2(7.3, 5.1)); vec2 pf = abs(fract(uv / vec2(7.3, 5.1)) - .5) * vec2(7.3, 5.1); vec2 ph = hash22(pc); vec2 ps = vec2(.8 + ph.x * 2., .5 + ph.y * 1.4); float has = step(.62, hash12(pc + 9.));
	float pd = max(pf.x - ps.x, pf.y - ps.y) + (mid - .5) * .1; float patch = smoothstep(.02, -.02, pd) * has; float seam = smoothstep(.055, .02, abs(pd)) * has;
	float mixv = clamp(smoothstep(.42, .6, big) * .8 + patch, 0., 1.);
	vec3 c = mix(a * .62, b * .74, mixv); vec3 n3 = mix(na, nb, mixv); c *= mix(1., .55, patch) * mix(.75, 1.2, mid);
	float crack = 0.; { vec2 w = uv + vec2(fbm(uv * 1.3), fbm(uv * 1.3 + 9.)) * 1.7; float v = abs(vnoise(w * .42) - .5); crack = smoothstep(.012, .003, v) * smoothstep(.45, .6, fbm(uv * .3 + 60.)); }
	float tar = max(seam, crack * .9); c = mix(c, vec3(.012), tar * .85);
	float edge = COLOR.r; // 1 at the gutter
	float h = big * .75 + mid * .25 - edge * .20 + tar * .02 - (1. - COLOR.g) * .06; float pud = smoothstep(.492, .425, h) * g_wet; float damp = g_wet * mix(.62, 1., smoothstep(.62, .42, h));
	float oil = smoothstep(.62, .75, fbm(uv * .55 + 90.)) * smoothstep(.35, .6, mid);
	c = mix(c, c * vec3(.4, .38, .35), smoothstep(.5, .2, gr) * .5 + edge * .4);
	float ro = rr;
	if (paint) { float wear = smoothstep(.30, .58, fbm(uv * 2.6 + 4.) + (rr - .6) * .5 - crack); if (wear < .32) discard; c = mix(c, paint_color.rgb * .62 * mix(.6, 1., mid), wear * .85); ro *= .8; }
	c *= mix(1., .42, damp); ro = mix(ro, .30 + .18 * mid, damp); ro = mix(ro, .035, pud); c *= mix(1., .55, pud);
	vec2 sl = n3.xy * mix(1.1, .55, damp); sl *= (1. - pud * .97);
	float rfade = smoothstep(30., 7., cd) * g_rain; if (rfade > 0.) sl += ripples(uv, TIME) * (.38 * pud + .05 * damp) * rfade;
	sl += (vec2(vnoise(uv * 3. + TIME * .7), vnoise(uv * 3. - TIME * .6 + 7.)) - .5) * .012 * pud;
	float nv = clamp(dot(normalize(VIEW), NORMAL), 0., 1.); vec3 irid = .5 + .5 * cos(6.283 * (vec3(0., .33, .67) + fbm(uv * 1.7 + 3.) * 2.6 + nv * 1.2));
	ALBEDO = mix(c, c + irid * .012, oil * damp); SPECULAR = mix(.42, .55, pud); ROUGHNESS = ro; METALLIC = 0.;
	NORMAL = normalize((VIEW_MATRIX * vec4(sl.x, 1., -sl.y, 0.)).xyz);
}
