open Pancake

@val external test: (string, unit => unit) => unit = "test"

@pancake
type address = {
  street: string,
  number: int,
}

@pancake
type person = {
  name: string,
  address: address,
}

@pancake
type account = {
  person: option<person>,
}

module Wrapped = {
  @pancake
  type t = {value: int}
}

let personArbitrary = FastCheck.Fc.tuple3(
  FastCheck.Fc.string(),
  FastCheck.Fc.string(),
  FastCheck.Fc.integer({"min": -100000, "max": 100000}),
)->FastCheck.Fc.map(((name, street, number)) => {
  name,
  address: {street, number},
})

let integerArbitrary = FastCheck.Fc.integer({"min": -100000, "max": 100000})

let equalAddress = (left, right) => left.street === right.street && left.number === right.number

let equalPerson = (left, right) =>
  left.name === right.name && equalAddress(left.address, right.address)

let numberLens = Lens.id->personAddressLens->addressNumberLens

let fallbackPerson = {
  name: "Unknown",
  address: {street: "Unknown", number: 0},
}

test("identity lens preserves every value", () =>
  FastCheck.fcAssert(
    FastCheck.fcProperty(personArbitrary, person =>
      equalPerson(Lens.view(Lens.id, person), person) &&
      equalPerson(Lens.set(Lens.id, person, person), person)
    ),
  )
)

test("generated lenses obey get-put", () =>
  FastCheck.fcAssert(
    FastCheck.fcProperty(personArbitrary, person =>
      equalPerson(Lens.set(numberLens, Lens.view(numberLens, person), person), person)
    ),
  )
)

test("generated lenses obey put-get", () => {
  let input = FastCheck.Fc.tuple2(personArbitrary, integerArbitrary)

  FastCheck.fcAssert(
    FastCheck.fcProperty(input, ((person, number)) =>
      Lens.view(numberLens, Lens.set(numberLens, number, person)) === number
    ),
  )
})

test("generated lenses obey put-put", () => {
  let input = FastCheck.Fc.tuple3(personArbitrary, integerArbitrary, integerArbitrary)

  FastCheck.fcAssert(
    FastCheck.fcProperty(input, ((person, first, second)) => {
      let setTwice = Lens.set(numberLens, second, Lens.set(numberLens, first, person))
      let setOnce = Lens.set(numberLens, second, person)

      equalPerson(setTwice, setOnce)
    }),
  )
})

test("piped field composition matches direct composition", () => {
  let directLens = Lens.compose(personAddressLens(Lens.id), addressNumberLens(Lens.id))

  FastCheck.fcAssert(
    FastCheck.fcProperty(personArbitrary, person =>
      Lens.view(numberLens, person) === Lens.view(directLens, person)
    ),
  )
})

test("field composition builds a dotted path", () =>
  FastCheck.fcAssert(
    FastCheck.fcProperty(FastCheck.Fc.constant(numberLens.path), path =>
      switch path {
      | Some(path) => path === "address.number"
      | None => false
      }
    ),
  )
)

test("single-field records in nested modules obey put-get", () => {
  let input = FastCheck.Fc.tuple2(integerArbitrary, integerArbitrary)
  let lens = Lens.id->Wrapped.tValueLens

  FastCheck.fcAssert(
    FastCheck.fcProperty(input, ((initial, replacement)) =>
      Lens.view(lens, Lens.set(lens, replacement, {Wrapped.value: initial})) === replacement
    ),
  )
})

test("option composition obeys put-get", () => {
  let accountArbitrary = FastCheck.Fc.oneof([
    FastCheck.Fc.constant({person: None}),
    personArbitrary->FastCheck.Fc.map(person => {person: Some(person)}),
  ])
  let input = FastCheck.Fc.tuple2(accountArbitrary, integerArbitrary)
  let lens =
    Lens.id
    ->accountPersonLens
    ->Lens.Option.orElse(fallbackPerson)
    ->personAddressLens
    ->addressNumberLens

  FastCheck.fcAssert(
    FastCheck.fcProperty(input, ((account, number)) =>
      Lens.view(lens, Lens.set(lens, number, account)) === number
    ),
  )
})

test("result composition obeys put-get", () => {
  let resultArbitrary = FastCheck.Fc.oneof([
    integerArbitrary->FastCheck.Fc.map(value => Ok(value)),
    FastCheck.Fc.string()->FastCheck.Fc.map(error => Error(error)),
  ])
  let input = FastCheck.Fc.tuple2(resultArbitrary, integerArbitrary)

  FastCheck.fcAssert(
    FastCheck.fcProperty(input, ((result, number)) => {
      let lens = Lens.id->Lens.Result.orElse(0)
      Lens.view(lens, Lens.set(lens, number, result)) === number
    }),
  )
})

test("array index lenses obey get-put and put-get", () => {
  let arrays = FastCheck.Fc.arrayWithConstraints(
    integerArbitrary,
    {"minLength": 1, "maxLength": 100},
  )
  let indexes = FastCheck.Fc.integer({"min": 0, "max": 100000})
  let input = FastCheck.Fc.tuple3(arrays, indexes, integerArbitrary)

  FastCheck.fcAssert(
    FastCheck.fcProperty(input, ((values, generatedIndex, replacement)) => {
      let index = mod(generatedIndex, values->Belt.Array.length)
      let lens = Lens.id->Lens.Array.atOrExn(index)
      let unchanged = Lens.set(lens, Lens.view(lens, values), values)
      let updated = Lens.set(lens, replacement, values)

      values->Belt.Array.eq(unchanged, (left, right) => left === right) &&
        Lens.view(lens, updated) === replacement
    }),
  )
})

test("list index lenses obey get-put and put-get", () => {
  let arrays = FastCheck.Fc.arrayWithConstraints(
    integerArbitrary,
    {"minLength": 1, "maxLength": 100},
  )
  let indexes = FastCheck.Fc.integer({"min": 0, "max": 100000})
  let input = FastCheck.Fc.tuple3(arrays, indexes, integerArbitrary)

  FastCheck.fcAssert(
    FastCheck.fcProperty(input, ((array, generatedIndex, replacement)) => {
      let values = array->Belt.List.fromArray
      let index = mod(generatedIndex, array->Belt.Array.length)
      let lens = Lens.id->Lens.List.atOrExn(index)
      let unchanged = Lens.set(lens, Lens.view(lens, values), values)
      let updated = Lens.set(lens, replacement, values)

      values
      ->Belt.List.toArray
      ->Belt.Array.eq(unchanged->Belt.List.toArray, (left, right) => left === right) &&
        Lens.view(lens, updated) === replacement
    }),
  )
})
