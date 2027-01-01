package engine

import rl "vendor:raylib"


Falling :: struct {
	velocity:     Vector2,
	remainder:    Vector2,
	acceleration: Vector2,
	state:        Falling_Block_State,
	riders:       [dynamic]Actor_ID,
}

Falling_Block_State :: enum {
	Suspended,
	Falling,
	Landed,
}

falling_block_update :: proc(block_actor: Actor_ID, block: ^Block, game: ^Game, dt: f32) {
	player_grounds := player_colliding_ground(
		game.player_director.actor,
		&game.player_director.player,
		&game.block_director,
		&game.jumpthrough_director,
		&game.collision_director,
	)
	for ground in player_grounds {
		if block_actor == ground {
			block.falling.state = .Falling
			break
		}
	}

	if block.falling.state == .Falling {
		falling_block_collect_riders(block_actor, block, game)
		falling_block_update_velocity(block, dt)
		falling_block_update_position(block_actor, block, game, dt)
	}
}

falling_block_collect_riders :: proc(block_actor: Actor_ID, block: ^Block, game: ^Game) {
	block_collider := &game.collision_director.colliders[block_actor]
	player_actor := game.player_director.actor
	player_collider := game.collision_director.colliders[player_actor]

	clear(&block.falling.riders)

	// player
	player_grounds := player_colliding_ground(
		game.player_director.actor,
		&game.player_director.player,
		&game.block_director,
		&game.jumpthrough_director,
		&game.collision_director,
	)
	for ground in player_grounds {
		if block_actor == ground {
			append(&block.falling.riders, player_actor)
			break
		}
	}

	// falling blocks on top of this block
	/*actors := falling_block_colliding_blocks_when_offset(scene, actor, Vector2{0, -1})
	if len(actors) > 0 {
		for actor in actors {
			append(&block.falling.riders, actor)
		}
	}*/
}

falling_block_update_velocity :: proc(block: ^Block, dt: f32) {
	block.falling.velocity = add(block.falling.velocity, scale(dt, block.falling.acceleration))
}

falling_block_update_position :: proc(block_actor: Actor_ID, block: ^Block, game: ^Game, dt: f32) {
	displacement := subpixel_compute_displacement(
		block.falling.velocity.y,
		&block.falling.remainder.y,
		dt,
	)
	move_through_displacement(
		block_actor,
		Block,
		block,
		block.falling.velocity.y,
		displacement,
		game,
		falling_block_attempt_move_y,
		falling_block_move_y,
		falling_block_collide_y,
	)

	for rider in block.falling.riders {
		switch {
		case rider == game.player_director.actor:
			move_through_displacement(
				game.player_director.actor,
				Player,
				&game.player_director.player,
				block.falling.velocity.y,
				displacement,
				game,
				player_attempt_move_y,
				player_move_y,
				player_collide_y,
			)
		/*case rider in &game.block_director.blocks:
			block := &game.block_director.blocks[rider]
			if block.has_falling {
				move_through_displacement(
					rider,
					Block,
					&game.block_director.blocks[rider],
					block.falling.velocity.y,
					displacement,
					game,
					falling_block_attempt_move_y,
					falling_block_move_y,
					falling_block_collide_y,
				)
			}*/
		}
	}
}

falling_block_attempt_move_y :: proc(
	block_actor: Actor_ID,
	block: ^Block,
	offset: f32,
	game: ^Game,
) -> bool {
	other_block_actor := falling_block_colliding_block_when_offset(
		block_actor,
		block,
		Vector2{0, offset},
		game,
	)

	if other_block_actor != NO_ACTOR_ID {
		falling_block_collide_y(block)
		return false
	}

	return true
}

falling_block_colliding_block_when_offset :: proc(
	block_actor: Actor_ID,
	block: ^Block,
	offset: Vector2,
	game: ^Game,
) -> Actor_ID {
	other_block_actor := collider_colliding_block_when_offset(
		game.collision_director.colliders[block_actor],
		offset,
		&game.block_director,
		&game.collision_director,
		block_actor,
	)
	if other_block_actor != NO_ACTOR_ID {
		return other_block_actor
	}

	for other_actor, &other_block in &game.block_director.blocks {
		if other_block.type != .Jump_Through {
			continue
		}

		block_collider := game.collision_director.colliders[block_actor]
		other_block_collider := game.collision_director.colliders[other_actor]
		if !colliders_collide_when_offset(block_collider, other_block_collider, Vector2{0, 1}) {
			continue
		}

		if colliders_collide(block_collider, other_block_collider) {
			continue
		}

		return other_actor
	}
	return NO_ACTOR_ID
}

falling_block_colliding_blocks_when_offset :: proc(
	block_actor: Actor_ID,
	offset: Vector2,
	game: ^Game,
) -> [dynamic]Actor_ID {
	actors := collider_colliding_blocks_when_offset(
		game.collision_director.colliders[block_actor],
		offset,
		&game.block_director,
		&game.collision_director,
		block_actor,
	)

	for other_actor, &other_block in &game.block_director.blocks {
		if other_block.type != .Jump_Through {
			continue
		}

		block_collider := game.collision_director.colliders[block_actor]
		other_block_collider := game.collision_director.colliders[other_actor]
		if !colliders_collide_when_offset(block_collider, other_block_collider, offset) {
			continue
		}

		if colliders_collide(block_collider, other_block_collider) {
			continue
		}

		append(&actors, other_actor)
	}

	return actors
}

falling_block_collide_y :: proc(block: ^Block) {
	block.falling.velocity.y = 0
	block.falling.remainder.y = 0
}

falling_block_move_y :: proc(block_actor: Actor_ID, offset: f32, game: ^Game) {
	transform := &game.transform_director.transforms[block_actor]
	collider := &game.collision_director.colliders[block_actor]
	transform.position = add(transform.position, Vector2{0, offset})
	collider.collision_rectangle.offset = transform.position
}

falling_block_render :: proc(
	actor: Actor_ID,
	transform_director: ^TransformDirector,
	collision_director: ^CollisionDirector,
) {
	transform := &transform_director.transforms[actor]
	collider := &collision_director.colliders[actor]
	w, h := collider.collision_rectangle.size.x, collider.collision_rectangle.size.y
	rl.DrawRectangleV(
		rl.Vector2{transform.position.x, transform.position.y},
		rl.Vector2{w, h},
		rl.BROWN,
	)
}
