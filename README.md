# veri

English | [日本語](README.ja.md)

A small foundation for formal verification in MoonBit, with reusable logical models and lemmas, implementations with contracts, and runtime differential checks.

## QuickStart

To use a published release, add it to your own project:

```sh
moon add mizchi/veri
```

Add the import and proof setting to the consuming package's `moon.pkg`:

```moonbit
import {
  "mizchi/veri/bounds",
}

options("proof-enabled": true)
```

Put this code in `digit.mbt`. Like core `Int::clamp`, `clamp` includes both bounds.
Use `clamp_half_open(value, lower, upper)` for an exclusive upper bound.
Both functions require valid bounds; their proof preconditions are not runtime checks.

```moonbit
pub fn digit(value : Int) -> Int where {
  proof_ensure: result => 0 <= result && result <= 9,
} {
  @bounds.clamp(value, 0, 9)
}

test "clamp includes its upper bound" {
  assert_eq(digit(10), 9)
}
```

```sh
moon test --target js
moon prove
```

This minimal proof uses bundled Why3 and Z3 on PATH.

## What veri adds to `moon prove`

`moon prove` checks the contracts you write. veri supplies the models, verified
code and checks to use around it, and states for each API what is proved and what
is only tested.

| Feature | What you get |
| --- | --- |
| **[Proved result checkers](docs/toolkit.md)** | `runtime/graph` and `runtime/sort` check a shortest-path, topological-order, cycle or sort result. Acceptance is a proved fact your contracts can use, without trusting the algorithm that produced it |
| **[Verified runtime APIs](docs/packages.md)** | Overflow-checked and wrapping integer arithmetic, binary search, persistent collections and `FixedArray` updates with contracts, proved under both mathematical and machine integers |
| **[Logical models and lemmas](docs/architecture.md)** | Bitvectors, IEEE 754, strings, arrays, sequences, maps, sets and graphs for your own `.mbtp` proofs |
| **[SMT-LIB terms as MoonBit values](docs/smtlib.md)** | Build typed queries, run Z3, and read counterexamples back as `UInt`, `Double`, `String` and other runtime types |
| **[Model checking in MoonBit](docs/model-workflows.md)** | Write a state machine in MoonBit, check safety, response and deadlocks, then replay every counterexample through the same `step` function |
| **[Model-based testing](docs/model-workflows.md#compare-operation-traces-with-implementations)** | Compare an implementation with a reference model on random operation traces and shrink failures |

### Check a result instead of trusting the algorithm

Dijkstra's implementation is tested, not proved. The checker is proved, so when it
accepts a result, the distance really is the shortest, and the caller's contract can say so:

```moonbit
// moon.pkg: import "mizchi/veri/runtime/graph", options("proof-enabled": true)
pub fn certify_route(
  graph : @graph.Graph,
  search : @graph.SearchResult,
  vertex : Int,
) -> Bool where {
  proof_ensure: accepted => accepted → @graph.shortest_at(graph, search, vertex, true),
} {
  graph.check_dijkstra(search)
}

test "a detour of cost 2 beats the direct edge of cost 3" {
  let graph = @graph.Graph::from_array(
    [
      { from: 0, to: 1, weight: 1 },
      { from: 1, to: 2, weight: 1 },
      { from: 0, to: 2, weight: 3 },
    ],
    vertex_count=3,
  )
  let search = graph.dijkstra(0)
  assert_true(certify_route(graph, search, 2))
  assert_eq(search.distance(2), Some(2))
  assert_eq(search.path_to(2), Some([0, 1, 2]))
}
```

`runtime/sort` works the same way for sorting: an accepted certificate proves that the
output is an ascending permutation of the input. The proofs cover soundness of
acceptance, not that every valid result is accepted.

### Ask Z3 about runtime values

`UInt` maps to a 32-bit bitvector, so this query wraps exactly like the runtime code.
It finds inputs for which the textbook midpoint `(low + high) / 2` falls below `low`:

```moonbit
// moon.pkg: import "mizchi/veri/smtlib" and "mizchi/veri/smtlib/solver"
async fn midpoint_counterexample() -> (UInt, UInt)? {
  let ctx = @smtlib.Context::new()
  let low : @smtlib.Typed[UInt] = ctx.typed("low")
  let high : @smtlib.Typed[UInt] = ctx.typed("high")
  let middle = ctx.bv_udiv(ctx.bv_add(low.term, high.term), ctx.literal(2U))
  let wrong = ctx.and_(
    ctx.bv_ule(low.term, high.term),
    ctx.bv_ult(middle, low.term),
  )
  match @solver.check(ctx, [wrong]) {
    Satisfiable(model) => Some((model.read(low).unwrap(), model.read(high).unwrap()))
    Unsatisfiable => None
    Undetermined => fail("the solver did not decide")
  }
}
```

`smtlib` itself runs on every backend and can evaluate the same terms without a
solver. `smtlib/solver` needs Z3 on PATH and the native or wasm backend.

### Model check a design and replay the counterexample

From a checkout of this repository, this checks a lease protocol in which clock skew lets two
nodes write at once:

```sh
moonx veri.mbtx check lease_clock/driver --module examples \
  --config '{"variant":0,"bound":4}' --safety single_writer --bound 4 --save trace.json
moonx veri.mbtx explain trace.json
```

The check finds a four-step counterexample, and `explain` lists what each step
changed. A bounded check covers only the given depth; `--complete` checks every state of a
finite model without Z3. To check your own model, see
[Practical verification workflows](docs/model-workflows.md).

### Know what is guaranteed

- The [package index](docs/packages.md) separates proofs from differential tests for
  each API. No custom `proof_axiomatized` declarations are used.
- [Negative controls](docs/verification.md) confirm that deliberately false claims are not proved.
- MoonBit's translation, Why3 and the solvers are trusted. Native floating-point
  operations are compared with Z3 rather than proved. See the
  [trusted boundary](docs/architecture.md#trusted-boundary-and-limitations).

## Documentation

| Guide | Contents |
| --- | --- |
| [Package index](docs/packages.md) | Available models, APIs, and guarantees |
| [Runtime APIs and graph checking](docs/toolkit.md) | Map / Set, search, checked arithmetic, codecs, Union-Find, parsers, paths, and topology |
| [Collections and arrays](docs/collections.md) | Lists, stacks, queues, priority queues, trees, and FixedArray update contracts |
| [Bitvectors and numeric models](docs/numerics.md) | Fixed-width bits, orders, number theory, reals, and rounding errors |
| [Verification guide](docs/verification.md) | Solver setup, moon prove, QuickCheck, and shrinking |
| [Writing loops](docs/loops.md) | Loop and recursion shapes that get a termination measure, with proved examples |
| [Benchmarks](docs/benchmarks.md) | Core comparisons, measurement conditions, and tuning results |
| [Proof architecture](docs/architecture.md) | Why3 / SMT-LIB bindings, runtime correspondence, and trusted boundaries |
| [SMT-LIB terms and runtime values](docs/smtlib.md) | Term builder, runtime type encoding, interpreter, solver sessions, and Z3 differential checks |
| [IEEE 754](docs/floating-point.md) | Float / Double APIs, reference checks, proof scope, and limitations |
| [Temporal model checking](docs/temporal.md) | moonx, Z3 / Apalache, and TaskGroup / lease-clock examples |
| [Practical verification workflows](docs/model-workflows.md) | CI suites, saved counterexamples, model builders, and implementation comparisons |

## License

[Apache-2.0](LICENSE).
