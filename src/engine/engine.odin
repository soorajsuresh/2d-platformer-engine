package engine

import "core:fmt"
import rl "vendor:raylib"

TARGET_FPS : i32 = 60
GRAVITY : f32 = 0.6 * 3600
DEBUG : bool = true

Engine :: struct {
    step_through : bool,
    should_update : bool,
    time_scale : f32,
}

Actor :: distinct u32
NO_ACTOR :: Actor(0)

Scene :: struct {
    actors : [dynamic]Actor,
    next_actor: Actor,

    transforms: map[Actor]Transform,
    colliders: map[Actor]Collider,

    player : Player,
    blocks : map[Actor]Block,
}

run :: proc() {
    engine : Engine
    engine_init(&engine)

    scene : Scene
    scene_init(&scene)

    rl.InitWindow(512, 288, "2D Platformer Engine")
    rl.SetTargetFPS(TARGET_FPS)

    for !rl.WindowShouldClose() {
        update(&engine, &scene)
        render(&scene)
    }

    scene_end(&scene)

    rl.CloseWindow()
}

engine_init :: proc(engine: ^Engine) {
    engine.step_through = false
    engine.should_update = false
    engine.time_scale = 1
}

scene_init :: proc(scene: ^Scene) {
    scene.transforms = make(map[Actor]Transform)
    scene.colliders = make(map[Actor]Collider)

    player_create(scene, Vector2{512-128, 64})

    scene.blocks = make(map[Actor]Block)
    block_create(scene, Vector2{512-128,128}, Vector2{32,32})
    block_create(scene, Vector2{512-128,128}, Vector2{32,32})
    block_create(scene, Vector2{512-96,128}, Vector2{32,32})
    block_create(scene, Vector2{32,160}, Vector2{64,32})
    for x := 0; x < 512; x += 32 {
        block_create(scene, Vector2{f32(x), 256}, Vector2{32, 32})
    }
    for y := 0; y < 288; y += 32 {
        block_create(scene, Vector2{0, f32(y)}, size = Vector2{32, 32})
        block_create(scene, Vector2{512 - 32, f32(y)}, size = Vector2{32, 32})
    }
    jump_through_block_create(scene, Vector2{256, 224}, size = Vector2{32, 32})
    jump_through_block_create(scene, Vector2{256, 224-32},size = Vector2{32, 32})
    jump_through_block_create(scene, Vector2{256+32, 224-32},size = Vector2{32, 32})
    jump_through_block_create(scene, Vector2{256+64, 224-32},size = Vector2{32, 32})
    jump_through_block_create(scene, Vector2{256+96, 224-32},size = Vector2{32, 32})
    falling_block_create(scene, Vector2{512-128-32,128}, Vector2{32, 32})
    block_create(scene, Vector2{512-128-32, 128-32}, Vector2{32, 32}, .Jump_Through, true)
    block_create(scene, Vector2{512-128-32, 128-64}, Vector2{32, 32}, .Jump_Through, true)
    block_create(scene, Vector2{512-128-32, 128-96}, Vector2{32, 32}, .Jump_Through, true)
}

player_create :: proc(scene: ^Scene, position: Vector2) {
    actor := actor_create(scene)
    
    player : Player
    player.actor = actor

    transform := Transform {
        position = position,
    }

    collider := Collider{
        collision_rectangle = CollisionRectangle{position, Vector2{32, 32}},
    }

    player_init(&player)

    player_add(scene, actor, player)
    transform_add(scene, actor, transform)
    collider_add(scene, actor, collider)
}

actor_create :: proc(scene: ^Scene) -> Actor {
    actor := scene.next_actor
    scene.next_actor += 1
    append(&scene.actors, actor)
    return actor
}

player_add :: proc(scene: ^Scene, actor: Actor, player: Player) {
    scene.player = player
}

transform_add :: proc(scene: ^Scene, actor: Actor, transform: Transform) {
    scene.transforms[actor] = transform
}

collider_add :: proc(scene: ^Scene, actor: Actor, collider: Collider) {
    scene.colliders[actor] = collider
}

block_create :: proc(scene: ^Scene, position: Vector2, size: Vector2, type: Block_Type = .Solid, falling: bool = false) {
    actor := actor_create(scene)

    block := Block {
        type = type
    }

    transform := Transform {
        position = position,
    }

    collider := Collider {
        collision_rectangle = CollisionRectangle{position, size}
    }
    
    // TODO: Falling Component?
    if !falling {
        block.has_falling = false
    } else {
        block.has_falling = true
        block.falling = Falling {
            acceleration = Vector2{0, GRAVITY},
            state = .Suspended
        }
    }

    block_add(scene, actor, block)
    transform_add(scene, actor, transform)
    collider_add(scene, actor, collider)
}

