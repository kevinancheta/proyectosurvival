shader_type spatial;
// Roca con vetas de mineral, como los iconos de la mochila.
//
// Las rocas del mundo se dibujan todas juntas con un MultiMesh y el color de cada copia dice qué es:
//   alfa = 0      -> roca común (su tono de gris sale de dónde está).
//   alfa = id / 8 -> roca con mineral; id: 1 hierro, 2 plata, 3 cobre, 4 estaño, 5 oro, 6 carbón, 7 azufre.
// El color de cada veta son los uniforms vein_1..vein_7 (los mismos que VEIN_COLORS de rock_material.gd).
// Las vetas salen de un ruido en 3D calculado sobre la forma de la roca, así que cada roca tiene las suyas,
// acompañan su tamaño y no se mueven. Para un objeto suelto (un trozo de mineral) se usa use_override.

uniform vec3 stone_color : source_color = vec3(0.48, 0.47, 0.46);
uniform float vein_scale = 1.2;       // más alto = vetas más chicas y numerosas
uniform float vein_width = 0.042;     // grosor de las vetas
uniform float warp_amount = 0.55;     // cuánto se curvan
uniform float object_scale = 1.0;     // para mallas de otro tamaño (la esfera de las rocas tiene radio 1)
uniform bool use_override = false;    // true: ignora el color de la copia y usa override_color
uniform vec4 override_color : source_color = vec4(1.0);
uniform float override_seed = 0.37;

varying vec3 v_pos;
varying vec4 v_inst;
varying float v_seed;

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

void vertex() {
	v_pos = VERTEX * object_scale;
	v_inst = COLOR;   // color de la copia del MultiMesh
	// Cada roca usa un trozo distinto del ruido: sale de dónde está (no cambia nunca).
	v_seed = fract(sin(dot(MODEL_MATRIX[3].xyz, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void fragment() {
	bool has_ore;
	vec3 ore_col;
	vec3 base;
	float seed;
	if (use_override) {
		has_ore = override_color.a > 0.5;
		ore_col = override_color.rgb;
		base = stone_color * 0.92;
		seed = override_seed;
	} else {
		int ore_id = int(floor(v_inst.a * 8.0 + 0.5));
		has_ore = ore_id > 0;
		ore_col = vein_color(ore_id);
		seed = v_seed;
		base = stone_color * (0.92 + 0.16 * seed);   // roca común: gris con un tono distinto en cada una
	}
	if (has_ore) {
		base = stone_color * (0.86 + 0.14 * seed) * 0.92;
	}

	// Moteado suave de la piedra
	vec3 pos = v_pos;
	base *= 0.88 + 0.24 * vnoise(pos * 3.2 + vec3(seed * 9.0));

	float vein = 0.0;
	float rim = 1.0;
	if (has_ore) {
		vec3 p = pos * vein_scale + vec3(seed * 17.0, seed * 5.0, seed * 11.0);
		p += vec3(gnoise(p * 1.3), gnoise(p * 1.3 + vec3(13.7)), gnoise(p * 1.3 + vec3(29.1))) * warp_amount;
		float d1 = abs(gnoise(p));
		float spots = smoothstep(0.80, 0.86, vnoise(pos * 5.0 + vec3(seed * 7.0)));   // pepitas sueltas
		vein = max(1.0 - smoothstep(vein_width * 0.55, vein_width, d1), spots);
		rim = smoothstep(vein_width * 0.55, vein_width * 2.4, d1) * (1.0 - 0.6 * spots);
	}

	vec3 col = base * mix(0.5, 1.0, rim);                       // la piedra se oscurece junto a la veta
	vec3 vc = ore_col * (0.9 + 0.3 * vnoise(pos * 6.0));         // la veta varía un poco de tono
	col = mix(col, vc, vein);

	ALBEDO = col;
	ROUGHNESS = mix(0.95, 0.35, vein);                           // las vetas brillan más que la piedra
}
