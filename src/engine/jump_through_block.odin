package engine

import rl "vendor:raylib"

jump_through_block_render :: proc(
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
		rl.Fade(rl.BLUE, 0.25),
	)
}
