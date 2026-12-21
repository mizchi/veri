///|
/// Wrapping addition with a proof over unbounded integers. Branches avoid
/// intermediate overflow even with Why3's checked machine-integer prelude.
pub fn add(
  x : UInt32,
  y : UInt32,
) -> UInt32 where {
  proof_require: 0U <= x && x <= 0xffffffffU,
  proof_require: 0U <= y && y <= 0xffffffffU,
  proof_ensure: result => Bv32::eq(model(result), Bv32::add(model(x), model(y))),
  proof_ensure: result => 0U <= result && result <= 0xffffffffU,
  proof_ensure: result => {
    @integer.eq(
      @integer.from_uint(result),
      @integer.modulo(
        @integer.add(@integer.from_uint(x), @integer.from_uint(y)),
        @integer.add(@integer.from_uint(0xffffffffU), @integer.from_uint(1U)),
      ),
    )
  },
} {
  let room = 0xffffffffU - x
  if y > room {
    y - room - 1U
  } else {
    x + y
  }
}

///|
/// Wrapping subtraction, with no underflow in intermediate operations.
pub fn sub(
  x : UInt32,
  y : UInt32,
) -> UInt32 where {
  proof_require: 0U <= x && x <= 0xffffffffU,
  proof_require: 0U <= y && y <= 0xffffffffU,
  proof_ensure: result => Bv32::eq(model(result), Bv32::sub(model(x), model(y))),
  proof_ensure: result => 0U <= result && result <= 0xffffffffU,
  proof_ensure: result => {
    @integer.eq(
      @integer.from_uint(result),
      @integer.modulo(
        @integer.sub(@integer.from_uint(x), @integer.from_uint(y)),
        @integer.add(@integer.from_uint(0xffffffffU), @integer.from_uint(1U)),
      ),
    )
  },
} {
  if x >= y {
    x - y
  } else {
    0xffffffffU - (y - x - 1U)
  }
}

///|
/// Unsigned comparison, proved equivalent to bitvector unsigned order.
pub fn less(
  x : UInt32,
  y : UInt32,
) -> Bool where {
  proof_require: 0U <= x && x <= 0xffffffffU,
  proof_require: 0U <= y && y <= 0xffffffffU,
  proof_ensure: result => result == Bv32::ult(model(x), model(y)),
} {
  x < y
}

