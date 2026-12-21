///|
/// Wrapping addition with a proof over unbounded integers. Branches avoid
/// intermediate overflow even with Why3's checked machine-integer prelude.
pub fn add(
  x : UInt64,
  y : UInt64,
) -> UInt64 where {
  proof_require: 0UL <= x && x <= 0xffffffffffffffffUL,
  proof_require: 0UL <= y && y <= 0xffffffffffffffffUL,
  proof_ensure: result => Bv64::eq(model(result), Bv64::add(model(x), model(y))),
  proof_ensure: result => 0UL <= result && result <= 0xffffffffffffffffUL,
  proof_ensure: result => {
    @integer.eq(
      @integer.from_uint64(result),
      @integer.modulo(
        @integer.add(@integer.from_uint64(x), @integer.from_uint64(y)),
        @integer.add(
          @integer.from_uint64(0xffffffffffffffffUL),
          @integer.from_uint64(1UL),
        ),
      ),
    )
  },
} {
  let room = 0xffffffffffffffffUL - x
  if y > room {
    y - room - 1UL
  } else {
    x + y
  }
}

///|
/// Wrapping subtraction, with no underflow in intermediate operations.
pub fn sub(
  x : UInt64,
  y : UInt64,
) -> UInt64 where {
  proof_require: 0UL <= x && x <= 0xffffffffffffffffUL,
  proof_require: 0UL <= y && y <= 0xffffffffffffffffUL,
  proof_ensure: result => Bv64::eq(model(result), Bv64::sub(model(x), model(y))),
  proof_ensure: result => 0UL <= result && result <= 0xffffffffffffffffUL,
  proof_ensure: result => {
    @integer.eq(
      @integer.from_uint64(result),
      @integer.modulo(
        @integer.sub(@integer.from_uint64(x), @integer.from_uint64(y)),
        @integer.add(
          @integer.from_uint64(0xffffffffffffffffUL),
          @integer.from_uint64(1UL),
        ),
      ),
    )
  },
} {
  if x >= y {
    x - y
  } else {
    0xffffffffffffffffUL - (y - x - 1UL)
  }
}

///|
/// Unsigned comparison, proved equivalent to bitvector unsigned order.
pub fn less(
  x : UInt64,
  y : UInt64,
) -> Bool where {
  proof_require: 0UL <= x && x <= 0xffffffffffffffffUL,
  proof_require: 0UL <= y && y <= 0xffffffffffffffffUL,
  proof_ensure: result => result == Bv64::ult(model(x), model(y)),
} {
  x < y
}

