// An old television with a camera's picture on it. alarm: a red edge, blinking.
shader_type spatial;
render_mode specular_disabled;
uniform sampler2D view : source_color, hint_default_black, filter_linear, repeat_disable;
uniform float seed = 0.; uniform float alarm = 0.;
void fragment() {
	vec2 uv = UV;
	vec2 q = uv * 2. - 1.; uv = (q * (1. + .035 * dot(q, q))) * .5 + .5; vec3 c = texture(view, uv).rgb; float l = dot(c, vec3(.3, .59, .11));
	c = mix(vec3(l) * vec3(.80, .96, 1.06), c, .28); float n = fract(sin(dot(floor(uv * vec2(420., 290.)) + floor(TIME * 14. + seed * 7.), vec2(12.9898, 78.233))) * 43758.5453);
	c = pow(max(c, 0.), vec3(.80)) * (.90 + .10 * sin(uv.y * 900.)) + (n - .5) * .05; c *= 1. + .10 * smoothstep(.06, 0., abs(fract(uv.y - TIME * .11 + seed * .3) - .5));
	c *= smoothstep(1.75, .55, length(q)); c *= step(abs(uv.x - .5), .5) * step(abs(uv.y - .5), .5);
	float edge = max(step(.46, abs(UV.x - .5)), step(.44, abs(UV.y - .5))) * alarm * step(.45, fract(TIME * 1.6));
	ALBEDO = vec3(0.); ROUGHNESS = 1.; METALLIC = 0.; EMISSION = mix(c * 1.25, vec3(1.3, .05, .02), edge);
}
