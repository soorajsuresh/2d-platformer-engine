package engine

import "core:fmt"
import rl "vendor:raylib"

TARGET_FPS: i32 = 60
GRAVITY: f32 = 0.6 * 3600
DEBUG: bool = true

Engine :: struct {
	step_through:  bool,
	should_update: bool,
	time_scale:    f32,
}

Actor :: distinct u32
NO_ACTOR :: Actor(0)

Scene :: struct {
	actors:     [dynamic]Actor,
	next_actor: Actor,
}

TILE_SIZE: int = 32
TILE_COLUMNS: int = 512 / TILE_SIZE
TILE_ROWS: int = 288 / TILE_SIZE

TileDirector :: struct {
	tiles: [dynamic]Tile,
}

PlayerDirector :: struct {
	actor:  Actor,
	player: Player,
}

BlockDirector :: struct {
	blocks: map[Actor]Block,
}

JumpthroughDirector :: struct {
	jumpthroughs_to_ignore_lists: map[Actor][dynamic]Actor,
}

TransformDirector :: struct {
	transforms: map[Actor]Transform,
}

CollisionDirector :: struct {
	colliders: map[Actor]Collider,
}

Game :: struct {
	tile_director:        TileDirector,
	player_director:      PlayerDirector,
	block_director:       BlockDirector,
	jumpthrough_director: JumpthroughDirector,
	transform_director:   TransformDirector,
	collision_director:   CollisionDirector,
	scene:                Scene,
}

run :: proc() {
	engine: Engine
	engine_init(&engine)

	game: Game
	game_init(&game)

	rl.InitWindow(512, 288, "2D Platformer Engine")
	rl.SetTargetFPS(TARGET_FPS)

	for !rl.WindowShouldClose() {
		update(&engine, &game)
		render(&game)
	}

	game_end(&game)

	rl.CloseWindow()
}

engine_init :: proc(engine: ^Engine) {
	engine.step_through = false
	engine.should_update = false
	engine.time_scale = 1
}

game_init :: proc(game: ^Game) {
	game.tile_director.tiles = make([dynamic]Tile)
	for y in 0 ..< TILE_ROWS {
		for x in 0 ..< TILE_COLUMNS {
			tile_create({f32(x * TILE_SIZE), f32(y * TILE_SIZE)}, &game.tile_director)
		}
	}

	game.block_director.blocks = make(map[Actor]Block)
	game.jumpthrough_director.jumpthroughs_to_ignore_lists = make(map[Actor][dynamic]Actor)
	game.transform_director.transforms = make(map[Actor]Transform)
	game.collision_director.colliders = make(map[Actor]Collider)

	scene: Scene
	scene_init(&scene, game)
	game.scene = scene
}

scene_init :: proc(scene: ^Scene, game: ^Game) {
	player_create(Vector2{512 - 128, 64}, scene, game)

	/*block_create(Vector2{512 - 128, 128}, Vector2{32, 32}, scene, game)
	block_create(Vector2{512 - 128, 128}, Vector2{32, 32}, scene, game)
	block_create(Vector2{512 - 96, 128}, Vector2{32, 32}, scene, game)
	block_create(Vector2{32, 160}, Vector2{64, 32}, scene, game)*/

	// floor and ceiling
	for x := 0; x < 512; x += 32 {
		block_create(Vector2{f32(x), 256}, Vector2{32, 32}, scene, game)
		block_create(Vector2{f32(x), 0}, Vector2{32, 32}, scene, game)
	}

	// walls
	for y := 0; y < 288; y += 32 {
		block_create(Vector2{0, f32(y)}, Vector2{32, 32}, scene, game)
		block_create(Vector2{512 - 32, f32(y)}, Vector2{32, 32}, scene, game)
	}

	/*jump_through_block_create(Vector2{256, 224}, Vector2{32, 32}, scene, game)
	jump_through_block_create(Vector2{256, 224 - 32}, Vector2{32, 32}, scene, game)
	jump_through_block_create(Vector2{256 + 32, 224 - 32}, Vector2{32, 32}, scene, game)
	jump_through_block_create(Vector2{256 + 64, 224 - 32}, Vector2{32, 32}, scene, game)
	jump_through_block_create(Vector2{256 + 96, 224 - 32}, Vector2{32, 32}, scene, game)
	falling_block_create(Vector2{512 - 128 - 32, 128}, Vector2{32, 32}, scene, game)

	for x := 96; x < 320; x += 32 {
		falling_block_create(Vector2{f32(x), 128}, Vector2{32, 32}, scene, game)
	}

	block_create(
		Vector2{512 - 128 - 32, 128 - 32},
		Vector2{32, 32},
		scene,
		game,
		.Jump_Through,
		true,
	)
	block_create(
		Vector2{512 - 128 - 32, 128 - 64},
		Vector2{32, 32},
		scene,
		game,
		.Jump_Through,
		true,
	)
	block_create(
		Vector2{512 - 128 - 32, 128 - 96},
		Vector2{32, 32},
		scene,
		game,
		.Jump_Through,
		true,
	)*/
}

