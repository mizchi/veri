# Writing loops for `moon prove`

[日本語](loops.ja.md)

`moon prove` must show that every loop terminates. A loop's `where` clause
accepts `proof_invariant`, `proof_yield` and `proof_reasoning`, but no measure,
so the compiler infers the measure from the loop guard. It infers one only for
simple guards. If it finds none, the loop's VC times out, even when the
invariants and the postcondition are right.

The rules below describe moonc v1.0.0-rc2 under the default prelude.
`just loop-capabilities` checks each of them (see
[Loop and integer-type probes](verification.md#loop-and-integer-type-probes)),
so a compiler change that makes a rule unnecessary is noticed. The examples
are in `examples/loops`. `just prove` proves them under the default prelude
and `just prove-machine` under the checked machine-integer prelude.

## Rules

| Write | Instead of | Why |
| --- | --- | --- |
| `i < n + 1` | `i <= n` | Only a strict `<` bound gets a measure. |
| `i < n`, plus `continue n, …` to leave early | `i < n && cond` | A guard containing `&&` gets no measure. |
| A linear bound, plus `continue` to leave once `r * r > m` | `r * r <= m` | A nonlinear guard gets no measure. |
| An `Int` counter | An `Int64` counter | The same loop gets a measure over `Int` and none over `Int64`. Other loop variables can be `Int64`. |
| Carry the answer in a loop variable and return it from `nobreak` | `break value` | After `break value`, the result loses what the invariant knew about the value. |
| `proof_decrease: span(lo, hi)`, with `span` defined in `.mbtp` | `proof_decrease: hi - lo` | A function's measure must be a logic function, and `-` is not one. |
| State `0UL <= x && x <= 0xffffffffffffffffUL` | Nothing | The default prelude reads `UInt64` as an unbounded integer, so `x / 2UL <= x` stays unproved when no range is stated. |

`break` itself is fine: a loop with a linear guard and a `break` still gets a
measure. Writing to an array inside the loop is also fine, including an
inner loop nested in an outer one; the array keeps its length.

## Examples

Count up to an inclusive bound:

```moonbit
pub fn count_inclusive(n : Int) -> Int where {
  proof_require: 0 <= n && n < 2147483647,
  proof_ensure: result => result == n + 1,
} {
  for j = 0, count = 0; j < n + 1; {
    continue j + 1, count + 1
  } nobreak {
    count
  } where {
    proof_invariant: 0 <= j && j <= n + 1,
    proof_invariant: count == j,
  }
}
```

Leave early without `&&` in the guard. `continue n, i` sets the counter to its
bound, which ends the loop, and keeps the answer in `found`:

```moonbit
pub fn index_of(xs : FixedArray[Int], key : Int) -> Int where {
  proof_ensure: result => -1 <= result && result < xs.length(),
  proof_ensure: result => result < 0 || xs[result] == key,
} {
  let n = xs.length()
  for i = 0, found = -1; i < n; {
    if xs[i] == key {
      continue n, i
    }
    continue i + 1, found
  } nobreak {
    found
  } where {
    proof_invariant: 0 <= i && i <= n,
    proof_invariant: -1 <= found && found < n,
    proof_invariant: found < 0 || xs[found] == key,
  }
}
```

Replace a nonlinear guard with a linear bound and an early exit. The
invariants describe both ways out: the counter reached its bound, or the next
square is too large.

```moonbit
pub fn isqrt(m : Int) -> Int where {
  proof_require: 0 <= m && m < 2147395600,
  proof_ensure: result => 0 <= result && result * result <= m,
  proof_ensure: result => m < (result + 1) * (result + 1),
} {
  for i = 0, r = 0; i < m + 1; {
    if (r + 1) * (r + 1) > m {
      continue m + 1, r
    }
    continue i + 1, r + 1
  } nobreak {
    r
  } where {
    proof_invariant: 0 <= r && r < 46340 && r * r <= m,
    proof_invariant: 0 <= i && i <= m + 1,
    proof_invariant: i == m + 1 || r == i,
    proof_invariant: i < m + 1 || m < (r + 1) * (r + 1),
  }
}
```

Give recursion a measure through a logic function:

```moonbit
// loops.mbtp
fn span(lo : Int, hi : Int) -> Int {
  hi - lo
}
```

```moonbit
pub fn steps(lo : Int, hi : Int) -> Int where {
  proof_require: 0 <= lo && lo <= hi,
  proof_decrease: span(lo, hi),
  proof_ensure: result => result == hi - lo,
} {
  if lo < hi {
    1 + steps(lo + 1, hi)
  } else {
    0
  }
}
```

`examples/loops` also contains `count64`, which keeps an `Int` counter next to
an `Int64` accumulator, and `half`, which states the `UInt64` range.

## When a loop VC fails

- A missing measure shows up as a failed `VC for <function>` goal rather than
  a failed `postcondition`. Check the guard against the table first.
- To tell termination from a wrong invariant, prove a copy of the loop with
  no invariants and a trivial postcondition such as
  `result => result == result`. The probes use this form. If the copy still
  fails, check two things before blaming the guard. Every `continue` must move
  the counter toward its bound (`continue i`, for example, never ends the loop),
  and the body's own obligations, such as array-bounds checks, must hold
  without the invariants you removed. If both hold, a missing measure is the
  likely cause.
- The default prelude treats machine integers as unbounded, so it does not
  catch overflow. The bounds in the examples' preconditions, and the
  `r < 46340` invariant in `isqrt`, keep `n + 1`, `m + 1` and `(r + 1) * (r + 1)`
  in range. The checked machine prelude (`MOON_PROVE_PRELUDE_OVERRIDE`) proves
  that they do.
