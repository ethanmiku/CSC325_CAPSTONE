shader_type canvas_item;
render_mode unshaded;

// ColorRect alpha controls closure: 0 is unobstructed, 1 is fully black.
// Measure in screen pixels so the opening stays circular on every aspect ratio.
void fragment() {
    float closure = COLOR.a;
    vec2 screen_size = 1.0 / SCREEN_PIXEL_SIZE;
    float distance_from_center = length((SCREEN_UV - vec2(0.5)) * screen_size);
    float radius = (length(screen_size * 0.5) + 1.0) * (1.0 - closure);
    float mask = smoothstep(radius - 1.0, radius + 1.0, distance_from_center);
    if (closure <= 0.0) {
        mask = 0.0;
    } else if (closure >= 1.0) {
        mask = 1.0;
    }
    COLOR = vec4(0.0, 0.0, 0.0, mask);
}
