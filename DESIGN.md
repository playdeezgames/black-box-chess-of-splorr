# Design

## The user's

- The game, from the 50 Games list ("then the black box chess game", December 26, 2026). The list has only the name.

## The agent's, open to change

Pitched to the user on December 25, 2026 (hidden pieces, numbers of attackers, pieces blocking each other, taken if ye look at one, a solver so that nothing is a guess), and built from that pitch. The rest was filled in while building:

- Three sizes: 5 by 5 with a rook, a bishop and a knight; 6 by 6 and 8 by 8 with a queen as well. No kings or pawns, and never two of a kind.
- Some squares are open from the start, as many as it takes for the rest to follow.
- **Winning is saying where they all are**, once. Being wrong loses, and so does looking at a piece.
- Pieces put down are only marks. When all are down, numbers that don't add up go red.
- "Ask for a safe one" has the solver look at the safe square that tells the most. A game with one of those doesn't count as a best.
- Best is the fewest squares looked at.
- All wording is a first draft.

The name is the list's. *Black Box* is also Eric Solomon's board game about finding hidden balls with rays; this shares the idea of a hidden board, not its rules.

## What the boards are like

12 of each size, looking only at squares that must be safe. All 36 could be settled that way.

| Size | Open at the start | Ways the pieces could stand then | Good looks to settle it |
|---|---|---|---|
| Small | 5.8 | 103 | 3.2 |
| Middle | 7.7 | 344 | 3.8 |
| Big | 9.9 | 1132 | 4.3 |

Dealing a big board took 44 to 102 ms in a browser. To measure again: `odin test odin -o:speed -define:MEASURE=true -define:ODIN_TEST_THREADS=1`.
