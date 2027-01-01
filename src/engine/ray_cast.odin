package engine

import "core:math"

RayCast :: struct {
	origin, direction: Vector2,
	max_distance:      f32,
}

raycast_colliding_block :: proc(
	ray_cast: ^RayCast,
	block_director: ^BlockDirector,
	collision_director: ^CollisionDirector,
	ignore: Actor_ID = NO_ACTOR_ID,
) -> (
	Actor_ID,
	Vector2,
) {
	block_actor_closest: Actor_ID
	t_closest: f32
	hit: bool = false
	for actor, &block in block_director.blocks {
		ray_cast_collides, ray_cast_hit_t := raycast_collides_block(
			ray_cast,
			collision_director.colliders[actor].collision_rectangle,
		)
		if actor != ignore && block.type == .Solid && ray_cast_collides {
			if !hit {
				hit = true
				block_actor_closest = actor
				t_closest = ray_cast_hit_t
			} else {
				if ray_cast_hit_t <= t_closest {
					block_actor_closest = actor
					t_closest = ray_cast_hit_t
				}
			}
		}
	}
	if hit {
		return block_actor_closest, add(ray_cast.origin, scale(t_closest, ray_cast.direction))
	}
	return NO_ACTOR_ID, Vector2{}
}

raycast_collides_block :: proc(ray_cast: ^RayCast, rectangle: CollisionRectangle) -> (bool, f32) {
	t1, t2, t3, t4: f32
	ray_cast_enter_x, ray_cast_exit_x, ray_cast_enter_y, ray_cast_exit_y: f32

	if ray_cast.direction.x == 0 {
		if !in_interval(
			ray_cast.origin.x,
			rectangle.offset.x,
			rectangle.offset.x + rectangle.size.x,
		) {
			return false, 0
		}
		ray_cast_enter_x = math.NEG_INF_F32
		ray_cast_exit_x = math.INF_F32
	} else {
		t1 = (rectangle.offset.x - ray_cast.origin.x) / ray_cast.direction.x
		t2 = (rectangle.offset.x + rectangle.size.x - ray_cast.origin.x) / ray_cast.direction.x
		ray_cast_enter_x = min(t1, t2)
		ray_cast_exit_x = max(t1, t2)
	}

	if ray_cast.direction.y == 0 {
		if !in_interval(
			ray_cast.origin.y,
			rectangle.offset.y,
			rectangle.offset.y + rectangle.size.y,
		) {
			return false, 0
		}
		ray_cast_enter_y = math.NEG_INF_F32
		ray_cast_exit_y = math.INF_F32
	} else {
		t3 = (rectangle.offset.y - ray_cast.origin.y) / ray_cast.direction.y
		t4 = (rectangle.offset.y + rectangle.size.y - ray_cast.origin.y) / ray_cast.direction.y
		ray_cast_enter_y = min(t3, t4)
		ray_cast_exit_y = max(t3, t4)
	}

	ray_cast_enter_t := max(ray_cast_enter_x, ray_cast_enter_y)
	ray_cast_exit_t := min(ray_cast_exit_x, ray_cast_exit_y)
	ray_cast_hit_t := ray_cast_enter_t
	collides := ray_cast_exit_t >= 0 && ray_cast_enter_t <= ray_cast_exit_t
	if collides && ray_cast_enter_t < 0 {
		ray_cast_hit_t = ray_cast_exit_t
	}
	return collides, ray_cast_hit_t
}
