shader_type canvas_item;
// Recorte de una ilustración (AtlasTexture) con bordes difuminados en forma de
// elipse, para que una zona del dibujo pueda "saltar" o apagarse sin que se
// note el borde rectangular. "dim" la desatura y aclara hacia crema
// (zonas bloqueadas del mapa de mundos).

// Región del recorte dentro de la textura completa, normalizada: x, y, ancho, alto.
uniform vec4 region = vec4(0.0, 0.0, 1.0, 1.0);
// Ancho del difuminado del borde (proporción del radio de la elipse).
uniform float feather : hint_range(0.0, 1.0) = 0.35;
uniform float dim : hint_range(0.0, 1.0) = 0.0;
uniform vec3 dim_color : source_color = vec3(0.96, 0.92, 0.84);

void fragment() {
	vec4 base = COLOR;
	vec2 local = (UV - region.xy) / region.zw;
	float distance_to_center = length(local - vec2(0.5)) * 2.0;
	float mask = 1.0 - smoothstep(1.0 - feather, 1.0, distance_to_center);
	float grey = dot(base.rgb, vec3(0.299, 0.587, 0.114));
	vec3 dimmed = mix(vec3(grey), dim_color, 0.55);
	COLOR = vec4(mix(base.rgb, dimmed, dim), base.a * mask);
}
