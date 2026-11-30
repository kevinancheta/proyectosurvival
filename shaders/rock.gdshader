shader_type spatial;
// Roca con mineral, con aspecto natural.
//
// La roca es gris con manchas, estratos y grietas finas, y musgo en las caras que miran al cielo. El mineral se ve
// como en la naturaleza (no como pintura brillante): hierro = manchas de óxido; plata = motas metálicas claras;
// cobre = pátina verde y motas cobrizas; estaño = zonas oscuras con motas claras; oro = una veta de cuarzo
// con motas doradas; carbón = roca negra; azufre = costras amarillas. Las motas son metálicas y brillan.
//
// Las rocas del mundo se dibujan juntas con un MultiMesh y el alfa del color de cada copia dice qué son:
//   alfa = 0 -> roca común;  alfa = id / 8 -> id: 1 hierro, 2 plata, 3 cobre, 4 estaño, 5 oro, 6 carbón, 7 azufre.
// Todo sale de ruido 3D calculado sobre la forma de la roca: cada una es distinta y no se mueve.
// Para un objeto suelto (un trozo de mineral) se usa use_override con override_id.

uniform vec3 stone_color : source_color = vec3(0.50, 0.48, 0.45);
uniform vec3 stone_dark : source_color = vec3(0.22, 0.21, 0.20);
uniform vec3 moss_color : source_color = vec3(0.24, 0.32, 0.13);
uniform float object_scale = 1.0;     // para mallas de otro tamaño
uniform float shape_variation = 0.16; // cuánto se deforma cada roca (para que no sean todas iguales)
uniform bool use_override = false;    // true: ignora el color de la copia y usa override_id
uniform int override_id = 0;
uniform float override_seed = 0.37;

varying vec3 v_pos;
varying vec4 v_inst;
varying float v_seed;
varying vec3 v_wnormal;

float hash13(vec3 p3) {
	p3 = fract(p3 * 0.1031);
	p3 += dot(p3, p3.zyx + 31.32);
	return fract((p3.x + p3.y) * p3.z);
}

// Ruido de valores: manchas suaves (para el moteado y las pepitas).
float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(hash13(i), hash13(i + vec3(1.0, 0.0, 0.0)), f.x);
	float b = mix(hash13(i + vec3(0.0, 1.0, 0.0)), hash13(i + vec3(1.0, 1.0, 0.0)), f.x);
	float c = mix(hash13(i + vec3(0.0, 0.0, 1.0)), hash13(i + vec3(1.0, 0.0, 1.0)), f.x);
	float d = mix(hash13(i + vec3(0.0, 1.0, 1.0)), hash13(i + vec3(1.0, 1.0, 1.0)), f.x);
	return mix(mix(a, b, f.y), mix(c, d, f.y), f.z);
}

vec3 grad(vec3 i) {
	float h1 = hash13(i);
	float h2 = hash13(i + vec3(19.19));
	float a = h1 * 6.2831853;
	float z = h2 * 2.0 - 1.0;
	float r = sqrt(max(1.0 - z * z, 0.0));
	return vec3(r * cos(a), r * sin(a), z);
}

// Ruido de gradiente: sus "ceros" forman curvas largas, como las vetas.
float gnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float c000 = dot(grad(i), f);
	float c100 = dot(grad(i + vec3(1.0, 0.0, 0.0)), f - vec3(1.0, 0.0, 0.0));
	float c010 = dot(grad(i + vec3(0.0, 1.0, 0.0)), f - vec3(0.0, 1.0, 0.0));
	float c110 = dot(grad(i + vec3(1.0, 1.0, 0.0)), f - vec3(1.0, 1.0, 0.0));
	float c001 = dot(grad(i + vec3(0.0, 0.0, 1.0)), f - vec3(0.0, 0.0, 1.0));
	float c101 = dot(grad(i + vec3(1.0, 0.0, 1.0)), f - vec3(1.0, 0.0, 1.0));
	float c011 = dot(grad(i + vec3(0.0, 1.0, 1.0)), f - vec3(0.0, 1.0, 1.0));
	float c111 = dot(grad(i + vec3(1.0, 1.0, 1.0)), f - vec3(1.0, 1.0, 1.0));
	return mix(mix(mix(c000, c100, u.x), mix(c010, c110, u.x), u.y),
			mix(mix(c001, c101, u.x), mix(c011, c111, u.x), u.y), u.z);
}

// Color de la veta de cada mineral. Son uniforms con source_color: así Godot los convierte como corresponde
// al renderizador (si los pasáramos a lineal a mano saldrían más oscuros y saturados que los iconos).
uniform vec3 vein_1 : source_color = vec3(0.69, 0.34, 0.20);   // hierro
uniform vec3 vein_2 : source_color = vec3(0.84, 0.86, 0.91);   // plata
uniform vec3 vein_3 : source_color = vec3(0.87, 0.50, 0.26);   // cobre
uniform vec3 vein_4 : source_color = vec3(0.58, 0.67, 0.78);   // estaño
uniform vec3 vein_5 : source_color = vec3(0.96, 0.76, 0.20);   // oro
uniform vec3 vein_6 : source_color = vec3(0.10, 0.10, 0.12);   // carbón
uniform vec3 vein_7 : source_color = vec3(0.93, 0.85, 0.24);   // azufre

vec3 vein_color(int id) {
	vec3 c = vec3(0.80);
	if (id == 1) c = vein_1;
	else if (id == 2) c = vein_2;
	else if (id == 3) c = vein_3;
	else if (id == 4) c = vein_4;
	else if (id == 5) c = vein_5;
	else if (id == 6) c = vein_6;
	else if (id == 7) c = vein_7;
	return c;
}

