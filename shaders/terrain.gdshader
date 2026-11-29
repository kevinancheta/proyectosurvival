shader_type spatial;
// Terreno: superficie suave con detalle de pasto, tierra, arena, roca y nieve.
// El color de fondo de cada región viene en el color del vértice (COLOR); los pesos de cada capa en UV y UV2:
//   UV = (camino de tierra, arena), UV2 = (roca, nieve).
// Todo el detalle sale de dos texturas de ruido generadas por código (ver terrain_material.gd).

uniform sampler2D noise_a : repeat_enable, filter_linear_mipmap;   // ruido suave: manchas, variación de color
uniform sampler2D noise_b : repeat_enable, filter_linear_mipmap;   // celular: grietas, piedritas, granos
uniform float bump_grass = 0.05;   // altura del relieve fino en metros
uniform float bump_rock = 0.22;

varying vec3 wpos;
varying vec4 wts;

vec3 lin(vec3 c) {
	return pow(c, vec3(2.2));
}

void vertex() {
	wpos = VERTEX;   // los chunks están en el origen: la posición del vértice ya es de mundo
	wts = vec4(UV, UV2);
}

void fragment() {
	vec2 p = wpos.xz;
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);

	float n_big = texture(noise_a, p * 0.0061).r;    // manchas enormes (~30 m)
	float n_mid = texture(noise_a, p * 0.037).r;     // matas (~5 m)
	float n_fine = texture(noise_a, p * 0.31).r;     // detalle fino (~0,5 m)
	float n_cell = texture(noise_b, p * 0.9).r;      // granos

	// ---- Pasto: el color de la región, con manchas claras/oscuras, zonas secas y detalle fino
	vec3 base = COLOR.rgb;   // Godot ya entrega el color de vértice en espacio lineal
	vec3 grass = base * (0.70 + 0.60 * n_mid) * (0.84 + 0.32 * n_fine);
	grass = mix(grass, grass * vec3(1.30, 1.12, 0.62), smoothstep(0.52, 0.85, n_big) * 0.55);
	grass *= 0.90 + 0.20 * n_cell;

	// ---- Tierra (caminos)
	vec3 dirt = lin(mix(vec3(0.58, 0.46, 0.32), vec3(0.76, 0.64, 0.47), n_mid));
	dirt *= 0.78 + 0.44 * n_fine;
	dirt = mix(dirt, lin(vec3(0.58, 0.54, 0.48)), smoothstep(0.80, 0.92, n_cell) * 0.55);   // piedritas

	// ---- Arena (playa), con ondas suaves
	float ripple = sin(p.x * 0.55 + n_big * 18.0 + p.y * 0.2) * 0.5 + 0.5;
	vec3 sand = lin(mix(vec3(0.64, 0.58, 0.43), vec3(0.78, 0.71, 0.52), n_mid));
	sand *= 0.88 + 0.12 * ripple + 0.12 * n_fine;

	// ---- Roca: se proyecta desde los tres ejes para que no se estire en las paredes
	vec3 tw = pow(abs(wn), vec3(5.0));
	tw /= (tw.x + tw.y + tw.z);
	float rc = texture(noise_b, wpos.zy * 0.09).r * tw.x + texture(noise_b, wpos.xz * 0.09).r * tw.y + texture(noise_b, wpos.xy * 0.09).r * tw.z;
	float rm = texture(noise_a, wpos.zy * 0.21).r * tw.x + texture(noise_a, wpos.xz * 0.21).r * tw.y + texture(noise_a, wpos.xy * 0.21).r * tw.z;
	vec3 rock = lin(mix(vec3(0.40, 0.38, 0.35), vec3(0.72, 0.69, 0.64), rm));
	rock *= 0.78 + 0.40 * rc;

	// ---- Nieve
	vec3 snow = lin(vec3(0.93, 0.95, 0.98)) * (0.93 + 0.07 * n_fine);

	// ---- Mezcla de capas: los bordes se rompen con ruido para que no se vean como líneas
	float jit = (n_fine - 0.5) * 0.55;
	float w_road = smoothstep(0.30, 0.62, wts.x + jit);
	float w_sand = smoothstep(0.30, 0.62, wts.y + jit);
	float w_rock = smoothstep(0.30, 0.62, wts.z + jit * 1.2);
	float w_snow = smoothstep(0.30, 0.62, wts.w + jit);

	vec3 col = grass;
	col = mix(col, dirt, w_road);
	col = mix(col, sand, w_sand);
	col = mix(col, rock, w_rock);
	col = mix(col, snow, w_snow);

	// ---- Relieve fino (bump por derivadas, sin necesitar mapas de normales)
	float h = mix(n_fine * 0.65 + n_cell * 0.35, rc * 0.7 + rm * 0.3, w_rock);
	h = mix(h, 0.5, w_snow * 0.8);
	float strength = mix(bump_grass, bump_rock, w_rock);
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	NORMAL = normalize(abs(det) * NORMAL - strength * grad);

	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