jump_through_block_create :: proc(scene: ^Scene, position, size: Vector2) {
    block_create(scene, position, size, .Jump_Through)
}

falling_block_create :: proc(scene: ^Scene, position, size: Vector2) {
    block_create(scene, position, size, .Solid, falling = true)
}

block_add :: proc(scene: ^Scene, actor: Actor, block: Block) {
    scene.blocks[actor] = block
}

update :: proc(engine: ^Engine, scene: ^Scene) {
    engine.time_scale = 0.25 if input.ctrl else 1
    dt : f32 = rl.GetFrameTime() * engine.time_scale

    input_update()

    if input.restart_pressed {
        scene_restart(scene)
    }

    if engine.step_through {
        if input.ctrl_pressed {
            engine.should_update = true
        }

        if engine.should_update {

            scene_update(scene, dt)
            
            engine.should_update = false
        }
    } else {
        scene_update(scene, dt)
    }
}

scene_update :: proc(scene: ^Scene, dt: f32) {
    player_update(scene, scene.player.actor, &scene.player, dt)
    falling_blocks_update(scene, dt)
}

falling_blocks_update :: proc(scene: ^Scene, dt: f32) {
    for actor, &block in scene.blocks {
        if block.has_falling {
            falling_block_update(scene, actor, &block, dt)
        }
    }
}

scene_restart :: proc(scene: ^Scene) {
    scene.next_actor = 0
    clear(&scene.actors)
    clear(&scene.transforms)
    clear(&scene.colliders)
    clear(&scene.blocks)
    scene_init(scene)
}

scene_end :: proc(scene: ^Scene) {
    delete(scene.actors)
    delete(scene.transforms)
    delete(scene.colliders)
    delete(scene.blocks)
}

render :: proc(scene: ^Scene) {
    rl.BeginDrawing()
    rl.ClearBackground(rl.BLACK)

    scene_render(scene)
    
    if DEBUG {
        debug_render(scene)
    }

    rl.EndDrawing()
}

scene_render :: proc(scene: ^Scene) {
    player_render(scene, &scene.player)

    for actor, &block in scene.blocks {
        if block.type == .Jump_Through {
            jump_through_block_render(scene, actor, &block)
        } else {
            if !block.has_falling {
                block_render(scene, actor, &block)
            } else {
                falling_block_render(scene, actor, &block)
            }
        }
    }
}

debug_render :: proc(scene : ^Scene) {
    
    player := &scene.player
    collider := scene.colliders[player.actor]
    collision_rectangle_render(&collider.collision_rectangle)
    for actor, &block in scene.blocks {
        collider := scene.colliders[actor]
        collision_rectangle_render(&collider.collision_rectangle)
    }
    
    text := fmt.ctprint("\n",
                        "FPS ", rl.GetFPS(), "\n",
                        "slowmo ", input.ctrl, "\n", 
                        "physics_state ", player.physics_state, "\n",
                        "action ", player.action, "\n",
                        "ground: ", player.ground, "\n",
                        "wall_right: ", player.wall_right, "\n",
                        "wall_left: ", player.wall_left, "\n",
                        "jump buffer ", player.jump_buffer, "\n",
                        "coyote time ", player.coyote_time, "\n",
                        "drop buffer ", player.drop_buffer, "\n",
                        "wall hold ", player.wall_hold, "\n",
                        "air jumps ", player.air_jumps_remaining, " / ", player.air_jumps, "\n",
                        "velocity.x: ", player.velocity.x, "\n",
                        "velocity.y ", player.velocity.y, "\n",
                        )
    
    draw_text_outlined(text, 8, -5, 10, rl.WHITE, rl.BLACK)
}

draw_text_outlined :: proc(text: cstring, x, y: i32, font_size: i32, text_color: rl.Color, outline_color: rl.Color, outline_size: i32 = 1) {
    for y_off := -outline_size; y_off <= outline_size; y_off += 1 {
        for x_off := -outline_size; x_off <= outline_size; x_off += 1 {
            if x_off == 0 && y_off == 0 {
                continue
            }

            rl.DrawText(text, x + x_off, y + y_off, font_size, outline_color)
        }
    }

    rl.DrawText(text, x, y, font_size, text_color)
}