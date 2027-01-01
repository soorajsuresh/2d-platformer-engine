package engine

import "core:fmt"
import rl "vendor:raylib"

Player_Physics_State :: enum {
	None,
	On_Ground,
	In_Air,
}

Player_Action :: enum {
	None,
	Idle,
	Running,
	Braking,
	HardBraking,
	Pushing,
	Jumping,
	Air_Jumping,
	Falling,
	WallSliding,
	WallSlidingLookingAway,
	WallJumpingAway,
	WallJumping,
}

Player :: struct {
	velocity:                               Vector2,
	remainder:                              Vector2,
	acceleration:                           Vector2,
	resistance:                             f32,
	deceleration:                           f32,
	ground:                                 Actor_ID,
	wall_right:                             Actor_ID,
	wall_left:                              Actor_ID,
	physics_state:                          Player_Physics_State,
	air_jumps:                              int,
	air_jumps_remaining:                    int,
	jump_buffer:                            f32,
	coyote_time:                            f32,
	drop_buffer:                            f32,
	excess_velocity_y:                      f32,
	wall_hold:                              f32,
	previous_action:                        Player_Action,
	action:                                 Player_Action,
	horizontal_movement_direction_intended: f32,
	horizontal_movement_direction_actual:   f32,
	horizontal_facing_direction:            f32,
	can_move_horizontally:                  bool,
}

JUMP_BUFFER: f32 = 0.05
COYOTE_TIME: f32 = 0.05
DROP_BUFFER: f32 = 0.05

START_HORIZONTAL_VELOCITY: f32 : 2 * 60
MAX_HORIZONTAL_SPEED: f32 : 8 * 60
GROUND_ACCELERATION: f32 : 0.4 * 3600
GROUND_DECELERATION: f32 : 1.2 * 3600
FRICTION: f32 : 0.6 * 3600
AIR_ACCELERATION: f32 : 0.3 * 3600
AIR_RESISTANCE: f32 : 0.15 * 3600
AIR_DECELERATION: f32 : 0.4 * 3600

JUMP_VELOCITY: f32 : -7 * 60
FLOAT_THRESHOLD: f32 : 2 * 60
CEILING_HANG_FACTOR: f32 : 0.5
DEFAULT_AIR_JUMPS: int : 0
AIR_JUMP_VELOCITY: f32 : -5 * 60
WALL_JUMP_UPWARD_VELOCITY: f32 : -6 * 60
WALL_JUMP_OUTWARD_VELOCITY: f32 : 2 * 60
WALL_HOLD: f32 : 1

player_init :: proc(player: ^Player) {
	player.velocity = Vector2{}
	player.remainder = Vector2{}
	player.acceleration = Vector2{}
	player.ground = NO_ACTOR_ID
	player.wall_right = NO_ACTOR_ID
	player.wall_left = NO_ACTOR_ID
	player.physics_state = .None
	player.air_jumps = DEFAULT_AIR_JUMPS
	player.air_jumps_remaining = player.air_jumps
	player.jump_buffer = 0
	player.coyote_time = 0
	player.drop_buffer = 0
	player.excess_velocity_y = 0
	player.previous_action = .None
	player.action = .Falling
	player.horizontal_movement_direction_actual = 0
	player.horizontal_movement_direction_intended = 0
	player.horizontal_facing_direction = 1
	player.can_move_horizontally = false
}

player_update :: proc(player_actor: Actor_ID, player: ^Player, game: ^Game, dt: f32) {
	player_update_collisions(player_actor, player, game)
	player_update_physics(player, dt)
	player_update_action(player)
	player_update_velocity(player, dt)
	player_update_position(player_actor, player, game, dt)
}

player_update_collisions :: proc(player_actor: Actor_ID, player: ^Player, game: ^Game) {
	grounds := player_colliding_ground(
		player_actor,
		player,
		&game.block_director,
		&game.jumpthrough_director,
		&game.collision_director,
	)
	player.ground = NO_ACTOR_ID
	if len(grounds) > 0 {
		player.ground = grounds[0]
	}

	player.wall_right = player_colliding_block_when_offset(
		player_actor,
		player,
		Vector2{1, 0},
		&game.block_director,
		&game.collision_director,
	)
	player.wall_left = player_colliding_block_when_offset(
		player_actor,
		player,
		Vector2{-1, 0},
		&game.block_director,
		&game.collision_director,
	)
}

player_colliding_ground :: proc(
	player_actor: Actor_ID,
	player: ^Player,
	block_director: ^BlockDirector,
	jumpthrough_director: ^JumpthroughDirector,
	collision_director: ^CollisionDirector,
) -> [dynamic]Actor_ID {
	if player.velocity.y < 0 {
		return nil
	}

	other_actors := player_colliding_blocks_when_offset(
		player_actor,
		Vector2{0, 1},
		block_director,
		collision_director,
	)

	jumpthroughs := player_colliding_jumpthroughs(
		player_actor,
		player,
		block_director,
		jumpthrough_director,
		collision_director,
	)
	if player.drop_buffer == 0 {
		append(&other_actors, ..jumpthroughs[:])
	}

	return other_actors
}

