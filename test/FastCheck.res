type arbitrary<'value>
type property

module Fc = {
  @module("fast-check")
  external assert_: property => unit = "assert"

  @module("fast-check")
  external property: (arbitrary<'value>, 'value => bool) => property = "property"

  @module("fast-check")
  external constant: 'value => arbitrary<'value> = "constant"

  @module("fast-check") @variadic
  external constantFrom: array<'value> => arbitrary<'value> = "constantFrom"

  @module("fast-check") @variadic
  external oneof: array<arbitrary<'value>> => arbitrary<'value> = "oneof"

  @module("fast-check")
  external tuple2: (arbitrary<'first>, arbitrary<'second>) => arbitrary<('first, 'second)> = "tuple"

  @module("fast-check")
  external tuple3: (
    arbitrary<'first>,
    arbitrary<'second>,
    arbitrary<'third>,
  ) => arbitrary<('first, 'second, 'third)> = "tuple"

  @send
  external map: (arbitrary<'value>, 'value => 'mapped) => arbitrary<'mapped> = "map"

  @send
  external chain: (arbitrary<'value>, 'value => arbitrary<'mapped>) => arbitrary<'mapped> = "chain"

  @send
  external filter: (arbitrary<'value>, 'value => bool) => arbitrary<'value> = "filter"

  @module("fast-check")
  external integer: {"min": int, "max": int} => arbitrary<int> = "integer"

  @module("fast-check")
  external nat: int => arbitrary<int> = "nat"

  @module("fast-check")
  external boolean: unit => arbitrary<bool> = "boolean"

  @module("fast-check")
  external string: unit => arbitrary<string> = "string"

  @module("fast-check")
  external array: arbitrary<'value> => arbitrary<array<'value>> = "array"

  @module("fast-check")
  external arrayWithConstraints: (
    arbitrary<'value>,
    {"minLength": int, "maxLength": int},
  ) => arbitrary<array<'value>> = "array"
}

let fcAssert = Fc.assert_
let fcProperty = Fc.property