///|
/// Multiplication modulo 2^32 by 16-bit halves, so that every intermediate
/// product fits even under the checked machine prelude.
fn mul_halves(
  x : UInt32,
  y : UInt32,
) -> UInt32 where {
  proof_require: 0U <= x && x <= 0xffffffffU,
  proof_require: 0U <= y && y <= 0xffffffffU,
  proof_ensure: result => 0U <= result && result <= 0xffffffffU,
  proof_ensure: result => {
    @integer.eq(
      @integer.from_uint(result),
      @integer.modulo(
        @integer.mul(@integer.from_uint(x), @integer.from_uint(y)),
        @integer.add(@integer.from_uint(0xffffffffU), @integer.from_uint(1U)),
      ),
    )
  },
} {
  let half = 0x10000U
  let x_high = x / half
  let x_low = x % half
  let y_high = y / half
  let y_low = y % half
  proof_assert @integer.lt(@integer.from_uint(x_high), @integer.from_uint(half))
  proof_assert @integer.lt(@integer.from_uint(x_low), @integer.from_uint(half))
  proof_assert @integer.lt(@integer.from_uint(y_high), @integer.from_uint(half))
  proof_assert @integer.lt(@integer.from_uint(y_low), @integer.from_uint(half))
  proof_assert @integer.le(
    @integer.mul(@integer.from_uint(x_low), @integer.from_uint(y_low)),
    @integer.mul(
      @integer.from_uint(x_low),
      @integer.sub(@integer.from_uint(half), @integer.one()),
    ),
  )
  proof_assert @integer.le(
    @integer.mul(@integer.from_uint(x_low), @integer.from_uint(y_low)),
    @integer.mul(
      @integer.sub(@integer.from_uint(half), @integer.one()),
      @integer.sub(@integer.from_uint(half), @integer.one()),
    ),
  )
  let low = x_low * y_low
  proof_assert @integer.le(
    @integer.mul(@integer.from_uint(x_high), @integer.from_uint(y_low)),
    @integer.mul(
      @integer.from_uint(x_high),
      @integer.sub(@integer.from_uint(half), @integer.one()),
    ),
  )
  proof_assert @integer.le(
    @integer.mul(@integer.from_uint(x_high), @integer.from_uint(y_low)),
    @integer.mul(
      @integer.sub(@integer.from_uint(half), @integer.one()),
      @integer.sub(@integer.from_uint(half), @integer.one()),
    ),
  )
  let high_low = x_high * y_low % half
  proof_assert @integer.le(
    @integer.mul(@integer.from_uint(x_low), @integer.from_uint(y_high)),
    @integer.mul(
      @integer.from_uint(x_low),
      @integer.sub(@integer.from_uint(half), @integer.one()),
    ),
  )
  proof_assert @integer.le(
    @integer.mul(@integer.from_uint(x_low), @integer.from_uint(y_high)),
    @integer.mul(
      @integer.sub(@integer.from_uint(half), @integer.one()),
      @integer.sub(@integer.from_uint(half), @integer.one()),
    ),
  )
  let low_high = x_low * y_high % half
  let cross = (high_low + low_high) % half
  let product = add(low, cross * half)
  proof_assert @integer.eq(
    @integer.from_uint(x),
    @integer.add(
      @integer.mul(@integer.from_uint(x_high), @integer.from_uint(half)),
      @integer.from_uint(x_low),
    ),
  )
  proof_assert @integer.eq(
    @integer.from_uint(y),
    @integer.add(
      @integer.mul(@integer.from_uint(y_high), @integer.from_uint(half)),
      @integer.from_uint(y_low),
    ),
  )
  proof_assert @integer.eq(
    @integer.mul(@integer.from_uint(x), @integer.from_uint(y)),
    @integer.add(
      @integer.add(
        @integer.mul(
          @integer.add(
            @integer.mul(@integer.from_uint(x_high), @integer.from_uint(y_low)),
            @integer.mul(@integer.from_uint(x_low), @integer.from_uint(y_high)),
          ),
          @integer.from_uint(half),
        ),
        @integer.mul(@integer.from_uint(x_low), @integer.from_uint(y_low)),
      ),
      @integer.mul(
        @integer.mul(@integer.from_uint(x_high), @integer.from_uint(y_high)),
        @integer.mul(@integer.from_uint(half), @integer.from_uint(half)),
      ),
    ),
  )
  proof_assert @integer.eq(
    @integer.modulo(
      @integer.mul(@integer.from_uint(x), @integer.from_uint(y)),
      @integer.mul(@integer.from_uint(half), @integer.from_uint(half)),
    ),
    @integer.modulo(
      @integer.add(
        @integer.mul(
          @integer.add(
            @integer.mul(@integer.from_uint(x_high), @integer.from_uint(y_low)),
            @integer.mul(@integer.from_uint(x_low), @integer.from_uint(y_high)),
          ),
          @integer.from_uint(half),
        ),
        @integer.from_uint(low),
      ),
      @integer.mul(@integer.from_uint(half), @integer.from_uint(half)),
    ),
  )
  proof_assert @integer.eq(
    @integer.from_uint(cross),
    @integer.modulo(
      @integer.add(
        @integer.modulo(
          @integer.mul(@integer.from_uint(x_high), @integer.from_uint(y_low)),
          @integer.from_uint(half),
        ),
        @integer.modulo(
          @integer.mul(@integer.from_uint(x_low), @integer.from_uint(y_high)),
          @integer.from_uint(half),
        ),
      ),
      @integer.from_uint(half),
    ),
  )
  proof_assert @integer.eq(
    @integer.from_uint(cross),
    @integer.modulo(
      @integer.add(
        @integer.mul(@integer.from_uint(x_high), @integer.from_uint(y_low)),
        @integer.mul(@integer.from_uint(x_low), @integer.from_uint(y_high)),
      ),
      @integer.from_uint(half),
    ),
  )
  proof_assert @integer.eq(
    @integer.modulo(
      @integer.add(
        @integer.mul(
          @integer.add(
            @integer.mul(@integer.from_uint(x_high), @integer.from_uint(y_low)),
            @integer.mul(@integer.from_uint(x_low), @integer.from_uint(y_high)),
          ),
          @integer.from_uint(half),
        ),
        @integer.from_uint(low),
      ),
      @integer.mul(@integer.from_uint(half), @integer.from_uint(half)),
    ),
    @integer.modulo(
      @integer.add(
        @integer.mul(@integer.from_uint(cross), @integer.from_uint(half)),
        @integer.from_uint(low),
      ),
      @integer.mul(@integer.from_uint(half), @integer.from_uint(half)),
    ),
  )
  proof_assert @integer.eq(
    @integer.mul(@integer.from_uint(half), @integer.from_uint(half)),
    @integer.add(@integer.from_uint(0xffffffffU), @integer.from_uint(1U)),
  )
  proof_assert @integer.eq(
    @integer.from_uint(product),
    @integer.modulo(
      @integer.add(
        @integer.from_uint(low),
        @integer.mul(@integer.from_uint(cross), @integer.from_uint(half)),
      ),
      @integer.mul(@integer.from_uint(half), @integer.from_uint(half)),
    ),
  )
  proof_assert @integer.eq(
    @integer.from_uint(product),
    @integer.modulo(
      @integer.mul(@integer.from_uint(x), @integer.from_uint(y)),
      Bv32::modulus(),
    ),
  )
  product
}

