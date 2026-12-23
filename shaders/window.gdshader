// Building window: a pane of wet glass over a ray-traced room (walls, floor, furniture blocks, curtains, blinds, TV flicker).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "common.gdshaderinc"
global uniform float g_power;
uniform sampler2D t_wall : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 room = vec3(1.0, 1.7, 3.4); // width scale, height, depth
varying vec3 opos; varying vec3 odir; varying flat vec4 inst; varying vec3 onrm;
void vertex() { inst = INSTANCE_CUSTOM; opos = VERTEX; vec3 cam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.)).xyz; odir = VERTEX - cam; onrm = NORMAL; }
void fragment() {
	// quad faces +Z locally, x -.5...5, y -.5...5; metres are applied through UV2-less scale in inst.w
	float seed = inst.x; float lit = inst.y; vec3 rd = normalize(odir); vec3 p = opos; vec3 ro = vec3(p.xy, 0.);
	vec3 lo = vec3(-1. - fract(seed * 7.3), -.95, -room.z * (.7 + fract(seed * 3.1) * .7)), hi = vec3(1. + fract(seed * 5.7), 1.15, 0.);
	vec3 inv = 1. / (rd + vec3(1e-5)); vec3 tb = max((lo - ro) * inv, (hi - ro) * inv); float t = min(tb.x, min(tb.y, tb.z)); vec3 h = ro + rd * t; vec3 nr = t == tb.x ? vec3(1, 0, 0) : (t == tb.y ? vec3(0, 1, 0) : vec3(0, 0, 1));
	vec2 wuv = t == tb.x ? h.zy : (t == tb.y ? h.xz : h.xy); vec3 wc = texture(t_wall, wuv * .45 + seed).rgb; vec3 hue = .5 + .5 * cos(6.28 * (vec3(0., .12, .22) + seed * 3.7)); wc = mix(wc, vec3(dot(wc, vec3(.33))), .6) * mix(vec3(.85, .72, .55), hue, .28);
	if (t == tb.y && rd.y < 0.) wc *= vec3(.38, .25, .16);
	if (t == tb.z) { vec2 fr = abs(h.xy - vec2(.3 - fract(seed * 11.) * .8, .25)) - vec2(.28, .2); float f = max(fr.x, fr.y); if (f < 0.) wc = f > -.035 ? vec3(.05, .03, .02) : hue * .35; vec2 dr = abs(h.xy - vec2(-1.1 + fract(seed * 17.) * 2.4, -.25)) - vec2(.38, .72); if (max(dr.x, dr.y) < 0.) wc = vec3(.10, .07, .05); }
	// furniture silhouettes on two depth planes
	for (int i = 0; i < 2; i++) { float z = i == 0 ? -.9 : -1.9; float tt = (z - ro.z) / rd.z; if (tt > 0. && tt < t) { vec2 q = ro.xy + rd.xy * tt; float hs = hash12(vec2(floor(q.x * 1.6 + seed * 31.), float(i) + seed * 9.)); if (q.y < -.95 + hs * (i == 0 ? .62 : 1.35) && hs > .25 && q.x > lo.x && q.x < hi.x) { wc = mix(vec3(.08, .05, .035), hue * .15, hs * .5) * (.7 + .5 * vnoise(q * 9.)); t = tt; h = ro + rd * tt; } } }
	vec3 lp = vec3(.25 * sin(seed * 40.), .85, lo.z * .5); float d = length(h - lp); vec3 warm = mix(vec3(1., .60, .26), vec3(.72, .85, 1.), step(.80, fract(seed * 13.7))); float fl = 1.; float mode = fract(seed * 29.3);
	if (mode > .88) { fl = .55 + .45 * step(.35, vnoise(vec2(TIME * 9., seed * 99.))) * step(.2, vnoise(vec2(TIME * 1.7, seed * 9.))); }
	vec3 lcol = warm * fl; if (mode < .16) { float tv = .35 + .65 * vnoise(vec2(TIME * 5., seed * 50.)) * vnoise(vec2(TIME * 1.3 + 5., seed * 70.)) * 1.8; lcol = vec3(.30, .48, 1.) * tv; }
	vec3 inside = wc * lcol * lit * (1.5 / (.35 + d * d * .55)); inside += lcol * lit * 1.8 * smoothstep(.16, .10, length(h - lp)); 
	// curtains or blinds just behind the glass
	float cm = fract(seed * 19.1); float cov = 0.; vec3 cc = vec3(0.); vec2 g = p.xy * vec2(1., 1.) + rd.xy / max(-rd.z, .2) * .05; float open = .16 + fract(seed * 23.) * .34;
	if (cm < .45) { cov = smoothstep(open - .02, open, abs(g.x)) ; float fold = .5 + .5 * sin(g.x * 62. + sin(g.y * 3.) * .8); cc = mix(vec3(.75, .62, .45), hue, .35) * (.35 + .65 * fold); }
	else if (cm < .75) { float dn = .5 - fract(seed * 37.) * .95; cov = step(dn, g.y) * smoothstep(.0, .25, fract(g.y * 24.)); cc = vec3(.62, .58, .5) * (.4 + .6 * fract(g.y * 24.)); }
	inside = mix(inside, cc * (lcol * lit * .42 + .004), cov);
	float broken = step(.965, fract(seed * 53.)); inside *= 1. - broken * .8; float dirt = fbm(p.xy * 5. + seed * 20.); vec3 run = runnels(p.xy * 1.6 + seed, TIME) * g_rain; float cd = length(VERTEX); float nr2 = smoothstep(18., 5., cd);
	ALBEDO = vec3(.012, .014, .016) + vec3(.05) * smoothstep(.5, .85, dirt); ROUGHNESS = mix(.06, .42, smoothstep(.45, .8, dirt)); SPECULAR = .7; METALLIC = 0.; EMISSION = (inside * (1. - .45 * smoothstep(.45, .9, dirt)) * 1.5) * g_power;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(run.xy * .5 * nr2 + (vec2(vnoise(p.xy * 2. + seed * 9.), vnoise(p.yx * 2. + seed * 5.)) - .5) * .05, 0., 0.)).xyz);
}