player_colliding_block_when_offset :: proc(
	player_actor: Actor_ID,
	player: ^Player,
	offset: Vector2,
	block_director: ^BlockDirector,
	collision_director: ^CollisionDirector,
) -> Actor_ID {
	return collider_colliding_block_when_offset(
		collision_director.colliders[player_actor],
		offset,
		block_director,
		collision_director,
		player_actor,
	)
}

player_colliding_blocks_when_offset :: proc(
	player_actor: Actor_ID,
	offset: Vector2,
	block_director: ^BlockDirector,
	collision_director: ^CollisionDirector,
) -> [dynamic]Actor_ID {
	return collider_colliding_blocks_when_offset(
		collision_director.colliders[player_actor],
		offset,
		block_director,
		collision_director,
		player_actor,
	)
}


player_colliding_jumpthroughs :: proc(
	player_actor: Actor_ID,
	player: ^Player,
	block_director: ^BlockDirector,
	jumpthrough_director: ^JumpthroughDirector,
	collision_director: ^CollisionDirector,
) -> [dynamic]Actor_ID {
	player_collider := collision_director.colliders[player_actor]
	player_jumpthroughs_to_ignore := &jumpthrough_director.jumpthroughs_to_ignore_lists[player_actor]
	return collider_colliding_jumpthroughs(
		player_collider,
		player_jumpthroughs_to_ignore,
		block_director,
		jumpthrough_director,
		collision_director,
	)
}

// TODO: move velocity out of here?
player_update_physics :: proc(player: ^Player, dt: f32) {
	if player.ground != NO_ACTOR_ID && player.velocity.y >= 0 {
		if player.physics_state != .On_Ground {
			player.physics_state = .On_Ground
			player_reset_ground_physics(player)
			player.air_jumps_remaining = player.air_jumps
			player.coyote_time = COYOTE_TIME
		}
	} else {
		if player.physics_state != .In_Air {
			player.physics_state = .In_Air
			player_reset_air_physics(player)
		}
	}

	if player.physics_state == .On_Ground {
	} else if player.physics_state == .In_Air {
		player.jump_buffer = max(0, player.jump_buffer - dt)
		player.coyote_time = max(0, player.coyote_time - dt)
		player.drop_buffer = max(0, player.drop_buffer - dt)
		player.wall_hold = max(0, player.wall_hold - dt)
	}

	if input.down_pressed {
		player.drop_buffer = DROP_BUFFER
	}
}

player_reset_ground_physics :: proc(player: ^Player) {
	player.acceleration.x = GROUND_ACCELERATION
	player.resistance = FRICTION
	player.deceleration = GROUND_DECELERATION
}

player_reset_air_physics :: proc(player: ^Player) {
	player.acceleration.x = AIR_ACCELERATION
	player.acceleration.y = GRAVITY
	player.resistance = AIR_RESISTANCE
	player.deceleration = AIR_DECELERATION
}

