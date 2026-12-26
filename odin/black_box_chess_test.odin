#+build !js
package black_box_chess

import "core:fmt"
import "core:strings"
import "core:testing"

PAGE :: #load("../web/index.html", string)

expect :: testing.expect
expect_value :: testing.expect_value

@(private = "file")
shows :: proc(a: ^App, text: string) -> bool {
	v := make_view(a)
	for e in v.elems[:v.count] {
		if strings.contains(e.text, text) {return true}
	}
	return false
}

@(test)
pieces_attack_like_chess_pieces :: proc(t: ^testing.T) {
	b := new(Board)
	defer free(b)
	make_board(b, 8)
	count :: proc(b: ^Board, p: Piece, s: int) -> (n: int) {
		at: [PIECES]u8 = NOWHERE
		at[p] = u8(s)
		for q in 0 ..< 64 {n += attackers(b, at, q)}
		return
	}
	totals: [Piece]int
	for p in Piece do for s in 0 ..< 64 {totals[p] += count(b, p, s)}
	// The well-known counts of moves on an empty board
	expect_value(t, totals, [Piece]int{.Queen = 1456, .Rook = 896, .Bishop = 560, .Knight = 336})
	// A rook on a8 and a knight on d8: the rook sees as far as the knight, and the knight jumps
	at: [PIECES]u8 = NOWHERE
	at[Piece.Rook], at[Piece.Knight] = 0, 3
	expect_value(t, attackers(b, at, 2), 1)
	expect_value(t, attackers(b, at, 3), 1)
	expect_value(t, attackers(b, at, 4), 0)
	expect_value(t, attackers(b, at, 8), 1)
	expect_value(t, attackers(b, at, 9), 1)
	expect_value(t, attackers(b, at, 0), 0)
}

// The solver against trying everything, one square at a time.
@(test)
the_solver_misses_nothing :: proc(t: ^testing.T) {
	b := new(Board)
	defer free(b)
	seed: u64 = 3
	for _ in 0 ..< 12 {
		g: Game
		deal(&g, b, .Small, &seed)
		open := g.given
		for {
			n := 0
			for x in 0 ..< 25 do for y in 0 ..< 25 do for z in 0 ..< 25 {
				if x == y || y == z || x == z || has(open, x) || has(open, y) || has(open, z) {continue}
				at := [PIECES]u8{NOWHERE, u8(x), u8(y), u8(z)}
				fits := true
				for s in 0 ..< 25 {fits &&= !has(open, s) || attackers(b, at, s) == attackers(b, g.at, s)}
				n += int(fits)
			}
			expect_value(t, ways_left(b, .Small, g.at, open), n)
			if n == 1 {break}
			open |= bit(best_safe_square(b, .Small, g.at, open))
		}
	}
}

@(test)
every_board_can_be_worked_out :: proc(t: ^testing.T) {
	b := new(Board)
	defer free(b)
	seed: u64 = 8
	for size in Size {
		for _ in 0 ..< 4 {
			g: Game
			deal(&g, b, size, &seed)
			expect(t, sound(&g))
			for p in 0 ..< PIECES {expect_value(t, g.at[p] != NOWHERE, in_play(size, p))}
			// Only safe squares are asked for, and in the end one way is left.
			for ask(&g, b) {expect(t, sound(&g) && g.state == .Playing)}
			expect_value(t, ways_left(b, size, g.at, g.open), 1)
			g.guess = g.at
			expect(t, accuse(&g))
			expect(t, g.state == .Won && g.records[size].won == 1)
			expect_value(t, g.records[size].best, 0) // asked, so not a best
		}
	}
}

@(test)
looking_putting_and_saying_so :: proc(t: ^testing.T) {
	a := new(App)
	defer free(a)
	a.seed = 5
	g := &a.game
	click(a, .Square, 3)
	expect_value(t, g.state, State.None)
	click(a, .Deal, int(Size.Middle))
	expect(t, a.screen == .Play && g.state == .Playing && g.size == .Middle)
	click(a, .Accuse) // nobody down yet
	expect_value(t, g.state, State.Playing)
	safe := -1
	for s in 0 ..< 36 {
		if !has(g.open, s) && piece_at(g.at, s) < 0 {safe = s; break}
	}
	click(a, .Tool, 1)
	click(a, .Square, safe)
	expect(t, int(g.guess[0]) == safe && g.looks == 0)
	click(a, .Tool, 0)
	click(a, .Square, safe) // never looks under one's own piece
	expect(t, a.tool == 1 && g.looks == 0)
	click(a, .Square, safe) // and off again
	expect_value(t, g.guess[0], u8(NOWHERE))
	click(a, .Tool, 0)
	click(a, .Square, safe)
	expect(t, g.looks == 1 && has(g.open, safe) && int(g.last) == safe)
	click(a, .Square, safe)
	expect_value(t, g.looks, 1)
	for p in 0 ..< PIECES {
		click(a, .Tool, p + 1)
		click(a, .Square, int(g.at[p]))
	}
	expect(t, all_put(g) && mismatches(a) == 0 && shows(a, "might even be them"))
	click(a, .Accuse)
	r := g.records[Size.Middle]
	expect(t, g.state == .Won && r.won == 1 && r.games == 1 && r.best == 1)
	expect(t, shows(a, "They'd been so quiet"))
	click(a, .Again)
	expect(t, g.state == .Playing && g.looks == 0 && a.tool == 0)
	click(a, .Square, int(g.at[2]))
	expect(t, g.state == .Taken && g.records[Size.Middle].games == 2 && sound(g))
	expect(t, shows(a, "There was a bishop on"))
	free_all(context.temp_allocator)
}

