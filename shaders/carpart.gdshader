// Chrome, trim, liner, steel and cargo on a car: a scanned texture laid on along the main axis, dented with the paint.
shader_type spatial;
render_mode cull_disabled;
#include "common.gdshaderinc"
#include "cardent.gdshaderinc"
#include "street.gdshaderinc"
uniform vec4 tint : source_color = vec4(.05, .05, .05, 1.); uniform float metal = 0.; uniform float rough = .8; uniform float uv = 3.; uniform float bump = 1.; uniform float mottle = 0.;
uniform sampler2D t_c : source_color, hint_default_white, filter_linear_mipmap, repeat_enable; uniform sampler2D t_n : hint_normal, filter_linear_mipmap, repeat_enable; uniform sampler2D t_r : hint_default_white, filter_linear_mipmap, repeat_enable;
varying vec3 lp; varying vec3 ln;
void vertex() { lp = VERTEX; ln = NORMAL; float h = dents(lp); if (h > 0.) { VERTEX = dented(lp, h); NORMAL = normalize(NORMAL + (vec3(vnoise(lp.yz * 11.), vnoise(lp.xz * 11.), vnoise(lp.xy * 11.)) - .5) * h * 5.); } }
void fragment() {
	vec3 a = abs(ln); vec2 p = a.x > a.y && a.x > a.z ? lp.zy : (a.y > a.z ? lp.xz : lp.xy); p *= uv; vec3 c = texture(t_c, p).rgb * tint.rgb; vec3 n = texture(t_n, p).xyz * 2. - 1.; float h = dents(lp);
	c *= mix(1., .45 + fbm(p * .7), mottle); ALBEDO = mix(c, c * .4, clamp(h * 2. * vnoise(lp.zy * 60. + lp.x * 40.), 0., .7)); METALLIC = metal; ROUGHNESS = clamp(rough * mix(1., texture(t_r, p).g, step(.001, bump)) + h * .6 + mottle * .12 * fbm(p), .02, 1.); SPECULAR = .55;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(a.x > a.y && a.x > a.z ? vec3(0., n.y, n.x) : (a.y > a.z ? vec3(n.x, 0., n.y) : vec3(n.x, n.y, 0.)), 0.)).xyz * .4 * bump);
	if (metal > .5) { vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.)).xyz); vec3 wv = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.)).xyz); EMISSION = street_env(reflect(-wv, wn), (INV_VIEW_MATRIX * vec4(VERTEX, 1.)).xyz, clamp(rough + length(fwidth(wn)) * 1.5, 0., 1.)) * mix(c, vec3(1.), pow(1. - clamp(dot(wn, wv), 0., 1.), 5.)) * metal * .45; }
}
