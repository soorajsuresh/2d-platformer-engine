package engine

import "core:fmt"
import "core:time"

Logging_Level :: enum {
	INFO,
	DEBUG,
}

Logging_Category :: enum {
	ENGINE,
	GAME,
	SCENE,
}

LOGGING_LEVEL_ENABLED: [Logging_Level]bool = {
	.DEBUG = true,
	.INFO  = true,
}

LOGGING_CATEGORY_ENABLED: [Logging_Category]bool = {
	.ENGINE = true,
	.GAME   = true,
	.SCENE  = true,
}

log :: proc(level: Logging_Level, category: Logging_Category, message: string) {
	if !LOGGING_LEVEL_ENABLED[level] || !LOGGING_CATEGORY_ENABLED[category] {
		return
	}
	fmt.printfln("[%s] %v: [%v] %s", get_timestamp(), level, category, message)
}

get_timestamp :: proc() -> string {
	elapsed := time.tick_since(start_tick)
	elapsed_ns := time.duration_nanoseconds(elapsed)
	buf: [time.MIN_HMS_LEN]u8
	elapsed_hms := time.duration_to_string_hms(elapsed, buf[:])
	ms := (elapsed_ns / 1_000_000) % 1000
	return fmt.tprintf("%s.%03d", elapsed_hms, ms)
}
