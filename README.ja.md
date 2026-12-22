# veri

[English](README.md) | 日本語

MoonBit の形式検証を使うための小さな基盤。再利用する論理モデル・補題、契約付き実装、実行時の差分検査を用意する。

## QuickStart

公開版を利用する場合は、自分のプロジェクトで依存を追加する。

```sh
moon add mizchi/veri
```

利用するパッケージの `moon.pkg` に import と証明の設定を追加する。

```moonbit
import {
  "mizchi/veri/bounds",
}

options("proof-enabled": true)
```

次のコードを `digit.mbt` に置く。`clamp` は標準の `Int::clamp` と同じ閉区間で、
上限を含む。半開区間には `clamp_half_open(value, lower, upper)` を使う。
どちらも有効な上下限を要求し、証明の事前条件は実行時の境界検査ではない。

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

この最小例の証明には同梱 Why3 と PATH 上の Z3 を使う。

## `moon prove` に加えて veri でできること

`moon prove` は自分で書いた契約を検査する。veri はその周辺で使うモデル、検証済みの
実装、検査手段を提供し、どこまでが証明でどこからがテストかを API ごとに明記する。

| 機能 | できること |
| --- | --- |
| **[証明済みの結果検査器](docs/toolkit.ja.md)** | `runtime/graph` と `runtime/sort` で、最短経路・トポロジカル順序・閉路・ソートの結果を検査する。受理された結果の正しさは証明済みの事実として契約に使え、結果を作ったアルゴリズムを信頼しなくてよい |
| **[検証済みの実行時 API](docs/packages.ja.md)** | オーバーフロー検査付き・ラップする整数演算、二分探索、永続コレクション、`FixedArray` の更新。契約は数学的整数と機械整数の両方で証明している |
| **[論理モデルと補題](docs/architecture.ja.md)** | Bitvector、IEEE 754、文字列、配列、列、Map、集合、グラフ。自分の `.mbtp` の証明から使える |
| **[MoonBit の値としての SMT-LIB 項](docs/smtlib.ja.md)** | 型付きの問い合わせを組み立てて Z3 を実行し、反例を `UInt`、`Double`、`String` などの実行時型で受け取る |
| **[MoonBit で書くモデル検査](docs/model-workflows.ja.md)** | 状態機械を MoonBit で書き、安全性・応答性・デッドロックを検査する。反例は同じ `step` 関数で再生する |
| **[モデルベーステスト](docs/model-workflows.ja.md#実装との操作列の差分テスト)** | ランダムな操作列で実装と参照モデルを比較し、失敗例を縮小する |

### アルゴリズムを信頼せず、結果を検査する

Dijkstra 法の実装はテストだけで、証明はしていない。証明してあるのは検査器なので、
検査器が受理すれば距離は本当に最短であり、呼び出し側の契約にもそう書ける。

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

ソートも `runtime/sort` で同じように扱える。証明書が受理されれば、出力は入力を昇順に
並べ替えたものだと証明される。証明しているのは受理した結果の正しさで、正しい結果を
必ず受理することまでは証明していない。

### 実行時の値について Z3 に問い合わせる

`UInt` は 32 ビットの bitvector に対応するので、この問い合わせは実行時のコードと同じように
ラップする。よくある中点計算 `(low + high) / 2` が `low` を下回る入力を探す例。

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

`smtlib` 本体は全バックエンドで動き、同じ項をソルバーなしで評価することもできる。
`smtlib/solver` には PATH 上の Z3 と、native または wasm バックエンドが必要。

### 設計をモデル検査し、反例を再生する

このリポジトリのチェックアウトで次を実行すると、時計のずれによって 2 つのノードが同時に
書き込めてしまうリースのプロトコルを検査する。

```sh
moonx veri.mbtx check lease_clock/driver --module examples \
  --config '{"variant":0,"bound":4}' --safety single_writer --bound 4 --save trace.json
moonx veri.mbtx explain trace.json
```

4 ステップの反例が見つかり、`explain` が各ステップでの変化を示す。上限付きの検査で
分かるのは指定した深さまで。`--complete` を使うと、有限モデルの全状態を Z3 なしで検査する。
自分のモデルを検査する方法は[実用ワークフロー](docs/model-workflows.ja.md)を参照。

### 保証範囲を確かめる

- [パッケージ一覧](docs/packages.ja.md)で、証明と差分テストを API ごとに区別している。
  独自の `proof_axiomatized` 宣言は使っていない。
- [意図的に誤らせた命題](docs/verification.ja.md)が証明されないことも検査している。
- MoonBit の変換、Why3、ソルバーは信頼する前提。ネイティブの浮動小数点演算は証明では
  なく Z3 との比較で確認している。詳細は[信頼する境界](docs/architecture.ja.md#信頼する境界と未対応)を参照。

## ドキュメント

| 文書 | 内容 |
| --- | --- |
| [パッケージ一覧](docs/packages.ja.md) | 提供するモデル・API と保証範囲 |
| [実行時 API・グラフ検査](docs/toolkit.ja.md) | Map / Set、探索、整数演算、codec、Union-Find、パーサ、経路・トポロジー検査 |
| [コレクション・配列](docs/collections.ja.md) | List、Stack、Queue、優先キュー、木、FixedArray の更新と契約 |
| [Bitvector・数値モデル](docs/numerics.ja.md) | 固定幅ビット列、順序、整数論、実数、丸め誤差 |
| [検証手順](docs/verification.ja.md) | ソルバーの設定、moon prove、QuickCheck と shrinking |
| [ループの書き方](docs/loops.ja.md) | 停止性の尺度が付くループと再帰の書き方、証明済みの例 |
| [ベンチマーク](docs/benchmarks.ja.md) | core との比較方法、計測条件、チューニング結果 |
| [証明の仕組み](docs/architecture.ja.md) | Why3 / SMT-LIB との接続、実行時型との対応、信頼する境界 |
| [SMT-LIB の項と実行時の値](docs/smtlib.ja.md) | 項の構築、実行時型の符号化、評価器、ソルバーのセッション、Z3 との差分検査 |
| [IEEE 754](docs/floating-point.ja.md) | Float / Double の API、参照検査、証明範囲と未対応機能 |
| [時相論理のモデル検査](docs/temporal.ja.md) | moonx、Z3 / Apalache、TaskGroup・lease-clock の例 |
| [実用ワークフロー](docs/model-workflows.ja.md) | CI スイート、反例の保存、モデル構築、実装との比較 |

## ライセンス

[Apache-2.0](LICENSE)。
