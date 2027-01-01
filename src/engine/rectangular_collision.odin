package engine

import "core:math"
import rl "vendor:raylib"

CollisionRectangle :: struct {
	offset, size: Vector2,
}

colliders_collide_when_offset :: proc(c, d: Collider, offset: Vector2) -> bool {
	offset_collider := c
	offset_collider.collision_rectangle.offset = add(
		offset_collider.collision_rectangle.offset,
		offset,
	)
	return colliders_collide(offset_collider, d)
}

collider_colliding_block_when_offset :: proc(
	c: Collider,
	offset: Vector2,
	block_director: ^BlockDirector,
	collision_director: ^CollisionDirector,
	ignore: Actor_ID = NO_ACTOR_ID,
) -> Actor_ID {
	offset_collider := c
	offset_collider.collision_rectangle.offset = add(
		offset_collider.collision_rectangle.offset,
		offset,
	)
	return collider_colliding_block(offset_collider, block_director, collision_director, ignore)
}

collider_colliding_blocks_when_offset :: proc(
	c: Collider,
	offset: Vector2,
	block_director: ^BlockDirector,
	collision_director: ^CollisionDirector,
	ignore: Actor_ID = NO_ACTOR_ID,
) -> [dynamic]Actor_ID {
	offset_collider := c
	offset_collider.collision_rectangle.offset = add(
		offset_collider.collision_rectangle.offset,
		offset,
	)
	return collider_colliding_blocks(offset_collider, block_director, collision_director, ignore)
}

colliders_collide :: proc(c, d: Collider) -> bool {
	return rectangles_intersect(c.collision_rectangle, d.collision_rectangle)
}

collider_colliding_block :: proc(
	c: Collider,
	block_director: ^BlockDirector,
	collision_director: ^CollisionDirector,
	ignore: Actor_ID = NO_ACTOR_ID,
) -> Actor_ID {
	return rectangle_intersecting_block(
		c.collision_rectangle,
		block_director,
		collision_director,
		ignore,
	)
}

collider_colliding_blocks :: proc(
	c: Collider,
	block_director: ^BlockDirector,
	collision_director: ^CollisionDirector,
	ignore: Actor_ID = NO_ACTOR_ID,
) -> [dynamic]Actor_ID {
	return rectangle_intersecting_blocks(c.collision_rectangle, block_director, collision_director)
}

rectangle_intersecting_block :: proc(
	r: CollisionRectangle,
	block_director: ^BlockDirector,
	collision_director: ^CollisionDirector,
	ignore: Actor_ID = NO_ACTOR_ID,
) -> Actor_ID {
	for actor, &block in block_director.blocks {
		if actor != ignore &&
		   block.type == .Solid &&
		   rectangles_intersect(r, collision_director.colliders[actor].collision_rectangle) {
			return actor
		}
	}
	return NO_ACTOR_ID
}

rectangle_intersecting_blocks :: proc(
	r: CollisionRectangle,
	block_director: ^BlockDirector,
	collision_director: ^CollisionDirector,
	ignore: Actor_ID = NO_ACTOR_ID,
) -> [dynamic]Actor_ID {
	blocks: [dynamic]Actor_ID
	for actor, &block in block_director.blocks {
		if actor != ignore &&
		   block.type == .Solid &&
		   rectangles_intersect(r, collision_director.colliders[actor].collision_rectangle) {
			append(&blocks, actor)
		}
	}
	return blocks
}

rectangles_intersect :: proc(r, s: CollisionRectangle) -> bool {
	return(
		r.offset.x < s.offset.x + s.size.x &&
		r.offset.x + r.size.x > s.offset.x &&
		r.offset.y < s.offset.y + s.size.y &&
		r.offset.y + r.size.y > s.offset.y \
	)
}

collider_collides_jumpthrough :: proc(
	collider: Collider,
	jumpthrough_actor: Actor_ID,
	jumpthroughs_to_ignore: ^[dynamic]Actor_ID,
	collision_director: ^CollisionDirector,
	ignore: Actor_ID = NO_ACTOR_ID,
) -> bool {
	jumpthrough_collider := collision_director.colliders[jumpthrough_actor]

	if !colliders_collide_when_offset(collider, jumpthrough_collider, Vector2{0, 1}) {
		return false
	}

	if colliders_collide(collider, jumpthrough_collider) {
		should_ignore, to_ignore_index := collider_should_ignore(
			jumpthrough_actor,
			jumpthroughs_to_ignore,
		)
		if should_ignore {
			unordered_remove(jumpthroughs_to_ignore, to_ignore_index)
		}
		return false
	}

	should_ignore, _ := collider_should_ignore(jumpthrough_actor, jumpthroughs_to_ignore)
	if should_ignore {
		return false
	}

	return true
}

collider_should_ignore :: proc(
	actor: Actor_ID,
	actors_to_ignore: ^[dynamic]Actor_ID,
) -> (
	bool,
	int,
) {
	for actor_to_ignore, i in actors_to_ignore {
		if actor == actor_to_ignore {
			return true, i
		}
	}
	return false, -1
}

collider_colliding_jumpthroughs :: proc(
	c: Collider,
	jumpthroughs_to_ignore: ^[dynamic]Actor_ID,
	block_director: ^BlockDirector,
	jumpthrough_director: ^JumpthroughDirector,
	collision_director: ^CollisionDirector,
	ignore: Actor_ID = NO_ACTOR_ID,
) -> [dynamic]Actor_ID {
	jumpthrough_actors: [dynamic]Actor_ID

	for actor, &block in block_director.blocks {
		if block.type == .Jump_Through &&
		   collider_collides_jumpthrough(
			   c,
			   actor,
			   jumpthroughs_to_ignore,
			   collision_director,
			   ignore,
		   ) {
			append(&jumpthrough_actors, actor)
		}
	}

	return jumpthrough_actors
}

collision_rectangle_render :: proc(r: ^CollisionRectangle) {
	rect := rl.Rectangle{r.offset.x, r.offset.y, r.size.x, r.size.y}
	rl.DrawRectangleLinesEx(rect, 1, rl.Fade(rl.YELLOW, 0.5))
}
