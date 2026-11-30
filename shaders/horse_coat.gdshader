shader_type spatial;
render_mode diffuse_burley;
// Pelaje del caballo: color según la zona del cuerpo (vientre, lomo, patas), manchas y pelos individuales.
//
// La misma malla se dibuja varias veces: la capa base (UV2.y = 0) y unas capas más (UV2.y entre 0 y 1) que se
// inflan hacia afuera y solo dejan pelos sueltos, que se van afinando hacia la punta. Eso da el aspecto peludo.
// Datos que trae la malla:
//   UV y UV2.x -> posición de ese punto en el cuerpo del caballo en reposo (así el color no se corta entre piezas)
//   COLOR      -> R = casco, G = zona oscura (patas, orejas, hocico), B = largo del pelo (0 = sin pelo)

uniform vec3 coat_base : source_color = vec3(0.40, 0.21, 0.10);
uniform vec3 coat_belly : source_color = vec3(0.52, 0.34, 0.20);
uniform vec3 coat_points : source_color = vec3(0.05, 0.04, 0.035);
uniform vec3 coat_dorsal : source_color = vec3(0.30, 0.16, 0.08);
uniform vec3 coat_white : source_color = vec3(0.90, 0.88, 0.82);
uniform vec3 hoof_color : source_color = vec3(0.075, 0.055, 0.045);
uniform float points_amount = 0.0;     // cuánto se oscurecen patas, orejas y hocico
uniform float dorsal_amount = 0.0;     // franja oscura del lomo (bayo)
uniform float dapple_amount = 0.0;     // manchas redondas (tordo)
uniform float roan_amount = 0.0;       // pelos blancos mezclados (ruano)
uniform float patch_amount = 0.0;      // manchas blancas grandes (pío)
uniform float socks_amount = 0.0;      // medias blancas y lucero
uniform float belly_amount = 0.8;      // cuánto se aclara el vientre
uniform float seed = 1.0;              // cada pelaje usa un trozo distinto del ruido
uniform float fur_length = 0.024;      // largo del pelo en metros (pelaje de invierno, bien peludo)
uniform float fur_density = 210.0;     // pelos por metro

varying vec3 v_hp;
varying vec3 v_nrm;
varying vec4 v_data;
varying float v_shell;

float hash13(vec3 p3) {
	p3 = fract(p3 * 0.1031);
	p3 += dot(p3, p3.zyx + 31.32);
	return fract((p3.x + p3.y) * p3.z);
}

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

float fbm(vec3 p) {
	return (0.5 * vnoise(p) + 0.25 * vnoise(p * 2.1) + 0.125 * vnoise(p * 4.3) + 0.0625 * vnoise(p * 8.7)) / 0.9375;
}

// smoothstep que también funciona con los bordes al revés (el de GLSL no lo garantiza)
float ss(float a, float b, float x) {
	float t = clamp((x - a) / (b - a), 0.0, 1.0);
	return t * t * (3.0 - 2.0 * t);
}

void vertex() {
	v_hp = vec3(UV, UV2.x);
	v_shell = UV2.y;
	v_nrm = NORMAL;
	v_data = COLOR;
	if (v_shell > 0.0) {
		VERTEX += NORMAL * (v_shell * fur_length * v_data.b);
		VERTEX.y -= v_shell * v_shell * 0.004 * v_data.b;      // el pelo cae un poco por su peso
	}
}

void fragment() {
	float strand = 1.0;
	if (v_shell > 0.0) {
		float len_max = v_data.b;
		if (len_max < 0.12) {
			discard;
		}
		vec3 cell = floor(v_hp * fur_density);
		strand = hash13(cell + vec3(seed));
		float len = len_max * (0.45 + 0.55 * strand);          // cada pelo tiene su largo
		if (v_shell > len) {
			discard;
		}
		// sección redonda: el pelo se afina hacia la punta
		vec3 f = fract(v_hp * fur_density) - vec3(0.5);
		vec3 n0 = normalize(v_nrm);
		vec3 tp = f - n0 * dot(f, n0);
		float r = 0.5 * (1.0 - v_shell / max(len, 0.001)) + 0.10;
		if (length(tp) > r) {
			discard;
		}
	}

	vec3 hp = v_hp;
	vec3 nrm = normalize(v_nrm);
	vec3 col = coat_base;

	// variación de tono a gran escala (sol, sombra, desgaste)
	col *= 0.86 + 0.28 * fbm(hp * 2.2 + vec3(seed));

	// vientre y parte baja más claros
	float under = clamp(-nrm.y * 1.2 + 0.1, 0.0, 1.0);
	float low = ss(1.05, 0.70, hp.y);
	col = mix(col, coat_belly, clamp(max(under * 0.8, low * 0.35), 0.0, 1.0) * belly_amount);

	if (dorsal_amount > 0.0) {
		float dorsal = ss(0.55, 0.9, nrm.y) * ss(0.12, 0.03, abs(hp.x)) * step(1.2, hp.y);
		col = mix(col, coat_dorsal, dorsal_amount * dorsal);
	}
	if (dapple_amount > 0.0) {
		float dap = vnoise(hp * 9.0 + vec3(seed));
		float ring = ss(0.50, 0.62, dap) - ss(0.62, 0.75, dap);
		col *= 1.0 - 0.22 * dapple_amount * ring;
	}
	if (roan_amount > 0.0) {
		float rr = hash13(floor(hp * 70.0) + vec3(3.0));
		col = mix(col, coat_white, roan_amount * step(0.55, rr) * 0.7);
	}
	if (patch_amount > 0.0) {
		float pt = fbm(hp * vec3(1.6, 2.2, 1.6) + vec3(seed * 3.0));
		col = mix(col, coat_white, ss(0.50, 0.56, pt) * patch_amount);
	}
	if (socks_amount > 0.0) {
		float legid = step(0.0, hp.x) * 2.0 + step(0.0, hp.z);
		float sockleg = step(0.5, hash13(vec3(legid, seed, 1.0)));
		float sock = socks_amount * sockleg * ss(0.50, 0.35, hp.y);
		float blaze = socks_amount * ss(0.035, 0.015, abs(hp.x)) * (1.0 - step(-1.46, hp.z)) * step(1.75, hp.y) * (1.0 - step(-0.2, nrm.z));
		col = mix(col, coat_white, clamp(sock + blaze, 0.0, 1.0));
	}

	// patas, orejas y hocico oscuros
	col = mix(col, coat_points, points_amount * v_data.g);

	// vetas finas del pelo, en el sentido del cuerpo
	col *= 0.94 + 0.12 * vnoise(hp * vec3(70.0, 70.0, 16.0));

	if (v_shell > 0.0) {
		col *= mix(0.62, 1.0, v_shell);          // más oscuro en la raíz, más claro en la punta
		col *= 0.9 + 0.2 * strand;
	}
	col = mix(col, hoof_color, v_data.r);

	ALBEDO = col;
	ROUGHNESS = mix(0.84, 0.42, v_data.r);
	SPECULAR = mix(0.22, 0.5, v_data.r);
	RIM = 0.3 * (1.0 - v_data.r);                // brillo suave en el borde, como el pelo a contraluz
	RIM_TINT = 0.6;
}
