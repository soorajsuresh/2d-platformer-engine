package engine

import rl "vendor:raylib"
import "core:fmt"

Falling :: struct {
    velocity: Vector2,
    remainder: Vector2,
    acceleration: Vector2,
    state: Falling_Block_State,
    riders: [dynamic]Actor,
}

Falling_Block_State :: enum {
    Suspended,
    Falling,
    Landed
}

falling_block_update :: proc(scene: ^Scene, actor: Actor, block: ^Block, dt: f32) {
    block_collider := scene.colliders[actor]
    player_collider := scene.colliders[scene.player.actor]

    if block.type == .Solid && colliders_intersect_when_offset(block_collider, player_collider, Vector2{0, -1}) {
        block.falling.state = .Falling
        falling_block_collect_riders(scene, actor, block)
    }
    
    if block.type == .Jump_Through {
        if colliders_intersect_when_offset(block_collider, player_collider, Vector2{0, -1}) && !colliders_intersect(block_collider, player_collider) {
            block.falling.state = .Falling
        }
    }

    if block.falling.state == .Falling {
        falling_block_update_velocity(block, dt)
        falling_block_update_position(scene, actor, block, dt)
    }
}

// TODO: Test. Would probably need jump through falling blocks to test
falling_block_collect_riders :: proc(scene: ^Scene, actor: Actor, block: ^Block) {

    // for now, only the player can set off falling and hence collecting riders; so player is automatically a rider
    append(&block.falling.riders, scene.player.actor)

    // any falling blocks on top of this block
    actors := falling_block_colliding_solid_actors_when_offset(scene, actor, block, Vector2{0, -1})
    if len(actors) > 0 {
        for actor in actors {
            append(&block.falling.riders, actor)
        }
    }

    fmt.println(actors)
}

falling_block_update_velocity :: proc(block: ^Block, dt: f32) {
    block.falling.velocity = add(block.falling.velocity, scale(dt, block.falling.acceleration))
}

falling_block_update_position :: proc(scene: ^Scene, actor: Actor, block: ^Block, dt: f32) {
    displacement := subpixel_compute_displacement(block.falling.velocity.y, &block.falling.remainder.y, dt)
    move_through_displacement(scene, actor, Block, block, block.falling.velocity.y, displacement, falling_block_attempt_move_y, falling_block_move_y, falling_block_collide_y)

    // move player
    move_through_displacement(scene, scene.player.actor, Player, &scene.player, block.falling.velocity.y, displacement, player_attempt_move_y, player_move_y, player_collide_y)
    
    // move other falling blocks
    for rider in block.falling.riders {
        if rider != scene.player.actor {
            move_through_displacement(scene, rider, Block, &scene.blocks[rider], block.falling.velocity.y, displacement, falling_block_attempt_move_y, falling_block_move_y, falling_block_collide_y)
        }
    }
}

falling_block_attempt_move_y :: proc(scene: ^Scene, actor: Actor, block: ^Block, offset: f32) -> bool {
    solid_actor := falling_block_colliding_solid_when_offset(scene, actor, block, Vector2{0, offset})

    if solid_actor != NO_ACTOR {
        falling_block_collide_y(block)
        return false
    }

    return true
}

falling_block_colliding_solid_when_offset :: proc(scene: ^Scene, actor: Actor, block: ^Block, offset: Vector2) -> Actor {
    solid_actor := collider_intersecting_solid_actor_when_offset(scene, scene.colliders[actor], offset, block)
    if solid_actor != NO_ACTOR {
        return solid_actor
    }

    for other_actor, &other_block in scene.blocks {
        if other_block.type != .Jump_Through {
            continue
        }

        block_collider := scene.colliders[actor]
        other_block_collider := scene.colliders[other_actor]
        if !colliders_intersect_when_offset(block_collider, other_block_collider, Vector2{0,1}) {
            continue
        }

        if colliders_intersect(block_collider, other_block_collider) {
            continue
        }

        return other_actor
    }
    return NO_ACTOR
}

falling_block_colliding_solid_actors_when_offset :: proc(scene: ^Scene, actor: Actor, block: ^Block, offset: Vector2) -> [dynamic]Actor {
    actors := collider_intersecting_solid_actors_when_offset(scene, scene.colliders[actor], offset, block)

    for other_actor, &other_block in scene.blocks {
        if other_block.type != .Jump_Through {
            continue
        }

        block_collider := scene.colliders[actor]
        other_block_collider := scene.colliders[other_actor]
        if !colliders_intersect_when_offset(block_collider, other_block_collider, offset) {
            continue
        }

        if colliders_intersect(block_collider, other_block_collider) {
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
        
falling_block_move_y :: proc(scene: ^Scene, actor: Actor, block: ^Block, offset: f32) {
    transform := &scene.transforms[actor]
    collider := &scene.colliders[actor]
    transform.position = add(transform.position, Vector2{0, offset})
    collider.collision_rectangle.offset = transform.position
}

falling_block_render :: proc(scene: ^Scene, actor: Actor, block: ^Block) {
    transform := scene.transforms[actor]
    collider := scene.colliders[actor]
    w, h := collider.collision_rectangle.size.x, collider.collision_rectangle.size.y
    rl.DrawRectangleV(rl.Vector2{transform.position.x, transform.position.y}, rl.Vector2{w, h}, rl.BROWN)
}