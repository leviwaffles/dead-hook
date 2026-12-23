// Wheel wells, floor and cabin lining: plain dark material that takes the same dents as the paint around it.
shader_type spatial;
render_mode cull_disabled;
#include "common.gdshaderinc"
#include "cardent.gdshaderinc"
uniform vec4 tint : source_color = vec4(.02, .018, .016, 1.);
uniform sampler2D t_c : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
varying vec3 lp;
void vertex() {
	lp = VERTEX; float h = dent(lp, dent0) + dent(lp, dent1) + dent(lp, dent2) + dent(lp, dent3);
	if (h > 0.) { VERTEX = dented(lp, h); }
}
void fragment() { ALBEDO = texture(t_c, lp.zy * .7 + lp.x * .3).rgb * tint.rgb; ROUGHNESS = .95; METALLIC = .1; }
