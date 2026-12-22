// Rain-soaked clothing and skin from scanned character textures.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "common.gdshaderinc"
uniform sampler2D t_c : source_color, filter_linear_mipmap_anisotropic; uniform sampler2D t_n : hint_normal, filter_linear_mipmap_anisotropic; uniform sampler2D t_weave : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_n = true; uniform bool cut = false; uniform vec4 tint : source_color = vec4(1.); uniform float desat = .35; uniform float weave = .35; uniform float dry = 0.;
varying vec3 wn;
void vertex() { wn = (MODEL_MATRIX * vec4(NORMAL, 0.)).xyz; }
void fragment() {
	vec4 c = texture(t_c, UV); if (cut && c.a < .45) discard; float l = dot(c.rgb, vec3(.3, .59, .11)); vec3 a = mix(c.rgb, vec3(l), desat) * tint.rgb; float w = g_wet * (1. - dry); float up = clamp(wn.y * .6 + .5, 0., 1.);
	ALBEDO = a * mix(.9, .50, w * (.5 + .5 * up)); ROUGHNESS = mix(.86, .42, w * (.35 + .5 * up)); SPECULAR = .42; vec3 n = has_n ? texture(t_n, UV).xyz : vec3(.5, .5, 1.); vec3 wv = texture(t_weave, UV * 26.).xyz; NORMAL_MAP = vec3(n.xy + (wv.xy - .5) * weave * smoothstep(5., .8, length(VERTEX)), 1.); NORMAL_MAP_DEPTH = 1.1; RIM = .25; RIM_TINT = .4;
}