///|
/// Wrapping multiplication, proved equal to bitvector multiplication.
pub fn mul(
  x : UInt32,
  y : UInt32,
) -> UInt32 where {
  proof_require: 0U <= x && x <= 0xffffffffU,
  proof_require: 0U <= y && y <= 0xffffffffU,
  proof_ensure: result => Bv32::eq(model(result), Bv32::mul(model(x), model(y))),
  proof_ensure: result => 0U <= result && result <= 0xffffffffU,
  proof_ensure: result => {
    @integer.eq(
      @integer.from_uint(result),
      @integer.modulo(
        @integer.mul(@integer.from_uint(x), @integer.from_uint(y)),
        @integer.add(@integer.from_uint(0xffffffffU), @integer.from_uint(1U)),
      ),
    )
  },
} {
  let product = mul_halves(x, y)
  proof_assert Bv32::in_range(@integer.from_uint(x))
  proof_assert Bv32::in_range(@integer.from_uint(y))
  proof_assert Bv32::in_range(@integer.from_uint(product))
  proof_assert @integer.eq(
    Bv32::modulus(),
    @integer.add(@integer.from_uint(0xffffffffU), @integer.from_uint(1U)),
  )
  proof_assert @integer.eq(
    @integer.from_uint(product),
    @integer.modulo(
      @integer.mul(@integer.from_uint(x), @integer.from_uint(y)),
      Bv32::modulus(),
    ),
  )
  proof_assert @integer.eq(Bv32::to_integer(model(x)), @integer.from_uint(x))
  proof_assert @integer.eq(Bv32::to_integer(model(y)), @integer.from_uint(y))
  proof_assert @integer.eq(
    Bv32::to_integer(Bv32::mul(model(x), model(y))),
    @integer.modulo(
      @integer.mul(@integer.from_uint(x), @integer.from_uint(y)),
      Bv32::modulus(),
    ),
  )
  proof_assert Bv32::in_range(Bv32::to_integer(Bv32::mul(model(x), model(y))))
  proof_assert Bv32::eq(
    Bv32::of_integer(Bv32::to_integer(Bv32::mul(model(x), model(y)))),
    Bv32::mul(model(x), model(y)),
  )
  product
}

