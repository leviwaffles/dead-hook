// Wheel wells, floor and cabin lining: plain dark material that takes the same dents as the paint around it.
shader_type spatial;
render_mode cull_disabled;
#include "common.gdshaderinc"
uniform vec4 tint : source_color = vec4(.02, .018, .016, 1.);
uniform sampler2D t_c : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
instance uniform vec4 dent0 : instance_index(5) = vec4(0.); instance uniform vec4 dent1 : instance_index(6) = vec4(0.); instance uniform vec4 dent2 : instance_index(7) = vec4(0.); instance uniform vec4 dent3 : instance_index(8) = vec4(0.);
varying vec3 lp;
float dent(vec3 p, vec4 d) { return d.w * smoothstep(.75, 0., length(p - d.xyz)); }
void vertex() {
	lp = VERTEX; float h = dent(lp, dent0) + dent(lp, dent1) + dent(lp, dent2) + dent(lp, dent3);
	if (h > 0.) { float cr = vnoise(lp.zy * 9. + lp.x * 5.) * 1.2 - .1; VERTEX -= normalize(vec3(lp.x, (lp.y - .7) * .6, lp.z * .7)) * h * (.55 + cr * .75); }
}
void fragment() { ALBEDO = texture(t_c, lp.zy * .7 + lp.x * .3).rgb * tint.rgb; ROUGHNESS = .95; METALLIC = .1; }
