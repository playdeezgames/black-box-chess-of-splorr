package black_box_chess

import "core:math/bits"

// Works out where the pieces could be from the open squares: every way of standing that gives the numbers
// they show. A square empty in all of those is safe, and a board is fair when looking at safe squares, and
// at those they make safe, leaves only one way.

MOST :: 1 << 20
@(private = "file")
Way :: [PIECES]u8
@(private = "file")
ways: [MOST]Way

@(private = "file")
Clue :: struct {
	square, number: int,
}

// Every way that fits the open squares, into `ways`. `all` is false when there are too many to hold.
@(private = "file")
find_ways :: proc(b: ^Board, size: Size, truth: Way, open: u64) -> (count: int, all: bool) {
	squares := b.side * b.side
	clues: [SQUARES]Clue
	n := 0
	for s in 0 ..< squares {
		if has(open, s) {clues[n] = {s, attackers(b, truth, s)}; n += 1}
	}
	way: Way = NOWHERE
	return fill(b, clues[:n], open, &way, PIECES - 1, FIRST[size], 0)
}

// Puts piece p, and the ones before it down to `last`, everywhere they can go.
@(private = "file")
fill :: proc(b: ^Board, clues: []Clue, open: u64, way: ^Way, p, last, had: int) -> (count: int, all: bool) {
	count = had
	fits := (bit(b.side * b.side) - 1 if b.side < 8 else ~u64(0)) & ~open
	others: u64
	for q in p + 1 ..< PIECES {others |= bit(int(way[q]))}
	fits &= ~others
	if p == last {
		// The last piece adds one to a number where it attacks, and takes one off where it stands in another's way.
		for c in clues {
			adds, takes := b.reach[p][c.square], u64(0)
			now := 0
			for q in p + 1 ..< PIECES {
				s := int(way[q])
				if has(b.reach[p][c.square], s) {adds &= ~b.behind[c.square][s]}
				if has(b.reach[q][s], c.square) && b.between[s][c.square] & others == 0 {
					now += 1
					takes |= b.between[s][c.square]
				}
			}
			switch c.number - now {
			case 0:
				fits &= ~(adds ~ takes)
			case 1:
				fits &= adds & ~takes
			case -1:
				fits &= takes & ~adds
			case:
				fits = 0
			}
			if fits == 0 {break}
		}
	}
	for fits != 0 {
		s := int(bits.count_trailing_zeros(fits))
		fits &= fits - 1
		way[p] = u8(s)
		if p > last {
			count = fill(b, clues, open, way, p - 1, last, count) or_return
		} else {
			if count == MOST {return count, false}
			ways[count] = way^
			count += 1
		}
	}
	way[p] = NOWHERE
	return count, true
}

// Keeps the ways that show the true number on a square.
@(private = "file")
keep :: proc(b: ^Board, truth: Way, square, count: int) -> (n: int) {
	number := attackers(b, truth, square)
	for w in ways[:count] {
		if piece_at(w, square) < 0 && attackers(b, w, square) == number {
			ways[n] = w
			n += 1
		}
	}
	return
}

@(private = "file")
taken_somewhere :: proc(count: int) -> (set: u64) {
	for w in ways[:count] {
		for s in w {
			if s != NOWHERE {set |= bit(int(s))}
		}
	}
	return
}

// The squares to open at the start: a few at random, and more until the rest follows from them.
starting_squares :: proc(b: ^Board, size: Size, truth: [PIECES]u8, seed: ^u64) -> (given: u64) {
	squares := b.side * b.side
	add :: proc(b: ^Board, truth: Way, open: u64, squares: int, seed: ^u64) -> int {
		for {
			s := rand(seed, squares)
			if !has(open, s) && piece_at(truth, s) < 0 {return s}
		}
	}
	for _ in 0 ..< GIVEN[size] {given |= bit(add(b, truth, given, squares, seed))}
	count: int
	for {
		all: bool
		if count, all = find_ways(b, size, truth, given); all {break}
		given |= bit(add(b, truth, given, squares, seed))
	}
	open := given
	for count > 1 {
		safe := bit(squares) - 1 if squares < 64 else ~u64(0)
		safe &= ~(taken_somewhere(count) | open)
		if safe == 0 {
			s := add(b, truth, open, squares, seed)
			given |= bit(s)
			safe = bit(s)
		}
		for s in 0 ..< squares {
			if has(safe, s) && count > 1 {count = keep(b, truth, s, count)}
		}
		open |= safe
	}
	return
}

// The safe square that leaves the fewest ways, or -1 when no square is safe or one way is left.
best_safe_square :: proc(b: ^Board, size: Size, truth: [PIECES]u8, open: u64) -> int {
	count, _ := find_ways(b, size, truth, open)
	if count <= 1 {return -1}
	taken := taken_somewhere(count) | open
	best, fewest := -1, max(int)
	for s in 0 ..< b.side * b.side {
		if has(taken, s) {continue}
		number, left := attackers(b, truth, s), 0
		for w in ways[:count] {left += int(attackers(b, w, s) == number)}
		if left < fewest {best, fewest = s, left}
	}
	return best
}

// How many ways fit what is open.
ways_left :: proc(b: ^Board, size: Size, truth: [PIECES]u8, open: u64) -> int {
	count, _ := find_ways(b, size, truth, open)
	return count
}
