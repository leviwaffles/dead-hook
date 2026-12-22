// Car paint: flake base, clear coat, door/hood seams, grime skirt, beaded and running water, dents pushed in at impact points.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "common.gdshaderinc"
uniform sampler2D t_scr : hint_default_black, filter_linear_mipmap, repeat_enable;
instance uniform vec4 col : source_color, instance_index(0) = vec4(.05, .06, .08, 1.);
instance uniform vec4 col2 : source_color, instance_index(1) = vec4(0., 0., 0., 0.); // lower/two-tone colour, a = use
instance uniform float dirt : instance_index(2) = .5;
instance uniform float age : instance_index(3) = .35;
instance uniform float wet_local : instance_index(4) = 1.;
instance uniform vec4 dent0 : instance_index(5) = vec4(0.); instance uniform vec4 dent1 : instance_index(6) = vec4(0.); instance uniform vec4 dent2 : instance_index(7) = vec4(0.); instance uniform vec4 dent3 : instance_index(8) = vec4(0.);
uniform vec4 doors = vec4(0., 1., 99., 99.); uniform float hood_z = -1.; uniform float deck_z = 1.; uniform float belt = .95; uniform float rock = .24; uniform float half_w = .97; uniform vec2 axles = vec2(-1.5, 1.4); uniform float arch_r = .42;
varying vec3 lp; varying vec3 ln;
float dent(vec3 p, vec4 d) { return d.w * smoothstep(.75, 0., length(p - d.xyz)); }
void vertex() {
	lp = VERTEX; ln = NORMAL; float h = dent(lp, dent0) + dent(lp, dent1) + dent(lp, dent2) + dent(lp, dent3);
	if (h > 0.) { float cr = vnoise(lp.zy * 9. + lp.x * 5.) * 1.2 - .1; VERTEX -= normalize(vec3(lp.x, (lp.y - .7) * .6, lp.z * .7)) * h * (.55 + cr * .75); NORMAL = normalize(NORMAL + (vec3(vnoise(lp.yz * 11.), vnoise(lp.xz * 11.), vnoise(lp.xy * 11.)) - .5) * h * 5.); }
}
float line(float d) { return smoothstep(.0055, .0025, abs(d)); }
void fragment() {
	float side = smoothstep(.55, .75, abs(ln.x)); float upn = smoothstep(.6, .8, ln.y); float cd = length(VERTEX); float seam = 0.; vec2 bev = vec2(0.);
	if (side > .3 && lp.y > rock + .06) { for (int i = 0; i < 4; i++) { float d = lp.z - doors[i] + (lp.y < rock + .25 ? 0. : 0.); seam = max(seam, line(d)); bev.x += d * exp(-d * d * 9000.) * 60.; } if (lp.z > doors.x && lp.z < max(doors.y, doors.z > 50. ? doors.y : doors.z)) seam = max(seam, line(lp.y - rock - .075)); }
	if (upn > .3 && lp.y < belt + .15) { if (lp.z < hood_z + .02) seam = max(seam, line(abs(lp.x) - half_w * .84)); if (lp.z > deck_z) { seam = max(seam, line(abs(lp.x) - half_w * .80)); seam = max(seam, line(lp.z - deck_z - .03)); } if (lp.z < 0.) seam = max(seam, line(lp.z - hood_z - .015)); }
	seam *= smoothstep(26., 12., cd);
	vec3 c = col.rgb; if (col2.a > .5) c = mix(c, col2.rgb, step(abs(lp.y - (rock + (belt - rock) * .22)), (belt - rock) * .22));
	float n1 = fbm(lp.zy * 3. + lp.x * 2.); float scr = texture(t_scr, lp.zy * .9 + lp.x).r * age; float h = dent(lp, dent0) + dent(lp, dent1) + dent(lp, dent2) + dent(lp, dent3);
	float arch = 0.; for (int i = 0; i < 2; i++) arch = max(arch, smoothstep(arch_r + .16, arch_r, length(vec2(lp.z - axles[i], lp.y - arch_r + .06)))) ; 
	float rst = smoothstep(.62, .74, n1 + arch * .22 * side + smoothstep(rock + .1, rock, lp.y) * .15) * age * 1.6; float gm = clamp(smoothstep(rock + .45, rock, lp.y) * .9 + arch * .4, 0., 1.) * dirt * (.5 + n1);
	c = mix(c, vec3(.10, .042, .018) * (.6 + n1), clamp(rst, 0., 1.)); c = mix(c, vec3(.028, .025, .022), clamp(gm, 0., .85)); c = mix(c, c * .5 + vec3(.05), clamp(scr * .5 + h * 2. * vnoise(lp.zy * 60.), 0., .8));
	float ro = .32 + age * .22 + gm * .4 + rst * .4;
	float w = g_wet * wet_local; float near = smoothstep(9., 3., cd); vec2 nsl = vec2(0.); float bead = 0.;
	if (near > 0. && w > 0.) { vec2 q = (abs(ln.x) > .6 ? lp.zy : lp.xz) * 62.; vec2 id = floor(q); vec2 hh = hash22(id); vec2 f = fract(q) - .5 - (hh - .5) * .5; float rad = .12 + .26 * hh.x * hh.y; float d = length(f); bead = smoothstep(rad, rad * .75, d) * step(.42, hh.y) * near * w; nsl += f / max(rad, .01) * bead * .55; vec3 run = runnels((abs(ln.x) > .6 ? lp.zy : lp.xy) * 1.4, TIME * (1. + 0.)); nsl += run.xy * near * .35 * side * w; }
	c *= 1. - seam * .93; float spark = pow(hash12(floor(lp.zy * 900.) + floor(lp.x * 900.)), 24.) * smoothstep(5., 1.5, cd) * .12;
	ALBEDO = c + spark * c; METALLIC = .25 * (1. - gm) * (1. - rst); SPECULAR = .5; ROUGHNESS = clamp(mix(ro, ro * .75, w), .1, 1.); CLEARCOAT = (1. - seam) * clamp(1. - gm * .8 - rst - age * .25, .05, 1.); CLEARCOAT_ROUGHNESS = mix(.12 + age * .25, .05, w);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(0., nsl.y, nsl.x, 0.)).xyz + (VIEW_MATRIX * MODEL_MATRIX * vec4(0., 0., bev.x * side, 0.)).xyz * .25 * smoothstep(20., 6., cd));
	if (!FRONT_FACING) { ALBEDO = vec3(.01); CLEARCOAT = 0.; }
}
