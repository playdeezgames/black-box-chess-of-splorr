package black_box_chess

import "core:fmt"
import "core:math/bits"

// The screens as a view model: `make_view` lists what the page shows, `cell` what is on a square,
// and `click` runs an action. All wording is here, a first draft for the user to approve.

TITLE :: "Black Box Chess of SPLORR!!"

HOW_TO_PLAY := [?]string {
	"There are chess pieces on this board. Ye can't see them. They can see ye.",
	"Look at a square and it tells ye how many pieces attack it, moving the way chess pieces do. A piece that's in the way blocks the ones behind it, and it doesn't matter whose side anybody's on.",
	"Look at a square with a piece on it and ye've been taken. That's the end of that.",
	"When ye think ye know where somebody is, pick the piece and put it there. That only marks the square. When they're all down, any number that doesn't add up goes red.",
	"When ye're sure, say \"That's them\". Ye only get to say it once.",
	"Every board can be worked out without a guess. If ye can't see how, ask, and somebody'll look at a safe square for ye. It won't count as a best, though.",
}

PIECE_NAME := [Piece]string {
	.Queen  = "queen",
	.Rook   = "rook",
	.Bishop = "bishop",
	.Knight = "knight",
}

SIZE_NAME := [Size]string {
	.Small  = "Small: 5 by 5, three pieces",
	.Middle = "Middle: 6 by 6, four pieces",
	.Big    = "Big: 8 by 8, four pieces",
}

Screen :: enum u8 {
	Title,
	How_To_Play,
	Give_Up, // are ye sure?
	Play,
}

// web/index.html has these in the same order.
Elem_Kind :: enum u8 {
	Title,
	Text,
	Stat,
	Bad,
	Good,
	Button,
	Tool, // a button in the tray; its arg is the tool
	Tool_On, // the one in hand
}

// web/index.html names some of these by number for its keys; a test pins them.
Action :: enum u8 {
	None,
	Carry_On,
	How_To_Play,
	Menu,
	Deal, // arg: the size
	Square, // look at it, or put the piece in hand there
	Tool, // arg: 0 to look, or 1 + the piece
	Ask,
	Accuse,
	Give_Up,
	Again, // another board of the same size
}

Elem :: struct {
	kind:   Elem_Kind,
	action: Action,
	arg:    int,
	text:   string,
}

View :: struct {
	elems: [20]Elem,
	count: int,
}

App :: struct {
	game:   Game,
	screen: Screen,
	tool:   int, // 0 to look, or 1 + a piece
	next:   Size, // what to deal if the board under way is given up
	enough: bool, // asked, but the open squares already settle it
	seed:   u64,
	board:  Board,
}

@(private = "file")
add :: proc(v: ^View, kind: Elem_Kind, text: string, action := Action.None, arg := 0) {
	v.elems[v.count] = {kind, action, arg, text}
	v.count += 1
}

square_name :: proc(g: ^Game, s: int) -> string {
	return fmt.tprintf("%c%d", rune('a' + s % side(g)), side(g) - s / side(g))
}

@(private = "file")
under_way :: proc(g: ^Game) -> bool {return g.state == .Playing && (g.looks > 0 || g.guess != NOWHERE)}

@(private = "file")
add_sizes :: proc(v: ^View, g: ^Game) {
	for size in Size {
		r := g.records[size]
		text := SIZE_NAME[size]
		if r.games > 0 {text = fmt.tprintf("%s · won %d of %d%s", text, r.won, r.games, r.best > 0 ? fmt.tprintf(" · best %d", r.best) : "")}
		add(v, .Button, text, .Deal, int(size))
	}
}

make_view :: proc(a: ^App) -> (v: View) {
	g := &a.game
	add(&v, .Title, TITLE)
	switch a.screen {
	case .Title:
		add(&v, .Text, "The pieces are in there somewhere. Ye can count how many are looking at ye, and that's all ye're getting.")
		if g.state == .Playing {add(&v, .Button, "Carry on", .Carry_On)}
		add_sizes(&v, g)
		add(&v, .Button, "How to Play", .How_To_Play)
	case .How_To_Play:
		for line in HOW_TO_PLAY {add(&v, .Text, line)}
		add(&v, .Button, "Back", .Menu)
	case .Give_Up:
		add(&v, .Text, "Ye've started on this board. Leave now and it counts as lost, and ye'll never know who was in there.")
		add(&v, .Button, "Deal another", .Again)
		add(&v, .Button, "Go back to it", .Carry_On)
	case .Play:
		add(&v, .Stat, fmt.tprintf("%s looked at%s", squares_text(int(g.looks)), g.asked > 0 ? fmt.tprintf(" · %d asked for", g.asked) : ""))
		#partial switch g.state {
		case .Won:
			best := g.records[g.size].best
			add(&v, .Good, "That's them. They'd been so quiet, too.")
			if g.asked == 0 && g.looks == best {
				add(&v, .Text, "Nobody's done one this size in fewer.")
			} else if best > 0 {
				add(&v, .Stat, fmt.tprintf("Best: %s", squares_text(int(best))))
			}
		case .Taken:
			p := Piece(piece_at(g.at, int(g.last)))
			add(&v, .Bad, fmt.tprintf("There was a %s on %s. Ye've been taken.", PIECE_NAME[p], square_name(g, int(g.last))))
		case .Wrong:
			add(&v, .Bad, "That's not them. They were here all along.")
		case .Playing:
			for t in 0 ..= PIECES {
				if t > 0 && !in_play(g.size, t - 1) {continue}
				name := t == 0 ? "Look" : fmt.tprintf("%s%s", PIECE_NAME[Piece(t - 1)], g.guess[t - 1] != NOWHERE ? "\tdown" : "")
				add(&v, .Tool_On if t == a.tool else .Tool, name, .Tool, t)
			}
			if a.enough {
				add(&v, .Text, "Ye don't need another one. What's open already says where everybody is.")
			} else if all_put(g) {
				n := bits.count_ones(mismatches(a))
				add(&v, .Bad if n > 0 else .Text, n > 0 ? fmt.tprintf("They're all down, but %s add up.", n == 1 ? "one number doesn't" : fmt.tprintf("%d numbers don't", n)) : "They're all down, and all the numbers add up. That might even be them.")
			} else if a.tool == 0 {
				add(&v, .Text, "Click a square to see how many pieces attack it.")
			} else {
				add(&v, .Text, fmt.tprintf("Click where ye think the %s is.", PIECE_NAME[Piece(a.tool - 1)]))
			}
			if all_put(g) {add(&v, .Button, "That's them (T)", .Accuse)}
			add(&v, .Button, "Ask for a safe one (A)", .Ask)
		}
		if g.state == .Playing {
			add(&v, .Button, "Another board", .Give_Up)
		} else {
			add(&v, .Button, "Another board (N)", .Again)
		}
		add(&v, .Button, "Menu", .Menu)
	}
	return
}

