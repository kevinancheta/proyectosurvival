shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Crin, tupé y cola: cintas finas, una por mechón, que se mecen con el viento y cuelgan hacia el suelo
// aunque el cuello o la cabeza se agachen.
// Datos que trae la malla (COLOR): R = posición a lo largo del mechón (0 raíz, 1 punta),
// G = número al azar de cada mechón, B = cuánto se mece, A = largo del mechón dividido 1,5 (en metros).

uniform vec3 hair_root : source_color = vec3(0.05, 0.04, 0.035);
uniform vec3 hair_tip : source_color = vec3(0.15, 0.11, 0.08);
uniform float sway = 0.035;          // cuánto se mece (m)
uniform float wind_speed = 1.0;

varying float v_t;
varying float v_r;

void vertex() {
	v_t = COLOR.r;
	v_r = COLOR.g;
	float w = COLOR.b;
	float t = TIME * wind_speed;

	// Gravedad: la pieza (cuello, cabeza, cola) puede estar girada; las puntas se doblan para colgar hacia abajo.
	vec3 down_obj = normalize((inverse(MODEL_MATRIX) * vec4(0.0, -1.0, 0.0, 0.0)).xyz);
	VERTEX += (down_obj - vec3(0.0, -1.0, 0.0)) * COLOR.a * 1.5 * v_t * v_t * 0.8;

	// Viento
	VERTEX.x += sin(t * 1.6 + v_r * 6.28 + VERTEX.y * 4.0) * sway * w * v_t;
	VERTEX.z += cos(t * 1.3 + v_r * 5.10 + VERTEX.y * 3.0) * sway * 0.6 * w * v_t;
}

void fragment() {
	vec3 c = mix(hair_root, hair_tip, v_t);
	c *= 0.80 + 0.40 * v_r;              // cada mechón con su tono
	ALBEDO = c;
	ROUGHNESS = 0.55;
	SPECULAR = 0.4;
	RIM = 0.3;
	RIM_TINT = 0.5;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
