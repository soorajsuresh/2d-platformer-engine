package engine

import rl "vendor:raylib"

Block_Type :: enum {
	Solid,
	Jump_Through,
}

Block :: struct {
	type:        Block_Type,

	// TODO: I don't like that every block has these fields -> falling component
	// or maybe separate Block_Type into Block_Collision_Type and something else
	falling:     Falling,
	has_falling: bool,
}

block_render :: proc(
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
		rl.BLUE,
	)
}
