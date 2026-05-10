extends Object

## Single source of truth for pet window size (must match [member Window.size] set in DesktopApp._configure_window).
## Reference via `preload("res://petdock_window_constants.gd")` from other scripts.
const WIDTH := 600
const HEIGHT := 700

static func duck_center_offset() -> Vector2:
	return Vector2(WIDTH * 0.5, HEIGHT * 0.5)