@(test)
the_wrong_squares_lose_and_numbers_go_red :: proc(t: ^testing.T) {
	a := new(App)
	defer free(a)
	a.seed = 9
	g := &a.game
	click(a, .Deal, 0)
	n := 1
	for s in 0 ..< 25 { // everybody somewhere they aren't
		if n > 3 {break}
		if has(g.open, s) || piece_at(g.at, s) >= 0 {continue}
		click(a, .Tool, n + 1)
		click(a, .Square, s)
		n += 1
	}
	expect(t, all_put(g))
	for s in 0 ..< 25 {
		red := has(g.open, s) && attackers(&a.board, g.guess, s) != attackers(&a.board, g.at, s)
		expect_value(t, .Mismatch in cell(a, s, mismatches(a)).flags, red)
	}
	click(a, .Accuse)
	expect(t, g.state == .Wrong && g.records[Size.Small] == Record{1, 0, 0} && sound(g))
	expect(t, .Shown in cell(a, int(g.at[1]), 0).flags && .Mistake in cell(a, int(g.guess[1]), 0).flags)
	free_all(context.temp_allocator)
}

@(test)
a_board_under_way_is_asked_about :: proc(t: ^testing.T) {
	a := new(App)
	defer free(a)
	a.seed = 2
	g := &a.game
	click(a, .Deal, 0)
	click(a, .Give_Up) // nothing done yet: just another
	expect(t, a.screen == .Play && g.records[Size.Small].games == 0)
	click(a, .Ask)
	expect(t, g.asked == 1 || a.enough)
	click(a, .Menu)
	click(a, .Deal, 2)
	expect(t, a.screen == .Give_Up && g.size == .Small)
	click(a, .Carry_On)
	expect(t, a.screen == .Play && g.size == .Small)
	click(a, .Give_Up)
	click(a, .Again)
	expect(t, a.screen == .Play && g.records[Size.Small].games == 1 && g.looks == 0)
	click(a, .Tool, 1) // no queen on the small board
	expect_value(t, a.tool, 0)
	free_all(context.temp_allocator)
}

@(test)
only_real_saves_are_kept :: proc(t: ^testing.T) {
	b := new(Board)
	defer free(b)
	g: Game
	expect(t, sound(&g))
	seed: u64 = 4
	deal(&g, b, .Middle, &seed)
	ask(&g, b)
	expect(t, sound(&g))
	bad := g
	bad.at[1] = bad.at[2]
	expect(t, !sound(&bad))
	bad = g
	bad.at[1] = 40
	expect(t, !sound(&bad))
	bad = g
	bad.looks += 1
	expect(t, !sound(&bad))
	bad = g
	bad.size = Size(7)
	expect(t, !sound(&bad))
	bad = g
	bad.guess[0] = u8(bad.last)
	expect(t, !sound(&bad))
}

@(test)
the_page_tables_match :: proc(t: ^testing.T) {
	has_text :: proc(t: ^testing.T, text: string) {expect(t, strings.contains(PAGE, text), text)}
	has_text(t, `const KIND = ["h1", "text", "stat", "bad", "good", "button", "tool", "tool on"];`)
	has_text(t, `const FLAG = ["open", "given", "last", "mismatch", "shown", "mistake"];`)
	has_text(t, fmt.tprintf("const KEYS = {{ a: %d, t: %d, n: %d }}, SQUARE = %d, TOOL = %d;", int(Action.Ask), int(Action.Accuse), int(Action.Again), int(Action.Square), int(Action.Tool)))
	expect(t, len(Elem_Kind) == 8 && len(Cell_Flag) == 6)
	free_all(context.temp_allocator)
}
