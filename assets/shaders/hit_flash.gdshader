shader_type canvas_item;
// Вспышка спрайта при уроне (тред 1-15). amount 0 — обычный спрайт, 1 — сплошной цвет вспышки.
// Прозрачность спрайта сохраняется: контур фигуры остаётся пиксельным.

uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	COLOR = vec4(mix(c.rgb, flash_color.rgb, amount), c.a);
}
