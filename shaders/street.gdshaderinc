// What a shiny car sees of the street at night: lamps overhead where they would really hang, lit windows and signs along the fronts, wet road below.
// The renderer only reflects what is on the screen, so without this, paint, glass and chrome have nothing to show and go flat black.
uniform float street : hint_range(0., 2.) = 1.;
vec3 street_env(vec3 r, vec3 at, float rough) {
	vec3 c = mix(vec3(.050, .040, .034), vec3(.014, .017, .026), smoothstep(-.05, .7, r.y));
	c = mix(c, vec3(.020, .015, .011), smoothstep(.02, -.12, r.y));
	if (r.y > .03) { // lamps: a row over each kerb, long bars of light because the paint is never quite flat
		float t = (6.4 - at.y) / r.y; vec2 q = at.xz + r.xz * t; vec2 s = vec2(13., 11.); vec2 id = floor(q / s); vec2 d = q - (id + .5) * s; float far = exp(-t * .035); float w = mix(.55, 2.6, rough) * (1. + t * .03);
		c += vec3(1., .60, .27) * 15. * far * exp(-dot(d, d) / (w * w)) / (1. + rough * 7.) * step(.25, hash12(id + 4.));
	}
	float up = smoothstep(-.01, .05, r.y) * smoothstep(.62, .30, r.y); // the fronts
	if (up > 0.) {
		float t = 14. / max(length(r.xz), .2); vec3 q = at + r * t; float a = atan(r.z, r.x) * 9.; vec2 g = vec2(a + floor((at.x + at.z) * .04), q.y * .42); vec2 id = floor(g); vec2 f = abs(fract(g) - .5); float soft = mix(.07, .5, rough);
		float on = step(.74, hash12(id)); float pane = smoothstep(.34, .34 - soft, f.x) * smoothstep(.36, .36 - soft, f.y); c += vec3(1., .66, .34) * on * pane * .55 * up * (.4 + hash12(id + 9.));
		float h = hash12(vec2(id.x, 41.)); vec3 neon = h > .90 ? vec3(1., .10, .06) : (h > .82 ? vec3(.12, .45, 1.) : (h > .66 ? vec3(1., .75, .45) : vec3(0.))); c += neon * smoothstep(.10 + soft * .2, .0, abs(r.y - .13)) * smoothstep(.5, .1, f.x) * .60;
	}
	return c * street;
}
