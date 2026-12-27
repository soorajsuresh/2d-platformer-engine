package engine

import rl "vendor:raylib"

GeometricVector2 :: struct {
	x_from, y_from: f32,
	x_to, y_to:     f32,
}

geometric_vector_render :: proc(v: GeometricVector2) {
	rl.DrawLineV(rl.Vector2{v.x_from, v.y_from}, rl.Vector2{v.x_to, v.y_to}, rl.YELLOW)
}
