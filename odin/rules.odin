package black_box_chess

import "core:math/bits"

// The pure game: chess pieces stand hidden on a board. A square looked at says how many of them attack
// it, and one with a piece on it ends the game. Win by saying where every piece is. No text, no drawing.

PIECES :: 4
SQUARES :: 64

Piece :: enum u8 {
	Queen,
	Rook,
	Bishop,
	Knight,
}

Size :: enum i32 {
	Small,
	Middle,
	Big,
}

SIDE := [Size]int{.Small = 5, .Middle = 6, .Big = 8}
FIRST := [Size]int{.Small = 1, .Middle = 0, .Big = 0} // the small board has no queen
// Squares open from the start. The dealer adds more when these leave something to a guess.
GIVEN := [Size]int{.Small = 2, .Middle = 4, .Big = 7}

State :: enum i32 {
	None, // no board yet
	Playing,
	Won,
	Taken, // looked at a square with a piece on it
	Wrong, // said they were somewhere they weren't
}

NOWHERE :: 255

Record :: struct {
	games: i32,
	won:   i32,
	best:  i32, // fewest looks in a game won without asking; 0 for none
}

// Saved as plain bytes, so every size is spelled out. A square is row * side + column.
Game :: struct {
	size:    Size,
	state:   State,
	at:      [PIECES]u8, // where they are; NOWHERE for one not on this size of board
	guess:   [PIECES]u8, // where the player has put them
	open:    u64, // a bit each
	given:   u64,
	looks:   i32, // squares the player has looked at, asked ones too
	asked:   i32,
	last:    i32, // the square looked at last, or -1
	records: [Size]Record,
}

side :: proc(g: ^Game) -> int {return SIDE[g.size]}
pieces :: proc(size: Size) -> int {return PIECES - FIRST[size]}
in_play :: proc(size: Size, p: int) -> bool {return p >= FIRST[size]}
has :: proc "contextless" (set: u64, s: int) -> bool {return set >> uint(s) & 1 == 1}
bit :: proc "contextless" (s: int) -> u64 {return 1 << uint(s)}

// The squares a piece gets to on an empty board, and the ones strictly between two squares in line.
Board :: struct {
	side:    int,
	reach:   [PIECES][SQUARES]u64,
	between: [SQUARES][SQUARES]u64,
	behind:  [SQUARES][SQUARES]u64, // from the first square, in line past the second
}

make_board :: proc(b: ^Board, n: int) {
	b^ = {side = n}
	for a in 0 ..< n * n do for c in 0 ..< n * n {
		x, y := c % n - a % n, c / n - a / n
		if x == 0 && y == 0 {continue}
		if abs(x * y) == 2 {b.reach[Piece.Knight][a] |= bit(c)}
		straight, slant := x == 0 || y == 0, abs(x) == abs(y)
		if !straight && !slant {continue}
		b.reach[Piece.Queen][a] |= bit(c)
		b.reach[Piece.Rook if straight else Piece.Bishop][a] |= bit(c)
		step := sign(y) * n + sign(x)
		for s := a + step; s != c; s += step {
			b.between[a][c] |= bit(s)
			b.behind[a][s] |= bit(c)
		}
	}
}

@(private = "file")
sign :: proc(n: int) -> int {return int(n > 0) - int(n < 0)}

// How many of these pieces attack a square. A piece in the way blocks, whichever it is.
attackers :: proc "contextless" (b: ^Board, at: [PIECES]u8, square: int) -> (n: int) {
	all: u64
	for s in at {
		if s != NOWHERE {all |= bit(int(s))}
	}
	for s, p in at {
		if s != NOWHERE && has(b.reach[p][s], square) && b.between[s][square] & all == 0 {n += 1}
	}
	return
}

@(private)
rand :: proc(seed: ^u64, n: int) -> int {
	seed^ += 0x9E3779B97F4A7C15
	z := seed^
	z = (z ~ (z >> 30)) * 0xBF58476D1CE4E5B9
	z = (z ~ (z >> 27)) * 0x94D049BB133111EB
	return int((z ~ (z >> 31)) % u64(n))
}

piece_at :: proc(at: [PIECES]u8, square: int) -> int {
	for s, p in at {
		if int(s) == square {return p}
	}
	return -1
}