@(private = "file")
squares_text :: proc(n: int) -> string {return fmt.tprintf("%d %s", n, n == 1 ? "square" : "squares")}

// --- The board

// The open squares whose numbers the player's pieces don't make, once they are all down.
mismatches :: proc(a: ^App) -> (set: u64) {
	g := &a.game
	if !all_put(g) {return}
	for s in 0 ..< side(g) * side(g) {
		if has(g.open, s) && attackers(&a.board, g.guess, s) != attackers(&a.board, g.at, s) {set |= bit(s)}
	}
	return
}

Cell_Flag :: enum u8 {
	Open,
	Given, // open from the start
	Last, // looked at last
	Mismatch,
	Shown, // the board is over, and this piece was here
	Mistake, // the board is over, and the player had put a piece here that wasn't
}

Cell :: struct {
	number: int, // attackers, or -1
	piece:  int, // a Piece, or -1
	flags:  bit_set[Cell_Flag;i32],
}

cell :: proc(a: ^App, s: int, wrong: u64) -> (c: Cell) {
	g := &a.game
	c = {-1, piece_at(g.guess, s), {}}
	if has(g.open, s) {
		c.number = attackers(&a.board, g.at, s)
		c.flags += {.Open}
		if has(g.given, s) {c.flags += {.Given}}
		if has(wrong, s) {c.flags += {.Mismatch}}
	}
	if int(g.last) == s {c.flags += {.Last}}
	if g.state != .Playing {
		truth := piece_at(g.at, s)
		if truth >= 0 {
			c.flags += {.Shown}
		}
		if c.piece >= 0 && c.piece != truth {c.flags += {.Mistake}}
		if truth >= 0 {c.piece = truth}
	}
	return
}

// --- Clicks

@(private = "file")
new_board :: proc(a: ^App, size: Size) {
	deal(&a.game, &a.board, size, &a.seed)
	a.tool = 0
	a.screen = .Play
}

// After a kept game is loaded.
wake :: proc(a: ^App) {make_board(&a.board, side(&a.game))}

click :: proc(a: ^App, action: Action, arg := 0) {
	g := &a.game
	a.enough = false
	switch action {
	case .None:
	case .How_To_Play:
		a.screen = .How_To_Play
	case .Menu:
		a.screen = .Title
	case .Carry_On:
		if g.state == .Playing {a.screen = .Play}
	case .Deal:
		if a.screen != .Title || arg < 0 || arg >= len(Size) {return}
		a.next = Size(arg)
		if under_way(g) {a.screen = .Give_Up} else {new_board(a, a.next)}
	case .Give_Up:
		if a.screen != .Play || g.state != .Playing {return}
		a.next = g.size
		if under_way(g) {a.screen = .Give_Up} else {new_board(a, a.next)}
	case .Again:
		if a.screen == .Give_Up {
			give_up(g)
			new_board(a, a.next)
		} else if a.screen == .Play && g.state != .Playing {
			new_board(a, g.size)
		}
	case .Square, .Tool, .Ask, .Accuse:
		if a.screen != .Play || g.state != .Playing {return}
		#partial switch action {
		case .Square:
			if a.tool > 0 {
				put(g, a.tool - 1, arg)
			} else if p := piece_at(g.guess, arg); p >= 0 {
				a.tool = p + 1 // never look under one's own piece: take it in hand
			} else {
				look(g, arg)
			}
		case .Tool:
			if arg == 0 || arg > 0 && arg <= PIECES && in_play(g.size, arg - 1) {a.tool = arg}
		case .Ask:
			a.enough = !ask(g, &a.board)
		case .Accuse:
			accuse(g)
		}
	}
}
