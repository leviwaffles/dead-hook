// Rain streaks: every quad is one drop, wrapped in a box around the camera and stretched along its fall.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "common.gdshaderinc"
global uniform vec3 g_wind; global uniform float g_flash;
uniform vec3 box = vec3(16., 12., 16.); uniform float speed = 11.; uniform float width = .0022; uniform float len = .42; uniform float bright = .30; uniform float roof_y = -100.; uniform float near_clip = .25;
varying float a; varying float fx;
void vertex() {
	vec4 s = INSTANCE_CUSTOM; vec3 v = vec3(g_wind.x, -speed * (.85 + .3 * s.w), g_wind.z); vec3 p = s.xyz * box + v * TIME; vec3 c = CAMERA_POSITION_WORLD; p = mod(p - c + box * .5, box) - box * .5 + c;
	vec3 dir = normalize(v); vec3 toc = normalize(c - p); vec3 side = normalize(cross(dir, toc)); float d = length(c - p); float w = max(width, d * .0021); vec3 wp = p + side * VERTEX.x * w + dir * VERTEX.y * len * (.7 + s.w * .6);
	a = bright * smoothstep(near_clip, near_clip + .9, d) * smoothstep(box.x * .5, box.x * .32, d) * (width / w) * (wp.y > roof_y ? 1. : 0.) * g_rain; fx = UV.x; POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wp, 1.); VERTEX = wp;
}
void fragment() { float e = 1. - abs(UV.x * 2. - 1.); float t = smoothstep(0., .3, UV.y) * smoothstep(1., .6, UV.y); ALBEDO = vec3(.62, .70, .82) * a * e * t * (1. + g_flash * 4.); }
