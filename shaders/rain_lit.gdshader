// Lit rain: drops catch nearby lamps and headlights. Fewer instances than the ambient layer.
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, specular_disabled, diffuse_lambert_wrap, vertex_lighting;
#include "common.gdshaderinc"
global uniform vec3 g_wind;
uniform vec3 box = vec3(22., 13., 22.); uniform float roof_y = -100.; uniform float near_clip = .4;
varying float a;
void vertex() {
	vec4 s = INSTANCE_CUSTOM; vec3 v = vec3(g_wind.x, -10.5 * (.85 + .3 * s.w), g_wind.z); vec3 p = s.xyz * box + v * TIME; vec3 c = CAMERA_POSITION_WORLD; p = mod(p - c + box * .5, box) - box * .5 + c; vec3 dir = normalize(v); vec3 toc = normalize(c - p); vec3 side = normalize(cross(dir, toc)); float d = length(c - p); float w = max(.0026, d * .0021);
	vec3 wp = p + side * VERTEX.x * w + dir * VERTEX.y * (.34 + s.w * .2); a = smoothstep(near_clip, near_clip + 1.2, d) * smoothstep(box.x * .5, box.x * .3, d) * (.0026 / w) * (wp.y > roof_y ? 1. : 0.) * g_rain; VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.)).xyz; NORMAL = toc;
}
void fragment() { float e = 1. - abs(UV.x * 2. - 1.); ALBEDO = vec3(.95); ALPHA = a * e * smoothstep(0., .3, UV.y) * smoothstep(1., .6, UV.y) * .34; BACKLIGHT = vec3(1.); }
