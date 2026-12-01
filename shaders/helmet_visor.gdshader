shader_type canvas_item;
// v1.4: visor del casco (solo 1ª persona). Muy tenue para no estorbar:
// - borde del casco: se oscurece apenas en las esquinas, con curva de casco arriba y abajo
// - línea fina del cristal del visor y un reflejo diagonal casi invisible
// - al recibir daño: el borde se enciende en rojo y el cristal tiembla un poco
// - con 1 vida: pulso rojo suave en los bordes

uniform float hurt = 0.0;          // 0..1 (se apaga solo)
uniform float low_life = 0.0;      // 0..1
uniform float shield = 0.0;        // 0..1 (bloqueo con la espada / escudo)
uniform vec3 tint = vec3(0.38, 0.9, 1.0);
uniform float aspect = 1.7778;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	c.x *= aspect;
	float t = TIME;
	// forma del casco: elipse ancha (más cerrada arriba que abajo)
	vec2 e = vec2(c.x / 1.02, (c.y > 0.0 ? c.y / 0.62 : c.y / 0.56));
	float r = length(e);
	float frame = smoothstep(0.86, 1.06, r);              // marco oscuro del casco
	float rim = smoothstep(0.88, 0.91, r) * (1.0 - smoothstep(0.91, 0.96, r));  // borde del cristal
	float vignette = smoothstep(0.45, 1.0, r);
	// reflejo diagonal muy suave arriba a la izquierda
	float streak = smoothstep(0.06, 0.0, abs((uv.x * 0.9 + uv.y) - 0.42)) * (1.0 - smoothstep(0.0, 0.35, uv.y));
	// líneas de barrido casi invisibles cerca del borde
	float scan = (0.5 + 0.5 * sin(uv.y * 720.0 * 0.5 + t * 2.0)) * vignette * 0.015;
	float pulse = 0.5 + 0.5 * sin(t * 5.0);
	vec3 col = vec3(0.0, 0.015, 0.03);
	float a = frame * 0.55 + vignette * 0.06 + scan;
	col = mix(col, tint, rim * 0.45 + streak * 0.4);
	a += rim * 0.014 + streak * 0.012;
	// daño y vida baja: el borde se enciende en rojo
	float red = clamp(hurt * (0.4 + 0.6 * vignette) + low_life * pulse * 0.35 * vignette, 0.0, 1.0);
	col = mix(col, vec3(1.0, 0.08, 0.05), red * vignette * 1.6);
	a += red * vignette * 0.45;
	// estática del visor al recibir daño
	float n = hash(floor(uv * vec2(320.0, 180.0)) + floor(t * 30.0));
	a += hurt * step(0.985, n) * 0.25;
	// escudo: destello cian en el borde
	col = mix(col, tint, shield * vignette);
	a += shield * vignette * 0.25;
	COLOR = vec4(col, clamp(a, 0.0, 0.85));
}
