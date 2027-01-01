package engine

import "core:fmt"
import "core:time"
import rl "vendor:raylib"

start_tick: time.Tick = time.tick_now()

WINDOW_WIDTH: i32 = 512
WINDOW_HEIGHT: i32 = 288

TARGET_FPS: i32 = 60
GRAVITY: f32 = 0.6 * 3600
debug_mode: bool = true

// TODO: rename arguments like "player_actor" to "player_actor_id"
Actor_ID :: distinct u32
NO_ACTOR_ID :: Actor_ID(0)

TILE_SIZE: int = 32
TILE_COLUMNS: int = 512 / TILE_SIZE
TILE_ROWS: int = 288 / TILE_SIZE

Engine :: struct {
	step_through:  bool,
	should_update: bool,
	time_scale:    f32,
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

TileDirector :: struct {
	tiles: [dynamic]Tile,
}

// TODO: directors and scenes should refer to Actors not Actor_IDs
PlayerDirector :: struct {
	actor:  Actor_ID,
	player: Player,
}

BlockDirector :: struct {
	blocks: map[Actor_ID]Block,
}

JumpthroughDirector :: struct {
	jumpthroughs_to_ignore_lists: map[Actor_ID][dynamic]Actor_ID,
}

TransformDirector :: struct {
	transforms: map[Actor_ID]Transform,
}

CollisionDirector :: struct {
	colliders: map[Actor_ID]Collider,
}

Scene :: struct {
	name:       string,
	actors:     [dynamic]Actor_ID,
	next_actor: Actor_ID,
}

// Todo: not used yet
Actor :: struct {
	id:        Actor_ID,
	name:      string,
	parent_ID: Actor_ID,
	child_IDs: [dynamic]Actor_ID,
}

run :: proc() {
	engine: Engine
	engine_init(&engine)

	game: Game
	game_init(&game)

	log(.INFO, .ENGINE, "Initializing raylib.")
	rl.SetTraceLogLevel(rl.TraceLogLevel.WARNING)
	rl.InitWindow(WINDOW_WIDTH, WINDOW_HEIGHT, "2D Platformer Engine")
	rl.SetTargetFPS(TARGET_FPS)
	log(.INFO, .ENGINE, "raylib initialized.")

	for !rl.WindowShouldClose() {
		engine_update(&engine, &game)
		game_render(&game)
	}

	game_end(&game)

	rl.CloseWindow()
}

engine_init :: proc(engine: ^Engine) {
	log(.INFO, .ENGINE, "Initializing engine...")
	engine.step_through = false
	engine.should_update = false
	engine.time_scale = 1
	log(.INFO, .ENGINE, "Engine initialized.")
}

game_init :: proc(game: ^Game) {
	log(.INFO, .GAME, "Initializing game...")

	game.tile_director.tiles = make([dynamic]Tile)
	for y in 0 ..< TILE_ROWS {
		for x in 0 ..< TILE_COLUMNS {
			tile_director_create_tile(
				&game.tile_director,
				{f32(x * TILE_SIZE), f32(y * TILE_SIZE)},
			)
		}
	}

	game.block_director.blocks = make(map[Actor_ID]Block)
	game.jumpthrough_director.jumpthroughs_to_ignore_lists = make(map[Actor_ID][dynamic]Actor_ID)
	game.transform_director.transforms = make(map[Actor_ID]Transform)
	game.collision_director.colliders = make(map[Actor_ID]Collider)

	mainScene: Scene
	main_scene_init(game, &mainScene, "Main")
	game.scene = mainScene

	log(.INFO, .GAME, "Game initialized.")
}

main_scene_init :: proc(game: ^Game, scene: ^Scene, name: string) {
	log(.INFO, .SCENE, fmt.tprintf("Initializing [%s] scene.", name))
	scene.name = name
	game_create_player(game, scene, Vector2{512 - 128, 64})

	block_create(game, scene, Vector2{512 - 128, 128}, Vector2{32, 32})
	block_create(game, scene, Vector2{512 - 128, 128}, Vector2{32, 32})
	block_create(game, scene, Vector2{512 - 96, 128}, Vector2{32, 32})
	block_create(game, scene, Vector2{32, 160}, Vector2{64, 32})

	// floor and ceiling
	for x := 0; x < 512; x += 32 {
		block_create(game, scene, Vector2{f32(x), 256}, Vector2{32, 32})
		block_create(game, scene, Vector2{f32(x), 0}, Vector2{32, 32})
	}

	// walls
	for y := 0; y < 288; y += 32 {
		block_create(game, scene, Vector2{0, f32(y)}, Vector2{32, 32})
		block_create(game, scene, Vector2{512 - 32, f32(y)}, Vector2{32, 32})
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

	log(.INFO, .SCENE, "[Main] scene initialized .")
}

tile_director_create_tile :: proc(
	tile_director: ^TileDirector,
	position: Vector2,
	size: Vector2 = {32, 32},
) {
	append(&tile_director.tiles, Tile{position, size})
}

game_create_player :: proc(game: ^Game, scene: ^Scene, position: Vector2) {
	actor := scene_create_actor(scene)

	player: Player
	player_init(&player)

	jumpthroughs_to_ignore_list := make([dynamic]Actor_ID)

	transform := Transform {
		position = position,
	}

	collider := Collider {
		collision_rectangle = CollisionRectangle{position, Vector2{32, 32}},
	}

	player_director_register_player(&game.player_director, actor, &player)
	jumpthrough_director_register_ignore_list(
		&game.jumpthrough_director,
		actor,
		jumpthroughs_to_ignore_list,
	)
	transform_director_register_transform(&game.transform_director, actor, &transform)
	collision_director_register_collider(&game.collision_director, actor, &collider)
}

scene_create_actor :: proc(scene: ^Scene) -> Actor_ID {
	actor := scene.next_actor
	scene.next_actor += 1
	append(&scene.actors, actor)
	return actor
}

player_director_register_player :: proc(
	player_director: ^PlayerDirector,
	actor: Actor_ID,
	player: ^Player,
) {
	player_director.actor = actor
	player_director.player = player^
}

transform_director_register_transform :: proc(
	transform_director: ^TransformDirector,
	actor: Actor_ID,
	transform: ^Transform,
) {
	transform_director.transforms[actor] = transform^
}

collision_director_register_collider :: proc(
	collision_director: ^CollisionDirector,
	actor: Actor_ID,
	collider: ^Collider,
) {
	collision_director.colliders[actor] = collider^
}

jumpthrough_director_register_ignore_list :: proc(
	jumpthrough_director: ^JumpthroughDirector,
	actor: Actor_ID,
	jumpthroughs_to_ignore_list: [dynamic]Actor_ID,
) {
	jumpthrough_director.jumpthroughs_to_ignore_lists[actor] = jumpthroughs_to_ignore_list
}

block_create :: proc(
	game: ^Game,
	scene: ^Scene,
	position: Vector2,
	size: Vector2,
	type: Block_Type = .Solid,
	falling: bool = false,
) {
	actor := scene_create_actor(scene)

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


	block_add(&game.block_director, actor, &block)
	transform_director_register_transform(&game.transform_director, actor, &transform)
	collision_director_register_collider(&game.collision_director, actor, &collider)
}

jump_through_block_create :: proc(game: ^Game, scene: ^Scene, position, size: Vector2) {
	block_create(game, scene, position, size, .Jump_Through)
}

falling_block_create :: proc(game: ^Game, scene: ^Scene, position, size: Vector2) {
	block_create(game, scene, position, size, .Solid, falling = true)
}

block_add :: proc(block_director: ^BlockDirector, actor: Actor_ID, block: ^Block) {
	block_director.blocks[actor] = block^
}

engine_update :: proc(engine: ^Engine, game: ^Game) {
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

game_render :: proc(game: ^Game) {
	rl.BeginDrawing()
	rl.ClearBackground(rl.BLACK)

	scene_render(game, &game.scene)

	if debug_mode {
		debug_render(game)
	}

	rl.EndDrawing()
}

scene_render :: proc(game: ^Game, scene: ^Scene) {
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

	if (hit_block_actor != NO_ACTOR_ID) {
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

game_restart :: proc(game: ^Game) {
	log(.INFO, .SCENE, "Clearing game state.")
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
	log(.INFO, .SCENE, "Game state cleared.")
	game_init(game)
}

game_end :: proc(game: ^Game) {
	log(.INFO, .SCENE, "Ending game.")
	log(.INFO, .SCENE, "Freeing game memory.")
	delete(game.tile_director.tiles)
	delete(game.scene.actors)
	delete(game.block_director.blocks)
	for _, &list in game.jumpthrough_director.jumpthroughs_to_ignore_lists {
		delete(list)
	}
	delete(game.jumpthrough_director.jumpthroughs_to_ignore_lists)
	delete(game.transform_director.transforms)
	delete(game.collision_director.colliders)
	log(.INFO, .SCENE, "Game memory freed.")
	log(.INFO, .SCENE, "Game ended.")
}
