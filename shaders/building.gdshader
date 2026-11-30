shader_type spatial;
// Materiales de las construcciones. El constructor de mallas marca cada cara con un tipo de material en UV.x
// y con coordenadas en metros en UV2; el color de vértice es el tono base.
//   0 = liso (solo color)   1 = madera (veta a lo largo de UV2.x)   2 = paja (hebras a lo largo de UV2.x)
//   3 = tablones (juntas cada 20 cm a lo ancho de UV2.y)   4 = piedra (bloques con mortero)   5 = testa de tronco (anillos)
//   6 = hierro viejo con óxido

uniform sampler2D noise_a : repeat_enable, filter_linear_mipmap;   // ruido suave
uniform sampler2D noise_b : repeat_enable, filter_linear_mipmap;   // celular (grietas, piedras)

varying vec2 tuv;
varying float tkind;

float hash11(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

void vertex() {
	tuv = UV2;
	tkind = UV.x;
}

void fragment() {
	int k = int(tkind + 0.5);
	vec3 base = COLOR.rgb;
	vec3 col = base;
	float h = 0.5;
	float bump = 0.0;

	if (k == 1) {
		// Madera: veta larga a lo largo de u, grietas finas y variación de tono
		float g1 = texture(noise_a, vec2(tuv.x * 0.10, tuv.y * 2.0)).r;
		float g2 = texture(noise_a, vec2(tuv.x * 0.37 + 0.31, tuv.y * 6.5)).r;
		float crack = 1.0 - smoothstep(0.0, 0.06, texture(noise_b, vec2(tuv.x * 0.14, tuv.y * 3.5)).r);
		col = base * (0.62 + 0.62 * g1) * (0.86 + 0.28 * g2);
		col *= 1.0 - 0.45 * crack;
		h = g1 * 0.5 + g2 * 0.3 - crack * 0.5;
		bump = 0.025;
	} else if (k == 2) {
		// Paja: hebras que bajan por la pendiente (u), hileras de atado y manchas viejas
		float s = tuv.x;
		float t = tuv.y;
		float strands = texture(noise_a, vec2(t * 8.0, s * 0.30)).r;
		float fine = texture(noise_a, vec2(t * 23.0 + 0.17, s * 0.9)).r;
		float big = texture(noise_a, vec2(t * 0.35, s * 0.35)).r;
		float course = fract(s / 0.42 + 0.35 * texture(noise_a, vec2(t * 0.9, 0.0)).r);
		float line = 1.0 - smoothstep(0.0, 0.10, course);
		col = base * (0.60 + 0.75 * strands) * (0.85 + 0.30 * fine);
		col = mix(col, col * vec3(0.55, 0.52, 0.42), smoothstep(0.55, 0.90, big) * 0.7);
		col = mix(col, vec3(0.05, 0.09, 0.02), smoothstep(0.78, 0.95, big) * 0.30);
		col *= 1.0 - 0.45 * line;
		h = strands * 0.6 + fine * 0.3 - line * 0.6;
		bump = 0.05;
	} else if (k == 3) {
		// Tablones: juntas oscuras, tono distinto por tablón y veta
		float pl = tuv.y / 0.20;
		float id = floor(pl);
		float f = fract(pl);
		float seam = smoothstep(0.0, 0.07, f) * smoothstep(1.0, 0.93, f);
		float g1 = texture(noise_a, vec2(tuv.x * 0.12 + id * 0.37, tuv.y * 2.5)).r;
		float g2 = texture(noise_a, vec2(tuv.x * 0.50 + id * 0.11, tuv.y * 8.0)).r;
		col = base * (0.68 + 0.50 * g1) * (0.90 + 0.20 * g2) * (0.88 + 0.24 * hash11(id));
		col *= 0.35 + 0.65 * seam;
		h = seam * 0.7 + g1 * 0.2;
		bump = 0.03;
	} else if (k == 4) {
		// Piedra: bloques redondeados con mortero entre ellos
		float d = texture(noise_b, tuv * 0.33).r;
		float stone = smoothstep(0.015, 0.075, d);
		float tone = texture(noise_a, tuv * 0.22).r;
		float grain = texture(noise_a, tuv * 2.6).r;
		vec3 sc = base * (0.62 + 0.70 * tone) * (0.86 + 0.28 * grain);
		col = mix(vec3(0.20, 0.19, 0.17), sc, stone);
		h = stone * (0.6 + 0.4 * grain);
		bump = 0.05;
	} else if (k == 5) {
		// Testa del tronco: anillos de crecimiento y centro más oscuro
		float r = length(tuv);
		float warp = texture(noise_a, tuv * 0.9).r;
		float rings = 0.5 + 0.5 * sin(r * 42.0 + warp * 4.0);
		col = base * mix(0.70, 1.15, rings);
		col *= 0.80 + 0.20 * smoothstep(0.0, 0.05, r);
		h = rings * 0.5;
		bump = 0.012;
	} else if (k == 6) {
		// Hierro viejo: tono desparejo y manchas de óxido
		float n1 = texture(noise_a, tuv * 6.0).r;
		float n2 = texture(noise_b, tuv * 9.0).r;
		float rust = smoothstep(0.55, 0.85, texture(noise_a, tuv * 2.3 + 7.0).r);
		vec3 iron = base * (0.70 + 0.60 * n1);
		col = mix(iron, vec3(0.30, 0.14, 0.06) * (0.70 + 0.60 * n2), rust * 0.55);
		h = n1 * 0.5 + n2 * 0.3;
		bump = 0.01;
	}

	if (bump > 0.0) {
		vec3 dpdx = dFdx(VERTEX);
		vec3 dpdy = dFdy(VERTEX);
		vec3 r1 = cross(dpdy, NORMAL);
		vec3 r2 = cross(NORMAL, dpdx);
		float det = dot(dpdx, r1);
		vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
		NORMAL = normalize(abs(det) * NORMAL - bump * grad);
	}

	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