tile_create :: proc(position: Vector2, tile_director: ^TileDirector, size: Vector2 = {32, 32}) {
	tile := Tile{position, size}
	append(&tile_director.tiles, tile)
}

player_create :: proc(position: Vector2, scene: ^Scene, game: ^Game) {
	actor := actor_create_and_add(scene)

	player: Player
	player_init(&player)

	jumpthroughs_to_ignore_list := make([dynamic]Actor)

	transform := Transform {
		position = position,
	}

	collider := Collider {
		collision_rectangle = CollisionRectangle{position, Vector2{32, 32}},
	}

	player_add(actor, &player, &game.player_director)
	jumpthroughs_to_ignore_add(actor, jumpthroughs_to_ignore_list, &game.jumpthrough_director)
	transform_add(actor, &transform, &game.transform_director)
	collider_add(actor, &collider, &game.collision_director)
}

actor_create_and_add :: proc(scene: ^Scene) -> Actor {
	actor := scene.next_actor
	scene.next_actor += 1
	append(&scene.actors, actor)
	return actor
}

player_add :: proc(actor: Actor, player: ^Player, player_director: ^PlayerDirector) {
	player_director.actor = actor
	player_director.player = player^
}

transform_add :: proc(
	actor: Actor,
	transform: ^Transform,
	transform_director: ^TransformDirector,
) {
	transform_director.transforms[actor] = transform^
}

collider_add :: proc(actor: Actor, collider: ^Collider, collision_director: ^CollisionDirector) {
	collision_director.colliders[actor] = collider^
}

jumpthroughs_to_ignore_add :: proc(
	actor: Actor,
	jumpthroughs_to_ignore_list: [dynamic]Actor,
	jumpthrough_director: ^JumpthroughDirector,
) {
	jumpthrough_director.jumpthroughs_to_ignore_lists[actor] = jumpthroughs_to_ignore_list
}

block_create :: proc(
	position: Vector2,
	size: Vector2,
	scene: ^Scene,
	game: ^Game,
	type: Block_Type = .Solid,
	falling: bool = false,
) {
	actor := actor_create_and_add(scene)

	block := Block {
		type = type,
	}

	// TODO: Block init? Just for symmetry with player
	// TODO: Falling Component?
	if !falling {
		block.has_falling = false
	} else {
		block.has_falling = true
		block.falling = Falling {
			acceleration = Vector2{0, GRAVITY},
			state        = .Suspended,
		}
	}

	transform := Transform {
		position = position,
	}

	collider := Collider {
		collision_rectangle = CollisionRectangle{position, size},
	}


	block_add(actor, &block, &game.block_director)
	transform_add(actor, &transform, &game.transform_director)
	collider_add(actor, &collider, &game.collision_director)
}

jump_through_block_create :: proc(position, size: Vector2, scene: ^Scene, game: ^Game) {
	block_create(position, size, scene, game, .Jump_Through)
}

falling_block_create :: proc(position, size: Vector2, scene: ^Scene, game: ^Game) {
	block_create(position, size, scene, game, .Solid, falling = true)
}

block_add :: proc(actor: Actor, block: ^Block, block_director: ^BlockDirector) {
	block_director.blocks[actor] = block^
}

update :: proc(engine: ^Engine, game: ^Game) {
	engine.time_scale = 0.25 if input.ctrl else 1
	dt: f32 = rl.GetFrameTime() * engine.time_scale

	input_update()

	if input.restart_pressed {
		game_restart(game)
	}

	if engine.step_through {
		if input.ctrl_pressed {
			engine.should_update = true
		}

		if engine.should_update {

			game_update(game, dt)

			engine.should_update = false
		}
	} else {
		game_update(game, dt)
	}
}

game_update :: proc(game: ^Game, dt: f32) {
	player_director := &game.player_director
	player_update(player_director.actor, &player_director.player, game, dt)

	falling_blocks_update(game, dt)
}

falling_blocks_update :: proc(game: ^Game, dt: f32) {
	for actor, &block in game.block_director.blocks {
		if block.has_falling {
			falling_block_update(actor, &block, game, dt)
		}
	}
}

