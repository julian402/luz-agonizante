// Viñeta radial de oscuridad con dithering Bayer 4x4 pixel-art centrada en el farol de Ceniza.
// Compatible con GL Compatibility; oscurece gradualmente el entorno sin tapar la silueta central ni el HUD.
shader_type canvas_item;

uniform vec2 centro_uv = vec2(0.5, 0.5);
uniform vec2 aspecto = vec2(1.7777778, 1.0);
uniform float intensidad = 0.24;
uniform float radio_luz = 0.46;
uniform float radio_borde = 0.94;
uniform vec4 color_sombra : source_color = vec4(0.02, 0.015, 0.045, 1.0);

float bayer4x4(vec2 px) {
	int x = int(mod(px.x, 4.0));
	int y = int(mod(px.y, 4.0));
	int idx = x + y * 4;
	if (idx == 0) return 0.0 / 16.0;
	if (idx == 1) return 8.0 / 16.0;
	if (idx == 2) return 2.0 / 16.0;
	if (idx == 3) return 10.0 / 16.0;
	if (idx == 4) return 12.0 / 16.0;
	if (idx == 5) return 4.0 / 16.0;
	if (idx == 6) return 14.0 / 16.0;
	if (idx == 7) return 6.0 / 16.0;
	if (idx == 8) return 3.0 / 16.0;
	if (idx == 9) return 11.0 / 16.0;
	if (idx == 10) return 1.0 / 16.0;
	if (idx == 11) return 9.0 / 16.0;
	if (idx == 12) return 15.0 / 16.0;
	if (idx == 13) return 7.0 / 16.0;
	if (idx == 14) return 13.0 / 16.0;
	return 5.0 / 16.0;
}

void fragment() {
	vec2 px = floor(FRAGCOORD.xy * 0.5);
	float pulso = sin(TIME * 2.2) * 0.018 * clamp(intensidad, 0.0, 1.0);
	float d = length((SCREEN_UV - centro_uv) * aspecto);
	float t = smoothstep(radio_luz + pulso, radio_borde + pulso, d);
	float dither = bayer4x4(px);
	float nivel = step(dither, t * 0.85) * 0.35 + t * 0.65;
	COLOR = vec4(color_sombra.rgb, clamp(nivel * intensidad, 0.0, 0.96));
}
