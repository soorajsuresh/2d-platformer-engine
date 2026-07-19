package engine

import "core:math"

subpixel_compute_displacement :: proc(speed: f32, remainder: ^f32, dt: f32) -> f32 {
    remainder^ += speed * dt
    displacement := math.round(remainder^)
    remainder^ -= displacement
    return displacement
}

move_through_displacement :: proc(scene: ^Scene, actor: Actor, $T: typeid, object: ^T, speed: f32, displacement: f32, attempt_move: proc(scene: ^Scene, actor: Actor, object: ^T, offset: f32) -> bool, move: proc(scene: ^Scene, actor: Actor, object: ^T, offset: f32), collide: proc(object: ^T)) {
    displacement := displacement
    if displacement != 0 {
        step := sign(displacement)

        for displacement != 0 {
            if attempt_move(scene, actor, object, step) {
                move(scene, actor, object, step)
            } else {
                break
            }

            displacement -= step
        }
    } else if speed != 0 {
        if !attempt_move(scene, actor, object, sign(speed)) {
            collide(object)
        }
    }
}

subpixel_move_through_displacement :: proc(scene: ^Scene, actor: Actor, $T: typeid, object: ^T, speed: f32, remainder: ^f32, attempt_move: proc(scene: ^Scene, actor: Actor, object: ^T, offset: f32) -> bool, move: proc(scene: ^Scene, actor: Actor, object: ^T, offset: f32), collide: proc(object: ^T), dt: f32) {
    displacement := subpixel_compute_displacement(speed, remainder, dt)
    move_through_displacement(scene, actor, T, object, speed, displacement, attempt_move, move, collide)
}