///|
/// Multiplication modulo 2^64 by 32-bit halves, so that every intermediate
/// product fits even under the checked machine prelude.
fn mul_halves(
  x : UInt64,
  y : UInt64,
) -> UInt64 where {
  proof_require: 0UL <= x && x <= 0xffffffffffffffffUL,
  proof_require: 0UL <= y && y <= 0xffffffffffffffffUL,
  proof_ensure: result => 0UL <= result && result <= 0xffffffffffffffffUL,
  proof_ensure: result => {
    @integer.eq(
      @integer.from_uint64(result),
      @integer.modulo(
        @integer.mul(@integer.from_uint64(x), @integer.from_uint64(y)),
        @integer.add(
          @integer.from_uint64(0xffffffffffffffffUL),
          @integer.from_uint64(1UL),
        ),
      ),
    )
  },
} {
  let half = 0x100000000UL
  let x_high = x / half
  let x_low = x % half
  let y_high = y / half
  let y_low = y % half
  proof_assert @integer.lt(
    @integer.from_uint64(x_high),
    @integer.from_uint64(half),
  )
  proof_assert @integer.lt(
    @integer.from_uint64(x_low),
    @integer.from_uint64(half),
  )
  proof_assert @integer.lt(
    @integer.from_uint64(y_high),
    @integer.from_uint64(half),
  )
  proof_assert @integer.lt(
    @integer.from_uint64(y_low),
    @integer.from_uint64(half),
  )
  proof_assert @integer.le(
    @integer.mul(@integer.from_uint64(x_low), @integer.from_uint64(y_low)),
    @integer.mul(
      @integer.from_uint64(x_low),
      @integer.sub(@integer.from_uint64(half), @integer.one()),
    ),
  )
  proof_assert @integer.le(
    @integer.mul(@integer.from_uint64(x_low), @integer.from_uint64(y_low)),
    @integer.mul(
      @integer.sub(@integer.from_uint64(half), @integer.one()),
      @integer.sub(@integer.from_uint64(half), @integer.one()),
    ),
  )
  let low = x_low * y_low
  proof_assert @integer.le(
    @integer.mul(@integer.from_uint64(x_high), @integer.from_uint64(y_low)),
    @integer.mul(
      @integer.from_uint64(x_high),
      @integer.sub(@integer.from_uint64(half), @integer.one()),
    ),
  )
  proof_assert @integer.le(
    @integer.mul(@integer.from_uint64(x_high), @integer.from_uint64(y_low)),
    @integer.mul(
      @integer.sub(@integer.from_uint64(half), @integer.one()),
      @integer.sub(@integer.from_uint64(half), @integer.one()),
    ),
  )
  let high_low = x_high * y_low % half
  proof_assert @integer.le(
    @integer.mul(@integer.from_uint64(x_low), @integer.from_uint64(y_high)),
    @integer.mul(
      @integer.from_uint64(x_low),
      @integer.sub(@integer.from_uint64(half), @integer.one()),
    ),
  )
  proof_assert @integer.le(
    @integer.mul(@integer.from_uint64(x_low), @integer.from_uint64(y_high)),
    @integer.mul(
      @integer.sub(@integer.from_uint64(half), @integer.one()),
      @integer.sub(@integer.from_uint64(half), @integer.one()),
    ),
  )
  let low_high = x_low * y_high % half
  let cross = (high_low + low_high) % half
  let product = add(low, cross * half)
  proof_assert @integer.eq(
    @integer.from_uint64(x),
    @integer.add(
      @integer.mul(@integer.from_uint64(x_high), @integer.from_uint64(half)),
      @integer.from_uint64(x_low),
    ),
  )
  proof_assert @integer.eq(
    @integer.from_uint64(y),
    @integer.add(
      @integer.mul(@integer.from_uint64(y_high), @integer.from_uint64(half)),
      @integer.from_uint64(y_low),
    ),
  )
  proof_assert @integer.eq(
    @integer.mul(@integer.from_uint64(x), @integer.from_uint64(y)),
    @integer.add(
      @integer.add(
        @integer.mul(
          @integer.add(
            @integer.mul(
              @integer.from_uint64(x_high),
              @integer.from_uint64(y_low),
            ),
            @integer.mul(
              @integer.from_uint64(x_low),
              @integer.from_uint64(y_high),
            ),
          ),
          @integer.from_uint64(half),
        ),
        @integer.mul(@integer.from_uint64(x_low), @integer.from_uint64(y_low)),
      ),
      @integer.mul(
        @integer.mul(@integer.from_uint64(x_high), @integer.from_uint64(y_high)),
        @integer.mul(@integer.from_uint64(half), @integer.from_uint64(half)),
      ),
    ),
  )
  proof_assert @integer.eq(
    @integer.modulo(
      @integer.mul(@integer.from_uint64(x), @integer.from_uint64(y)),
      @integer.mul(@integer.from_uint64(half), @integer.from_uint64(half)),
    ),
    @integer.modulo(
      @integer.add(
        @integer.mul(
          @integer.add(
            @integer.mul(
              @integer.from_uint64(x_high),
              @integer.from_uint64(y_low),
            ),
            @integer.mul(
              @integer.from_uint64(x_low),
              @integer.from_uint64(y_high),
            ),
          ),
          @integer.from_uint64(half),
        ),
        @integer.from_uint64(low),
      ),
      @integer.mul(@integer.from_uint64(half), @integer.from_uint64(half)),
    ),
  )
  proof_assert @integer.eq(
    @integer.from_uint64(cross),
    @integer.modulo(
      @integer.add(
        @integer.modulo(
          @integer.mul(
            @integer.from_uint64(x_high),
            @integer.from_uint64(y_low),
          ),
          @integer.from_uint64(half),
        ),
        @integer.modulo(
          @integer.mul(
            @integer.from_uint64(x_low),
            @integer.from_uint64(y_high),
          ),
          @integer.from_uint64(half),
        ),
      ),
      @integer.from_uint64(half),
    ),
  )
  proof_assert @integer.eq(
    @integer.from_uint64(cross),
    @integer.modulo(
      @integer.add(
        @integer.mul(@integer.from_uint64(x_high), @integer.from_uint64(y_low)),
        @integer.mul(@integer.from_uint64(x_low), @integer.from_uint64(y_high)),
      ),
      @integer.from_uint64(half),
    ),
  )
  proof_assert @integer.eq(
    @integer.modulo(
      @integer.add(
        @integer.mul(
          @integer.add(
            @integer.mul(
              @integer.from_uint64(x_high),
              @integer.from_uint64(y_low),
            ),
            @integer.mul(
              @integer.from_uint64(x_low),
              @integer.from_uint64(y_high),
            ),
          ),
          @integer.from_uint64(half),
        ),
        @integer.from_uint64(low),
      ),
      @integer.mul(@integer.from_uint64(half), @integer.from_uint64(half)),
    ),
    @integer.modulo(
      @integer.add(
        @integer.mul(@integer.from_uint64(cross), @integer.from_uint64(half)),
        @integer.from_uint64(low),
      ),
      @integer.mul(@integer.from_uint64(half), @integer.from_uint64(half)),
    ),
  )
  proof_assert @integer.eq(
    @integer.mul(@integer.from_uint64(half), @integer.from_uint64(half)),
    @integer.add(
      @integer.from_uint64(0xffffffffffffffffUL),
      @integer.from_uint64(1UL),
    ),
  )
  proof_assert @integer.eq(
    @integer.from_uint64(product),
    @integer.modulo(
      @integer.add(
        @integer.from_uint64(low),
        @integer.mul(@integer.from_uint64(cross), @integer.from_uint64(half)),
      ),
      @integer.mul(@integer.from_uint64(half), @integer.from_uint64(half)),
    ),
  )
  proof_assert @integer.eq(
    @integer.from_uint64(product),
    @integer.modulo(
      @integer.mul(@integer.from_uint64(x), @integer.from_uint64(y)),
      Bv64::modulus(),
    ),
  )
  product
}

