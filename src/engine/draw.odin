package engine

import rl "vendor:raylib"

draw_text_outlined :: proc(
	text: cstring,
	x, y: i32,
	font_size: i32,
	text_color: rl.Color,
	outline_color: rl.Color,
	outline_size: i32 = 1,
) {
	for y_off := -outline_size; y_off <= outline_size; y_off += 1 {
		for x_off := -outline_size; x_off <= outline_size; x_off += 1 {
			if x_off == 0 && y_off == 0 {
				continue
			}

			rl.DrawText(text, x + x_off, y + y_off, font_size, outline_color)
		}
	}

	rl.DrawText(text, x, y, font_size, text_color)
}
