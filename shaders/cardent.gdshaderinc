// Dents shared by everything on a car's body, so lamps, grille, chrome and glass move with the metal they are fixed to.
instance uniform vec4 dent0 : instance_index(5) = vec4(0.); instance uniform vec4 dent1 : instance_index(6) = vec4(0.); instance uniform vec4 dent2 : instance_index(7) = vec4(0.); instance uniform vec4 dent3 : instance_index(8) = vec4(0.);
float dent(vec3 p, vec4 d) { return d.w * smoothstep(.75, 0., length(p - d.xyz)); }
float dents(vec3 p) { return dent(p, dent0) + dent(p, dent1) + dent(p, dent2) + dent(p, dent3); }
vec3 dented(vec3 p, float h) { float cr = vnoise(p.zy * 9. + p.x * 5.) * 1.2 - .1; return p - normalize(vec3(p.x, (p.y - .7) * .6, p.z * .7)) * h * (.55 + cr * .75); }