player_update_action :: proc(player: ^Player) {
	player.previous_action = player.action

	player.horizontal_movement_direction_actual = sign(player.velocity.x)
	player.horizontal_movement_direction_intended = 0
	if input.right {
		player.horizontal_movement_direction_intended += 1
	}
	if input.left {
		player.horizontal_movement_direction_intended -= 1
	}

	turn := false
	looking_in_direction_of_motion :=
		player.horizontal_facing_direction * player.horizontal_movement_direction_actual
	intending_to_move_forward :=
		player.horizontal_facing_direction * player.horizontal_movement_direction_intended
	if looking_in_direction_of_motion < 0 {
		turn = true
	} else if looking_in_direction_of_motion == 0 && intending_to_move_forward < 0 {
		turn = true
	}

	if turn {
		if player.action != .WallSliding && player.action != .WallSlidingLookingAway {
			player.horizontal_facing_direction *= -1
		}
		turn = false
	}

	moving_along_path_of_motion :=
		player.horizontal_movement_direction_intended * player.horizontal_movement_direction_actual

	if input.jump_pressed {
		player.jump_buffer = JUMP_BUFFER
	}

	// ground actions
	if player.physics_state == .On_Ground {
		if moving_along_path_of_motion > 0 {
			player.action = .Running
		} else if moving_along_path_of_motion < 0 {
			player.action = .HardBraking
		} else if player.velocity.x != 0 {
			player.action = .Braking
		} else {
			player.action = .Idle
		}

		if (player.horizontal_movement_direction_intended > 0 &&
			   player.wall_right != NO_ACTOR_ID) ||
		   (player.horizontal_movement_direction_intended < 0 && player.wall_left != NO_ACTOR_ID) {
			player.action = .Pushing
		}

		// jumping
		if player.jump_buffer > 0 && player.coyote_time > 0 {
			player.action = .Jumping
			player.jump_buffer = 0
			player.coyote_time = 0
		}

		// air actions
	} else {

		// prevent falling
		dont_fall: bit_set[Player_Action] = {.WallSliding, .WallSlidingLookingAway}

		// falling
		if player.velocity.y > 0 && player.action not_in dont_fall {
			player.action = .Falling
		}

		// wall sliding
		if (player.horizontal_movement_direction_intended > 0 &&
			   player.wall_right != NO_ACTOR_ID) ||
		   (player.horizontal_movement_direction_intended < 0 && player.wall_left != NO_ACTOR_ID) {
			if player.velocity.y >= 0 {
				if player.action != .WallSliding && player.action != .WallSlidingLookingAway {
					player.wall_hold = WALL_HOLD
				}
				player.action = .WallSliding
			}
		}

		if player.action == .WallSliding && intending_to_move_forward < 0 {
			player.action = .WallSlidingLookingAway
		}

		if player.action == .WallSlidingLookingAway && intending_to_move_forward > 0 {
			player.action = .WallSliding
		}

		// wall jumping
		if player.jump_buffer > 0 &&
		   (player.action == .WallSliding || player.action == .WallSlidingLookingAway) {
			if player.action == .WallSlidingLookingAway {
				player.action = .WallJumpingAway
				player.horizontal_facing_direction *= -1
			} else {
				player.action = .WallJumping
			}
		}

		// air jumping
		if player.jump_buffer > 0 && player.coyote_time == 0 && player.air_jumps_remaining > 0 {
			player.action = .Air_Jumping
			player.air_jumps_remaining -= 1
			player.jump_buffer = 0
		}
	}

	cant_move: bit_set[Player_Action] = {.WallSliding, .WallSlidingLookingAway}
	player.can_move_horizontally = player.action not_in cant_move
}

player_update_velocity :: proc(player: ^Player, dt: f32) {
	player_update_horizontal_velocity(player, dt)
	player_update_vertical_velocity(player, dt)
}

player_update_horizontal_velocity :: proc(player: ^Player, dt: f32) {
	if player.can_move_horizontally {
		vel := player.velocity.x
		if player.horizontal_movement_direction_intended == 1 {
			if vel == 0 {
				vel = START_HORIZONTAL_VELOCITY * dt
			} else if vel > 0 {
				vel += player.acceleration.x * dt
			} else {
				vel += player.deceleration * dt
			}
		} else if player.horizontal_movement_direction_intended == -1 {
			if vel == 0 {
				vel = -START_HORIZONTAL_VELOCITY * dt
			} else if vel < 0 {
				vel -= player.acceleration.x * dt
			} else {
				vel -= player.deceleration * dt
			}
		} else {
			if vel > 0 {
				vel = max(0, vel - player.resistance * dt)
			} else if vel < 0 {
				vel = min(vel + player.resistance * dt, 0)
			}
		}
		vel = clamp(vel, -MAX_HORIZONTAL_SPEED, MAX_HORIZONTAL_SPEED)
		player.velocity.x = vel
	}
}

player_update_vertical_velocity :: proc(player: ^Player, dt: f32) {
	if player.previous_action != player.action {
		#partial switch player.action {
		case .Jumping:
			player.velocity.y = JUMP_VELOCITY
		case .Air_Jumping:
			player.velocity.y = AIR_JUMP_VELOCITY
		case .WallSliding:
			player.velocity.y = 0
			player.excess_velocity_y = 0
		case .WallJumpingAway:
			player.velocity.y = WALL_JUMP_UPWARD_VELOCITY
			player.velocity.x =
				WALL_JUMP_OUTWARD_VELOCITY * player.horizontal_movement_direction_intended
		case .WallJumping:
			player.velocity.y = WALL_JUMP_UPWARD_VELOCITY
		}
	}

	// gravity
	grav := player.acceleration.y

	if player.velocity.y < 0 && input.jump {
		grav = player.acceleration.y * 0.65
	} else if player.velocity.y > 0 && player.velocity.y < FLOAT_THRESHOLD {
		grav = player.acceleration.y * 0.8
	}

	// ceiling hold
	if player.excess_velocity_y < 0 {
		player.excess_velocity_y += grav * dt

		// let go
		if player.excess_velocity_y > 0 {
			player.velocity.y = player.excess_velocity_y
			player.excess_velocity_y = 0
		}
	} else {

		// wall hold
		wall_slide_mult: f32 = 1
		if player.wall_hold > 0 &&
		   (player.action == .WallSliding || player.action == .WallSlidingLookingAway) {
			wall_slide_mult = 0
		}

		player.velocity.y += grav * wall_slide_mult * dt
	}
}

