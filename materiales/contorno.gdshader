// Contorno oscuro alrededor del personaje (cascara invertida). El grosor va en metros,
// asi sirve igual para Ceniza (escala 0.78) y para los esqueletos (escala 0.08).
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;

uniform vec4 color : source_color = vec4(0.03, 0.02, 0.06, 1.0);
uniform float grosor = 0.022;

void vertex() {
	float escala = length((MODEL_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz);
	VERTEX += normalize(NORMAL) * grosor / max(escala, 0.0001);
}

void fragment() {
	ALBEDO = color.rgb;
}