///|
/// Wrapping multiplication, proved equal to bitvector multiplication.
pub fn mul(
  x : UInt64,
  y : UInt64,
) -> UInt64 where {
  proof_require: 0UL <= x && x <= 0xffffffffffffffffUL,
  proof_require: 0UL <= y && y <= 0xffffffffffffffffUL,
  proof_ensure: result => Bv64::eq(model(result), Bv64::mul(model(x), model(y))),
  proof_ensure: result => 0UL <= result && result <= 0xffffffffffffffffUL,
  proof_ensure: result => {
    @integer.eq(
      @integer.from_uint64(result),
      @integer.modulo(
        @integer.mul(@integer.from_uint64(x), @integer.from_uint64(y)),
        @integer.add(
          @integer.from_uint64(0xffffffffffffffffUL),
          @integer.from_uint64(1UL),
        ),
      ),
    )
  },
} {
  let product = mul_halves(x, y)
  proof_assert Bv64::in_range(@integer.from_uint64(x))
  proof_assert Bv64::in_range(@integer.from_uint64(y))
  proof_assert Bv64::in_range(@integer.from_uint64(product))
  proof_assert @integer.eq(
    Bv64::modulus(),
    @integer.add(
      @integer.from_uint64(0xffffffffffffffffUL),
      @integer.from_uint64(1UL),
    ),
  )
  proof_assert @integer.eq(
    @integer.from_uint64(product),
    @integer.modulo(
      @integer.mul(@integer.from_uint64(x), @integer.from_uint64(y)),
      Bv64::modulus(),
    ),
  )
  proof_assert @integer.eq(Bv64::to_integer(model(x)), @integer.from_uint64(x))
  proof_assert @integer.eq(Bv64::to_integer(model(y)), @integer.from_uint64(y))
  proof_assert @integer.eq(
    Bv64::to_integer(Bv64::mul(model(x), model(y))),
    @integer.modulo(
      @integer.mul(@integer.from_uint64(x), @integer.from_uint64(y)),
      Bv64::modulus(),
    ),
  )
  proof_assert Bv64::in_range(Bv64::to_integer(Bv64::mul(model(x), model(y))))
  proof_assert Bv64::eq(
    Bv64::of_integer(Bv64::to_integer(Bv64::mul(model(x), model(y)))),
    Bv64::mul(model(x), model(y)),
  )
  product
}

