package engine

import "core:math"

subpixel_compute_displacement :: proc(speed: f32, remainder: ^f32, dt: f32) -> f32 {
	remainder^ += speed * dt
	displacement := math.round(remainder^)
	remainder^ -= displacement
	return displacement
}

move_through_displacement :: proc(
	actor: Actor_ID,
	$T: typeid,
	actor_type: ^T,
	speed: f32,
	displacement: f32,
	game: ^Game,
	attempt_move: proc(actor: Actor_ID, actor_type: ^T, offset: f32, game: ^Game) -> bool,
	move: proc(actor: Actor_ID, offset: f32, game: ^Game),
	collide: proc(actor_type: ^T),
) {
	displacement := displacement
	if displacement != 0 {
		step := sign(displacement)

		for displacement != 0 {
			if attempt_move(actor, actor_type, step, game) {
				move(actor, step, game)
			} else {
				break
			}

			displacement -= step
		}
	} else if speed != 0 {
		if !attempt_move(actor, actor_type, sign(speed), game) {
			collide(actor_type)
		}
	}
}

subpixel_move_through_displacement :: proc(
	actor: Actor_ID,
	$T: typeid,
	actor_type: ^T,
	speed: f32,
	remainder: ^f32,
	game: ^Game,
	attempt_move: proc(actor: Actor_ID, actor_type: ^T, offset: f32, game: ^Game) -> bool,
	move: proc(actor: Actor_ID, offset: f32, game: ^Game),
	collide: proc(actor_type: ^T),
	dt: f32,
) {
	displacement := subpixel_compute_displacement(speed, remainder, dt)
	move_through_displacement(
		actor,
		T,
		actor_type,
		speed,
		displacement,
		game,
		attempt_move,
		move,
		collide,
	)
}
