# `moon prove` のためのループの書き方

[English](loops.md)

`moon prove` は、どのループも停止することを示す必要がある。ループの `where` に書けるのは
`proof_invariant`・`proof_yield`・`proof_reasoning` だけで、停止性の尺度は書けない。
尺度はコンパイラがループの条件から推論するが、推論できるのは単純な条件だけである。
推論できないと、不変条件や事後条件が正しくても、ループの VC が時間切れで落ちる。

以下は moonc v1.0.0-rc2 の既定の prelude での振る舞いである。各規則は
`just loop-capabilities` で検査している（[ループと整数の型の probe](verification.ja.md#ループと整数の型の-probe)）。
そのため、コンパイラの変更で規則が不要になれば気づける。例は `examples/loops` にあり、
既定の prelude では `just prove`、検査つきの機械整数 prelude では `just prove-machine` で証明している。

## 規則

| こう書く | 代わりに避けるもの | 理由 |
| --- | --- | --- |
| `i < n + 1` | `i <= n` | 尺度が付くのは `<` の上限だけ。 |
| `i < n` とし、途中で抜けるときは `continue n, …` | `i < n && cond` | `&&` を含む条件には尺度が付かない。 |
| 線形の上限で回し、`r * r > m` になったら `continue` で抜ける | `r * r <= m` | 非線形の条件には尺度が付かない。 |
| 数え上げる変数は `Int` | 数え上げる変数が `Int64` | 同じループでも `Int` なら尺度が付き、`Int64` では付かない。数え上げる変数以外は `Int64` でよい。 |
| 答えをループ変数で運び、`nobreak` から返す | `break value` | `break value` で抜けると、不変条件が知っていた値の情報がループの後で失われる。 |
| `.mbtp` に `span` を定義し `proof_decrease: span(lo, hi)` | `proof_decrease: hi - lo` | 関数の尺度は論理関数でなければならず、`-` は論理関数ではない。 |
| `0UL <= x && x <= 0xffffffffffffffffUL` を書く | 範囲を書かない | 既定の prelude は `UInt64` を上下限のない整数として扱うので、範囲を書かないと `x / 2UL <= x` も示せない。 |

`break` そのものは問題ない。条件が線形なら、`break` があっても尺度は付く。
ループの中で配列に書き込むことも問題ない。外側のループの中に、配列に書き込む内側のループがあっても、
配列の長さは保たれる。

## 例

上限を含めて数える:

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

条件に `&&` を書かずに途中で抜ける。`continue n, i` は数え上げる変数を上限にしてループを終え、
答えを `found` に残す:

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

非線形の条件を、線形の上限と途中の脱出に置き換える。不変条件には、ループを抜ける 2 つの道を書く。
数え上げる変数が上限に達したか、次の平方が大きすぎたかである。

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

再帰には、論理関数を通して尺度を与える:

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

`examples/loops` には、`Int` で数えながら `Int64` に数を貯める `count64` と、
`UInt64` の範囲を書く `half` もある。

## ループの VC が落ちたとき

- 尺度が無いときは、`postcondition` ではなく `VC for <関数名>` のゴールが落ちる。
  まず条件を上の表と照らし合わせる。
- 停止性と不変条件の誤りを見分けるには、不変条件を外し、事後条件を `result => result == result`
  のような自明なものにしたループの複製を証明する。probe もこの形を使っている。
  複製でも落ちるときは、条件を疑う前に 2 つを確かめる。どの `continue` も数え上げる変数を上限に
  近づけていること（例えば `continue i` ではループは終わらない）と、配列の範囲検査のような本体の
  検査が、外した不変条件なしでも成り立つことである。どちらも成り立つなら、尺度が付いていないことが
  有力な原因である。
- 既定の prelude は機械整数を上下限のない整数として扱うので、桁あふれを見逃す。
  例の事前条件の範囲と、`isqrt` の不変条件 `r < 46340` によって、`n + 1`・`m + 1`・`(r + 1) * (r + 1)`
  は範囲に収まる。そのことは検査つきの機械整数 prelude（`MOON_PROVE_PRELUDE_OVERRIDE`）で証明している。