float fbm(vec3 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 4; i++) {
		s += a * vnoise(p);
		p = p * 2.03 + vec3(11.7);
		a *= 0.5;
	}
	return s;
}

void vertex() {
	v_inst = COLOR;
	v_seed = fract(sin(dot(MODEL_MATRIX[3].xyz, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	float seed = use_override ? override_seed : v_seed;
	// Cada roca se deforma distinto, según su lugar.
	float bump = vnoise(VERTEX * 1.6 + vec3(seed * 40.0)) - 0.5;
	VERTEX *= 1.0 + shape_variation * 2.0 * bump;
	v_pos = VERTEX * object_scale;
	v_wnormal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	int id;
	float seed;
	if (use_override) {
		id = override_id;
		seed = override_seed;
	} else {
		id = int(floor(v_inst.a * 8.0 + 0.5));
		seed = v_seed;
	}

	vec3 p = v_pos + vec3(seed * 31.0, seed * 17.0, seed * 23.0);
	float big = fbm(p * 1.8);
	float fine = vnoise(p * 14.0);
	float strata = vnoise(vec3(p.x * 1.2, p.y * 9.0, p.z * 1.2) + vec3(big * 2.0));

	// Piedra: manchas grandes, grano fino y estratos suaves
	vec3 col = mix(stone_dark, stone_color, clamp(big * 1.3 + (fine - 0.5) * 0.35 + (strata - 0.5) * 0.3, 0.0, 1.0));
	float crack = (1.0 - smoothstep(0.0, 0.016, abs(gnoise(p * 3.3)))) * smoothstep(0.42, 0.62, vnoise(p * 5.0 + vec3(2.0)));
	col *= 1.0 - 0.38 * crack;

	float metal = 0.0;
	float rough = 0.93;

	// Mineral
	float seam = 1.0 - smoothstep(0.0, 0.05, abs(gnoise(p * 1.9 + vec3(3.1))));
	float fleck_n = vnoise(p * 42.0 + vec3(7.0));
	float patch = fbm(p * 3.4 + vec3(13.0));

	if (id == 1) {            // hierro: manchas de óxido
		float rust = smoothstep(0.38, 0.62, fbm(vec3(p.x * 3.0, p.y * 1.3, p.z * 3.0) + vec3(9.0)));
		col = mix(col, vec3(0.36, 0.20, 0.11) * (0.8 + 0.5 * fine), rust * 0.8);
		float f = smoothstep(0.80, 0.90, fleck_n);
		col = mix(col, vec3(0.15, 0.08, 0.06), f * 0.8);
		metal = f * 0.5;
		rough = mix(rough, 0.5, metal);
	} else if (id == 2) {     // plata: motas metálicas claras
		float f = max(smoothstep(0.76, 0.86, fleck_n), seam * 0.4);
		col = mix(col, vec3(0.78, 0.79, 0.80), f);
		metal = f * 0.8;
		rough = mix(rough, 0.4, f);
	} else if (id == 3) {     // cobre: pátina verde y motas cobrizas
		float green = smoothstep(0.50, 0.66, patch);
		col = mix(col, vec3(0.30, 0.46, 0.37) * (0.85 + 0.3 * fine), green * 0.75);
		float f = max(smoothstep(0.82, 0.90, fleck_n), seam * 0.6);
		col = mix(col, vec3(0.62, 0.36, 0.20), f);
		metal = f * 0.9;
		rough = mix(rough, 0.4, metal);
	} else if (id == 4) {     // estaño: zonas oscuras con motas claras
		col = mix(col, vec3(0.20, 0.17, 0.15), smoothstep(0.35, 0.60, patch) * 0.8);
		float f = smoothstep(0.84, 0.90, fleck_n);
		col = mix(col, vec3(0.64, 0.66, 0.68), f);
		metal = f;
		rough = mix(rough, 0.35, f);
	} else if (id == 5) {     // oro: veta de cuarzo con motas doradas
		col = mix(col, vec3(0.76, 0.74, 0.69), seam * 0.85);
		float g = max(smoothstep(0.86, 0.92, fleck_n), seam * smoothstep(0.55, 0.75, vnoise(p * 30.0)));
		col = mix(col, vec3(0.92, 0.72, 0.26), g);
		metal = g;
		rough = mix(rough, 0.22, g);
	} else if (id == 6) {     // carbón: roca negra y algo brillante
		float l = 0.05 + 0.06 * big + 0.04 * strata;
		col = vec3(l, l, l * 1.05) * (1.0 - 0.4 * crack);
		rough = 0.72 - 0.2 * smoothstep(0.75, 0.90, fleck_n);
	} else if (id == 7) {     // azufre: costras amarillas
		float s = smoothstep(0.50, 0.64, patch);
		col = mix(col, vec3(0.74, 0.67, 0.22) * (0.85 + 0.3 * fine), s * 0.9);
		col = mix(col, vec3(0.82, 0.78, 0.45), s * smoothstep(0.60, 0.85, fine) * 0.5);
		rough = mix(rough, 0.75, s);
	}

	// Musgo en las caras que miran hacia arriba (no en el carbón) y suciedad abajo
	float up = clamp(v_wnormal.y, 0.0, 1.0);
	float moss = smoothstep(0.55, 0.90, up) * smoothstep(0.50, 0.68, fbm(p * 3.2 + vec3(5.0)));
	col = mix(col, moss_color * (0.8 + 0.4 * vnoise(p * 18.0)), moss * 0.85 * (id == 6 ? 0.0 : 1.0));
	col *= mix(0.62, 1.0, smoothstep(-0.55, -0.1, v_pos.y));

	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
}