///|
/// Unsigned division; the divisor must be nonzero, as for the native operator.
pub fn div(
  x : UInt32,
  y : UInt32,
) -> UInt32 where {
  proof_require: 0U <= x && x <= 0xffffffffU,
  proof_require: 0U < y && y <= 0xffffffffU,
  proof_ensure: result => {
    Bv32::eq(model(result), Bv32::udiv(model(x), model(y)))
  },
  proof_ensure: result => 0U <= result && result <= 0xffffffffU,
  proof_ensure: result => {
    @integer.eq(
      @integer.from_uint(result),
      @integer.div(@integer.from_uint(x), @integer.from_uint(y)),
    )
  },
} {
  let value = x / y
  proof_assert Bv32::in_range(@integer.from_uint(x))
  proof_assert Bv32::in_range(@integer.from_uint(y))
  proof_assert Bv32::in_range(@integer.from_uint(value))
  proof_assert @integer.eq(
    @integer.from_uint(value),
    @integer.div(@integer.from_uint(x), @integer.from_uint(y)),
  )
  proof_assert @integer.eq(Bv32::to_integer(model(x)), @integer.from_uint(x))
  proof_assert @integer.eq(Bv32::to_integer(model(y)), @integer.from_uint(y))
  proof_assert @integer.eq(
    Bv32::to_integer(Bv32::udiv(model(x), model(y))),
    @integer.div(@integer.from_uint(x), @integer.from_uint(y)),
  )
  proof_assert Bv32::in_range(Bv32::to_integer(Bv32::udiv(model(x), model(y))))
  proof_assert Bv32::eq(
    Bv32::of_integer(Bv32::to_integer(Bv32::udiv(model(x), model(y)))),
    Bv32::udiv(model(x), model(y)),
  )
  value
}

///|
/// Unsigned remainder; the divisor must be nonzero, as for the native operator.
pub fn rem(
  x : UInt32,
  y : UInt32,
) -> UInt32 where {
  proof_require: 0U <= x && x <= 0xffffffffU,
  proof_require: 0U < y && y <= 0xffffffffU,
  proof_ensure: result => {
    Bv32::eq(model(result), Bv32::urem(model(x), model(y)))
  },
  proof_ensure: result => 0U <= result && result <= 0xffffffffU,
  proof_ensure: result => {
    @integer.eq(
      @integer.from_uint(result),
      @integer.modulo(@integer.from_uint(x), @integer.from_uint(y)),
    )
  },
} {
  let value = x % y
  proof_assert @integer.eq(
    @integer.from_uint(value),
    @integer.trunc_mod(@integer.from_uint(x), @integer.from_uint(y)),
  )
  proof_assert @integer.eq(
    @integer.trunc_div(@integer.from_uint(x), @integer.from_uint(y)),
    @integer.div(@integer.from_uint(x), @integer.from_uint(y)),
  )
  proof_assert @integer.eq(
    @integer.from_uint(x),
    @integer.add(
      @integer.mul(
        @integer.from_uint(y),
        @integer.div(@integer.from_uint(x), @integer.from_uint(y)),
      ),
      @integer.from_uint(value),
    ),
  )
  proof_assert Bv32::in_range(@integer.from_uint(x))
  proof_assert Bv32::in_range(@integer.from_uint(y))
  proof_assert Bv32::in_range(@integer.from_uint(value))
  proof_assert @integer.eq(
    @integer.from_uint(value),
    @integer.modulo(@integer.from_uint(x), @integer.from_uint(y)),
  )
  proof_assert @integer.eq(Bv32::to_integer(model(x)), @integer.from_uint(x))
  proof_assert @integer.eq(Bv32::to_integer(model(y)), @integer.from_uint(y))
  proof_assert @integer.eq(
    Bv32::to_integer(Bv32::urem(model(x), model(y))),
    @integer.modulo(@integer.from_uint(x), @integer.from_uint(y)),
  )
  proof_assert Bv32::in_range(Bv32::to_integer(Bv32::urem(model(x), model(y))))
  proof_assert Bv32::eq(
    Bv32::of_integer(Bv32::to_integer(Bv32::urem(model(x), model(y)))),
    Bv32::urem(model(x), model(y)),
  )
  value
}
