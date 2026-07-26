package engine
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

collider_colliding_solid_actor_when_offset :: proc(
	scene: ^Scene,
	c: Collider,
	offset: Vector2,
	ignore: Actor = NO_ACTOR,
) -> Actor {
	offset_collider := c
	offset_collider.collision_rectangle.offset = add(
		offset_collider.collision_rectangle.offset,
		offset,
	)
	return collider_colliding_solid_actor(scene, offset_collider, ignore)
}

collider_colliding_solid_actors_when_offset :: proc(
	scene: ^Scene,
	c: Collider,
	offset: Vector2,
	ignore: Actor = NO_ACTOR,
) -> [dynamic]Actor {
	offset_collider := c
	offset_collider.collision_rectangle.offset = add(
		offset_collider.collision_rectangle.offset,
		offset,
	)
	return collider_colliding_solid_actors(scene, offset_collider, ignore)
}

colliders_collide :: proc(c, d: Collider) -> bool {
	return rectangles_intersect(c.collision_rectangle, d.collision_rectangle)
}

collider_colliding_solid_actor :: proc(scene: ^Scene, c: Collider, ignore: Actor) -> Actor {
	return rectangle_intersecting_solid_actor(scene, c.collision_rectangle, ignore)
}

collider_colliding_solid_actors :: proc(
	scene: ^Scene,
	c: Collider,
	ignore: Actor = NO_ACTOR,
) -> [dynamic]Actor {
	return rectangle_intersecting_solid_actors(scene, c.collision_rectangle, ignore)
}

rectangle_intersecting_solid_actor :: proc(
	scene: ^Scene,
	r: CollisionRectangle,
	ignore: Actor,
) -> Actor {
	for actor, &block in scene.blocks {
		if actor != ignore &&
		   block.type == .Solid &&
		   rectangles_intersect(r, scene.colliders[actor].collision_rectangle) {
			return actor
		}
	}
	return NO_ACTOR
}

rectangle_intersecting_solid_actors :: proc(
	scene: ^Scene,
	r: CollisionRectangle,
	ignore: Actor,
) -> [dynamic]Actor {
	solids: [dynamic]Actor
	for actor, &block in scene.blocks {
		if actor != ignore &&
		   block.type == .Solid &&
		   rectangles_intersect(r, scene.colliders[actor].collision_rectangle) {
			append(&solids, actor)
		}
	}
	return solids
}

rectangles_intersect :: proc(r, s: CollisionRectangle) -> bool {
	return(
		r.offset.x < s.offset.x + s.size.x &&
		r.offset.x + r.size.x > s.offset.x &&
		r.offset.y < s.offset.y + s.size.y &&
		r.offset.y + r.size.y > s.offset.y \
	)
}

collider_collides_jumpthrough_actor :: proc(
	scene: ^Scene,
	collider: Collider,
	jumpthrough_actor: Actor,
	jumpthroughs_to_ignore: ^[dynamic]Actor,
	ignore: Actor = NO_ACTOR,
) -> bool {
	jumpthrough_collider := scene.colliders[jumpthrough_actor]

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

collider_should_ignore :: proc(actor: Actor, actors_to_ignore: ^[dynamic]Actor) -> (bool, int) {
	for actor_to_ignore, i in actors_to_ignore {
		if actor == actor_to_ignore {
			return true, i
		}
	}
	return false, -1
}

collider_colliding_jumpthrough_actors :: proc(
	scene: ^Scene,
	c: Collider,
	jumpthroughs_to_ignore: ^[dynamic]Actor,
	ignore: Actor = NO_ACTOR,
) -> [dynamic]Actor {
	jumpthrough_actors: [dynamic]Actor

	for actor, &block in scene.blocks {
		if block.type == .Jump_Through &&
		   collider_collides_jumpthrough_actor(scene, c, actor, jumpthroughs_to_ignore, ignore) {
			append(&jumpthrough_actors, actor)
		}
	}

	return jumpthrough_actors
}

collision_rectangle_render :: proc(r: ^CollisionRectangle) {
	rect := rl.Rectangle{r.offset.x, r.offset.y, r.size.x, r.size.y}
	rl.DrawRectangleLinesEx(rect, 1, rl.Fade(rl.YELLOW, 0.5))
}