///|
/// Unsigned division; the divisor must be nonzero, as for the native operator.
pub fn div(
  x : UInt64,
  y : UInt64,
) -> UInt64 where {
  proof_require: 0UL <= x && x <= 0xffffffffffffffffUL,
  proof_require: 0UL < y && y <= 0xffffffffffffffffUL,
  proof_ensure: result => {
    Bv64::eq(model(result), Bv64::udiv(model(x), model(y)))
  },
  proof_ensure: result => 0UL <= result && result <= 0xffffffffffffffffUL,
  proof_ensure: result => {
    @integer.eq(
      @integer.from_uint64(result),
      @integer.div(@integer.from_uint64(x), @integer.from_uint64(y)),
    )
  },
} {
  let value = x / y
  proof_assert Bv64::in_range(@integer.from_uint64(x))
  proof_assert Bv64::in_range(@integer.from_uint64(y))
  proof_assert Bv64::in_range(@integer.from_uint64(value))
  proof_assert @integer.eq(
    @integer.from_uint64(value),
    @integer.div(@integer.from_uint64(x), @integer.from_uint64(y)),
  )
  proof_assert @integer.eq(Bv64::to_integer(model(x)), @integer.from_uint64(x))
  proof_assert @integer.eq(Bv64::to_integer(model(y)), @integer.from_uint64(y))
  proof_assert @integer.eq(
    Bv64::to_integer(Bv64::udiv(model(x), model(y))),
    @integer.div(@integer.from_uint64(x), @integer.from_uint64(y)),
  )
  proof_assert Bv64::in_range(Bv64::to_integer(Bv64::udiv(model(x), model(y))))
  proof_assert Bv64::eq(
    Bv64::of_integer(Bv64::to_integer(Bv64::udiv(model(x), model(y)))),
    Bv64::udiv(model(x), model(y)),
  )
  value
}

///|
/// Unsigned remainder; the divisor must be nonzero, as for the native operator.
pub fn rem(
  x : UInt64,
  y : UInt64,
) -> UInt64 where {
  proof_require: 0UL <= x && x <= 0xffffffffffffffffUL,
  proof_require: 0UL < y && y <= 0xffffffffffffffffUL,
  proof_ensure: result => {
    Bv64::eq(model(result), Bv64::urem(model(x), model(y)))
  },
  proof_ensure: result => 0UL <= result && result <= 0xffffffffffffffffUL,
  proof_ensure: result => {
    @integer.eq(
      @integer.from_uint64(result),
      @integer.modulo(@integer.from_uint64(x), @integer.from_uint64(y)),
    )
  },
} {
  let value = x % y
  proof_assert @integer.eq(
    @integer.from_uint64(value),
    @integer.trunc_mod(@integer.from_uint64(x), @integer.from_uint64(y)),
  )
  proof_assert @integer.eq(
    @integer.trunc_div(@integer.from_uint64(x), @integer.from_uint64(y)),
    @integer.div(@integer.from_uint64(x), @integer.from_uint64(y)),
  )
  proof_assert @integer.eq(
    @integer.from_uint64(x),
    @integer.add(
      @integer.mul(
        @integer.from_uint64(y),
        @integer.div(@integer.from_uint64(x), @integer.from_uint64(y)),
      ),
      @integer.from_uint64(value),
    ),
  )
  proof_assert Bv64::in_range(@integer.from_uint64(x))
  proof_assert Bv64::in_range(@integer.from_uint64(y))
  proof_assert Bv64::in_range(@integer.from_uint64(value))
  proof_assert @integer.eq(
    @integer.from_uint64(value),
    @integer.modulo(@integer.from_uint64(x), @integer.from_uint64(y)),
  )
  proof_assert @integer.eq(Bv64::to_integer(model(x)), @integer.from_uint64(x))
  proof_assert @integer.eq(Bv64::to_integer(model(y)), @integer.from_uint64(y))
  proof_assert @integer.eq(
    Bv64::to_integer(Bv64::urem(model(x), model(y))),
    @integer.modulo(@integer.from_uint64(x), @integer.from_uint64(y)),
  )
  proof_assert Bv64::in_range(Bv64::to_integer(Bv64::urem(model(x), model(y))))
  proof_assert Bv64::eq(
    Bv64::of_integer(Bv64::to_integer(Bv64::urem(model(x), model(y)))),
    Bv64::urem(model(x), model(y)),
  )
  value
}