player_update_position :: proc(player_actor: Actor_ID, player: ^Player, game: ^Game, dt: f32) {
	subpixel_move_through_displacement(
		player_actor,
		Player,
		player,
		player.velocity.x,
		&player.remainder.x,
		game,
		player_attempt_move_x,
		player_move_x,
		player_collide_x,
		dt,
	)
	subpixel_move_through_displacement(
		player_actor,
		Player,
		player,
		player.velocity.y,
		&player.remainder.y,
		game,
		player_attempt_move_y,
		player_move_y,
		player_collide_y,
		dt,
	)
}

player_attempt_move_x :: proc(
	player_actor: Actor_ID,
	player: ^Player,
	offset: f32,
	game: ^Game,
) -> bool {
	if player_colliding_block_when_offset(
		   player_actor,
		   player,
		   Vector2{offset, 0},
		   &game.block_director,
		   &game.collision_director,
	   ) !=
	   NO_ACTOR_ID {
		player_collide_x(player)
		return false
	}

	return true
}

player_attempt_move_y :: proc(
	player_actor: Actor_ID,
	player: ^Player,
	offset: f32,
	game: ^Game,
) -> bool {

	block_actor := player_colliding_block_when_offset(
		player_actor,
		player,
		Vector2{0, offset},
		&game.block_director,
		&game.collision_director,
	)

	if block_actor == NO_ACTOR_ID && offset > 0 {
		jumpthroughs := player_colliding_jumpthroughs(
			player_actor,
			player,
			&game.block_director,
			&game.jumpthrough_director,
			&game.collision_director,
		)
		if len(jumpthroughs) > 0 {
			block_actor = jumpthroughs[0]
			if player.drop_buffer > 0 {
				append(
					&game.jumpthrough_director.jumpthroughs_to_ignore_lists[player_actor],
					..jumpthroughs[:],
				)
				block_actor = NO_ACTOR_ID
				player.drop_buffer = 0
			}
		}
	}

	if block_actor != NO_ACTOR_ID {
		if player.velocity.y < 0 {
			player.excess_velocity_y = player.velocity.y * CEILING_HANG_FACTOR
		}
		player_collide_y(player)
		return false
	}

	return true
}

player_collide_x :: proc(player: ^Player) {
	player.velocity.x = 0
	player.remainder.x = 0
}

player_collide_y :: proc(player: ^Player) {
	player.velocity.y = 0
	player.remainder.y = 0
}

player_move_x :: proc(player_actor: Actor_ID, offset: f32, game: ^Game) {
	player_move(
		player_actor,
		Vector2{offset, 0},
		&game.transform_director,
		&game.collision_director,
	)
}

player_move_y :: proc(player_actor: Actor_ID, offset: f32, game: ^Game) {
	player_move(
		player_actor,
		Vector2{0, offset},
		&game.transform_director,
		&game.collision_director,
	)
}

player_move :: proc(
	player_actor: Actor_ID,
	offset: Vector2,
	transform_director: ^TransformDirector,
	collision_director: ^CollisionDirector,
) {
	transform := &transform_director.transforms[player_actor]
	collider := &collision_director.colliders[player_actor]

	transform.position = add(transform.position, offset)
	collider.collision_rectangle.offset = transform.position
}

player_render :: proc(
	player_actor: Actor_ID,
	player: ^Player,
	transform_director: ^TransformDirector,
	collision_director: ^CollisionDirector,
) {
	transform := transform_director.transforms[player_actor]
	collider := collision_director.colliders[player_actor]

	rl.DrawRectangleV(
		rl.Vector2{transform.position.x, transform.position.y},
		rl.Vector2{collider.collision_rectangle.size.x, collider.collision_rectangle.size.y},
		rl.MAGENTA,
	)

	facing_direction_line_x := transform.position.x + 4
	if player.horizontal_facing_direction > 0 {
		facing_direction_line_x = transform.position.x + 28
	}

	rl.DrawLineV(
		rl.Vector2{facing_direction_line_x, transform.position.y},
		rl.Vector2{facing_direction_line_x, transform.position.y + 31},
		rl.YELLOW,
	)

	v: Vector2 = normalize(player.velocity)
	DEBUG_GVL: f32 = 32
	gv: GeometricVector2 = {
		x_from = transform.position.x,
		y_from = transform.position.y,
		x_to   = transform.position.x + DEBUG_GVL * v.x,
		y_to   = transform.position.y + DEBUG_GVL * v.y,
	}

	//geometric_vector_render(gv)
}
