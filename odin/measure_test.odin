#+build !js
package black_box_chess

@(require) import "core:fmt"
@(require) import "core:math/bits"
import "core:testing"
@(require) import "core:time"

// What the dealt boards are like. Only with -define:MEASURE=true.
MEASURE :: #config(MEASURE, false)

@(test)
what_the_boards_are_like :: proc(t: ^testing.T) {
	when MEASURE {
		seed: u64 = 1
		b := new(Board)
		defer free(b)
		for size in Size {
			N :: 12
			given, ways, asks, alone: int
			slowest: time.Duration
			began := time.tick_now()
			for _ in 0 ..< N {
				g: Game
				one := time.tick_now()
				deal(&g, b, size, &seed)
				slowest = max(slowest, time.tick_since(one))
				given += int(bits.count_ones(g.given))
				ways += ways_left(b, size, g.at, g.open)
				for ask(&g, b) {asks += 1}
				alone += int(ways_left(b, size, g.at, g.open) == 1)
			}
			fmt.printfln("%v: %.1f open at the start, %d ways then, %.1f good looks to settle it, settled %d of %d; slowest deal %v; all %v",
				size, f64(given) / N, ways / N, f64(asks) / N, alone, N, slowest, time.tick_since(began))
		}
	}
}