// A new board, one that can be worked out without a guess. The records stay.
deal :: proc(g: ^Game, b: ^Board, size: Size, seed: ^u64) {
	g.size, g.state = size, .Playing
	n := SIDE[size]
	make_board(b, n)
	g.at, g.guess = NOWHERE, NOWHERE
	for p in FIRST[size] ..< PIECES {
		for {
			s := rand(seed, n * n)
			if piece_at(g.at, s) >= 0 {continue}
			g.at[p] = u8(s)
			break
		}
	}
	g.given = starting_squares(b, size, g.at, seed)
	g.open = g.given
	g.looks, g.asked, g.last = 0, 0, -1
}

@(private = "file")
finish :: proc(g: ^Game, state: State) {
	g.state = state
	r := &g.records[g.size]
	r.games += 1
	if state == .Won {
		r.won += 1
		if g.asked == 0 && (r.best == 0 || g.looks < r.best) {r.best = g.looks}
	}
}

// Looks at a square that is neither open nor has one of the player's pieces on it.
look :: proc(g: ^Game, square: int) -> bool {
	if g.state != .Playing || square < 0 || square >= side(g) * side(g) || has(g.open, square) || piece_at(g.guess, square) >= 0 {return false}
	g.looks += 1
	g.last = i32(square)
	if piece_at(g.at, square) >= 0 {
		finish(g, .Taken)
	} else {
		g.open |= bit(square)
	}
	return true
}

// Puts a piece where the player thinks it is, or takes it off again from the same square.
put :: proc(g: ^Game, p, square: int) -> bool {
	if g.state != .Playing || p < 0 || p >= PIECES || !in_play(g.size, p) {return false}
	if square < 0 || square >= side(g) * side(g) || has(g.open, square) {return false}
	other := piece_at(g.guess, square)
	if other >= 0 {g.guess[other] = NOWHERE}
	if other != p {g.guess[p] = u8(square)}
	return true
}

all_put :: proc(g: ^Game) -> bool {
	for p in FIRST[g.size] ..< PIECES {
		if g.guess[p] == NOWHERE {return false}
	}
	return g.state != .None
}

// "That's them."
accuse :: proc(g: ^Game) -> bool {
	if g.state != .Playing || !all_put(g) {return false}
	finish(g, .Won if g.guess == g.at else .Wrong)
	return true
}

// Has a square that must be empty looked at. False when there is no such square: then the open ones already say it all.
ask :: proc(g: ^Game, b: ^Board) -> bool {
	if g.state != .Playing {return false}
	square := best_safe_square(b, g.size, g.at, g.open)
	if square < 0 {return false}
	if p := piece_at(g.guess, square); p >= 0 {g.guess[p] = NOWHERE}
	g.asked += 1
	g.looks += 1
	g.last = i32(square)
	g.open |= bit(square)
	return true
}

give_up :: proc(g: ^Game) {
	if g.state == .Playing && g.looks > 0 {g.records[g.size].games += 1}
	g.state = .None
}

// Whether kept bytes make a real game.
sound :: proc(g: ^Game) -> bool {
	if g.size < min(Size) || g.size > max(Size) || g.state < min(State) || g.state > max(State) {return false}
	for r in g.records {
		if r.won < 0 || r.won > r.games || r.best < 0 {return false}
	}
	if g.state == .None {return true}
	n := side(g) * side(g)
	if g.last < -1 || int(g.last) >= n || g.asked < 0 || g.looks < g.asked || g.given & ~g.open != 0 {return false}
	if n < 64 && g.open >> uint(n) != 0 {return false}
	seen, put: u64
	for p in 0 ..< PIECES {
		if !in_play(g.size, p) {
			if g.at[p] != NOWHERE || g.guess[p] != NOWHERE {return false}
			continue
		}
		s, u := int(g.at[p]), int(g.guess[p])
		if s >= n || has(seen | g.open, s) {return false}
		seen |= bit(s)
		if u == NOWHERE {continue}
		if u >= n || has(put | g.open, u) {return false}
		put |= bit(u)
	}
	return bits.count_ones(g.open &~ g.given) == u64(g.looks) - u64(g.state == .Taken)
}
