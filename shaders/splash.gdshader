// Tiny crown splashes on the ground around the camera.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "common.gdshaderinc"
uniform float area = 15.; varying float t; varying float al;
void vertex() {
	vec4 s = INSTANCE_CUSTOM; float rate = 2.6 + s.w; float k = TIME * rate + s.z * 9.; t = fract(k); vec2 h = hash22(vec2(floor(k), s.x * 917.)); vec3 c = CAMERA_POSITION_WORLD; vec2 p = mod((h + s.xy) * area - c.xz + area * .5, area) - area * .5 + c.xz;
	bool walk = (abs(p.x) < 60. && abs(p.y) < 34. && !(abs(p.x) < 4.)) || abs(p.x) > 72. || abs(p.y) > 46.; bool inside = (abs(p.x) < 56. && abs(p.y) < 30. && abs(p.x) > 4. && !(p.x > 4. && p.x < 30. && p.y < -4.)) || (abs(p.y) > 50. && abs(p.x) < 56.) || (abs(p.x) > 76. && abs(p.y) < 30.) || (abs(p.x) > 76. && abs(p.y) > 50.);
	vec3 wp = vec3(p.x, walk ? .155 : .008, p.y); vec3 r = normalize(vec3(INV_VIEW_MATRIX[0].x, 0., INV_VIEW_MATRIX[0].z)); float sz = .018 + .030 * t; wp += r * VERTEX.x * sz * 1.5 + vec3(0., 1., 0.) * (VERTEX.y + .5) * sz * 1.3 * (1. - t * .4); float d = length(c - wp); al = inside ? 0. : smoothstep(area * .5, area * .3, d) * g_rain; POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wp, 1.); VERTEX = wp;
}
void fragment() { vec2 p = UV * 2. - 1.; p.y = -p.y; float r = length(p * vec2(1., .7) - vec2(0., -.7)); float c = smoothstep(.12, .0, abs(r - (.35 + t * .5))) * step(-.75, p.y) + smoothstep(.12, 0., length(p - vec2(sin(t * 9.) * .3, .2 - t * .3))) * .5; ALBEDO = vec3(.45, .52, .62) * c * (1. - t) * .28 * al; }
