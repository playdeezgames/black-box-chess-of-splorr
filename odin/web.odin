#+build js
package black_box_chess

import "base:runtime"

// The browser side: hands the view and the board to web/index.html and takes clicks back.
// The game is saved after every click, as the plain bytes of Save.

foreign import host "env"

@(default_calling_convention = "contextless")
foreign host {
	now_ms :: proc() -> f64 --- // Date.now(); only seeds the generator
	load_game :: proc(ptr: rawptr, len: i32) -> bool --- // false unless exactly len bytes were kept
	save_game :: proc(ptr: rawptr, len: i32) ---
	dom_clear :: proc() ---
	dom_add :: proc(kind, action, arg: i32, ptr: [^]u8, len: i32) ---
	dom_cell :: proc(square, number, piece, flags: i32) --- // -1 for no number and no piece
	dom_end :: proc() ---
}

// Change VERSION whenever Game or the meaning of its numbers changes: old saves are then dropped,
// unless main can bring them up to date.
VERSION :: 1

Save :: struct {
	version: i32,
	game:    Game,
}

@(private = "file")
app: App
@(private = "file")
kept: Save

main :: proc() {
	if load_game(&kept, size_of(Save)) && kept.version == VERSION && sound(&kept.game) {app.game = kept.game}
	app.seed = u64(now_ms())
	wake(&app)
	redraw()
}

// Kept so odin.js does not call _end straight after main; the page has no frame loop.
@(export)
step :: proc(dt: f64, c: runtime.Context) -> bool {
	return true
}

@(export)
on_click :: proc "c" (action, arg: i32) {
	context = runtime.default_context()
	if action <= 0 || action > i32(max(Action)) {return}
	click(&app, Action(action), int(arg))
	kept = {VERSION, app.game}
	save_game(&kept, size_of(Save))
	redraw()
}

@(private = "file")
redraw :: proc() {
	v := make_view(&app)
	dom_clear()
	for e in v.elems[:v.count] {
		dom_add(i32(e.kind), i32(e.action), i32(e.arg), raw_data(e.text), i32(len(e.text)))
	}
	if app.screen == .Play {
		wrong := mismatches(&app) if app.game.state == .Playing else 0
		for i in 0 ..< side(&app.game) * side(&app.game) {
			c := cell(&app, i, wrong)
			dom_cell(i32(i), i32(c.number), i32(c.piece), transmute(i32)c.flags)
		}
	}
	dom_end()
	free_all(context.temp_allocator)
}