game_restart :: proc(game: ^Game) {
	game.scene.next_actor = 0
	clear(&game.tile_director.tiles)
	clear(&game.scene.actors)
	clear(&game.block_director.blocks)
	for _, &list in game.jumpthrough_director.jumpthroughs_to_ignore_lists {
		clear(&list)
	}
	clear(&game.jumpthrough_director.jumpthroughs_to_ignore_lists)
	clear(&game.transform_director.transforms)
	clear(&game.collision_director.colliders)
	game_init(game)
}

game_end :: proc(game: ^Game) {
	delete(game.tile_director.tiles)
	delete(game.scene.actors)
	delete(game.block_director.blocks)
	for _, &list in game.jumpthrough_director.jumpthroughs_to_ignore_lists {
		delete(list)
	}
	delete(game.jumpthrough_director.jumpthroughs_to_ignore_lists)
	delete(game.transform_director.transforms)
	delete(game.collision_director.colliders)
}

render :: proc(game: ^Game) {
	rl.BeginDrawing()
	rl.ClearBackground(rl.BLACK)

	scene_render(&game.scene, game)

	if DEBUG {
		debug_render(game)
	}

	rl.EndDrawing()
}

scene_render :: proc(scene: ^Scene, game: ^Game) {
	player_render(
		game.player_director.actor,
		&game.player_director.player,
		&game.transform_director,
		&game.collision_director,
	)

	for actor, &block in game.block_director.blocks {
		if block.type == .Jump_Through {
			jump_through_block_render(actor, &game.transform_director, &game.collision_director)
		} else {
			if !block.has_falling {
				block_render(actor, &game.transform_director, &game.collision_director)
			} else {
				falling_block_render(actor, &game.transform_director, &game.collision_director)
			}
		}
	}
}

debug_render :: proc(game: ^Game) {
	player_actor := game.player_director.actor
	player_collider := &game.collision_director.colliders[player_actor]

	// player collider
	collision_rectangle_render(&player_collider.collision_rectangle)

	// block colliders
	for actor, &block in game.block_director.blocks {
		collider := game.collision_director.colliders[actor]
		collision_rectangle_render(&collider.collision_rectangle)
	}

	// debug text
	player := &game.player_director.player
	transform_director := &game.transform_director
	text := fmt.ctprint(
		"\n",
		"FPS ",
		rl.GetFPS(),
		"\n",
		"slowmo ",
		input.ctrl,
		"\n",
		"physics_state ",
		player.physics_state,
		"\n",
		"action ",
		player.action,
		"\n",
		"ground: ",
		player.ground,
		"\n",
		"wall_right: ",
		player.wall_right,
		"\n",
		"wall_left: ",
		player.wall_left,
		"\n",
		"jump buffer ",
		player.jump_buffer,
		"\n",
		"coyote time ",
		player.coyote_time,
		"\n",
		"drop buffer ",
		player.drop_buffer,
		"\n",
		"wall hold ",
		player.wall_hold,
		"\n",
		"air jumps ",
		player.air_jumps_remaining,
		" / ",
		player.air_jumps,
		"\n",
		"position.x",
		transform_director.transforms[player_actor].position.x,
		"\n",
		"position.y",
		transform_director.transforms[player_actor].position.y,
		"\n",
		"velocity.x: ",
		player.velocity.x,
		"\n",
		"velocity.y ",
		player.velocity.y,
		"\n",
	)
	draw_text_outlined(text, 8, -5, 10, rl.WHITE, rl.BLACK)

	origin := add(
		transform_director.transforms[player_actor].position,
		scale(0.5, Vector2{32, 32}),
	)
	mouse_position := rl.GetMousePosition()
	direction := normalize(subtract(Vector2{mouse_position.x, mouse_position.y}, origin))

	ray_cast := RayCast {
		origin    = origin,
		direction = direction,
	}

	hit_block_actor, hit_block_position := raycast_colliding_block(
		&ray_cast,
		&game.block_director,
		&game.collision_director,
	)

	if (hit_block_actor != NO_ACTOR) {
		rl.DrawLineV(
			rl.Vector2{ray_cast.origin.x, ray_cast.origin.y},
			rl.Vector2{hit_block_position.x, hit_block_position.y},
			rl.YELLOW,
		)
		rl.DrawCircleV(rl.Vector2{hit_block_position.x, hit_block_position.y}, 4, rl.YELLOW)
	}

	// cursor
	rl.DrawCircleV(rl.Vector2{mouse_position.x, mouse_position.y}, 4, rl.ORANGE)
}

draw_text_outlined :: proc(
	text: cstring,
	x, y: i32,
	font_size: i32,
	text_color: rl.Color,
	outline_color: rl.Color,
	outline_size: i32 = 1,
) {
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
