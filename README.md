# rescript-pancake

`rescript-pancake` is a small, composable lens library for ReScript. It is named after
Canon's compact 40mm pancake lens: a lens that is easy to keep with you.

## Why lenses?

A lens describes how to read and immutably update one focused value inside a
larger value:

```rescript
type t<'whole, 'focus> = {
  path: option<string>,
  get: 'whole => 'focus,
  set: ('focus, 'whole) => 'whole,
}
```

Writing one of these records for every field is repetitive. Add `@pancake` to a
record and the PPX generates pipe-friendly field composition functions instead.

## Setup

Add the package to `package.json`, then list it as a ReScript dependency and
enable its PPX in `rescript.json`:

```json
{
  "dependencies": ["rescript-pancake"],
  "ppx-flags": ["rescript-pancake/ppx"]
}
```

This repository builds the PPX with OCaml 4.14 because ReScript 12's PPX
compatibility layer uses that AST. To set up a development checkout:

```sh
opam switch create . 4.14.2 -y --deps-only
bun install
bun run test
```

## Generated field composition

Given these records:

```rescript
open Pancake

@pancake
type address = {
  country: string,
}

@pancake
type person = {
  name: string,
  address: address,
}
```

the PPX generates `addressCountryLens`, `personNameLens`, and
`personAddressLens`. Each generated value is a function that composes its field
lens with a parent lens. Start a path at `Lens.id` and pipe through the fields:

```rescript
let countryLens = Lens.id->personAddressLens->addressCountryLens

let person = {
  name: "Roland",
  address: {country: "Netherlands"},
}

let country = Lens.view(countryLens, person)
// "Netherlands"

let moved = Lens.set(countryLens, "Switzerland", person)
// {name: "Roland", address: {country: "Switzerland"}}
```

Conceptually, a generated field function looks like this:

```rescript
let personAddressLens = parent =>
  Lens.compose(parent, {
    path: Some("address"),
    get: person => person.address,
    set: (address, person) => {...person, address},
  })
```

There are no custom infix operators. Composition uses ReScript's built-in pipe
syntax or `Lens.compose` directly.

## Optional and fallible values

The helper lenses use the same parent-first convention, so they fit directly in
a pipeline:

```rescript
@pancake
type account = {
  person: option<person>,
}

let fallbackPerson = {
  name: "Unknown",
  address: {country: "Unknown"},
}

let countryLens =
  Lens.id
  ->accountPersonLens
  ->Lens.Option.orElse(fallbackPerson)
  ->personAddressLens
  ->addressCountryLens

let updated = Lens.set(countryLens, "Switzerland", {person: None})
// The missing person is created from fallbackPerson and then updated.
```

Available helpers include:

- `Lens.Option.orElse` and `Lens.Option.orExn`
- `Lens.Result.orElse` and `Lens.Result.orExn`
- `Lens.Array.atOrElse`, `atOrExn`, `find`, and `findByLens`
- `Lens.List.atOrElse`, `atOrExn`, `find`, and `findByLens`

Negative array and list indexes count from the end. Out-of-bounds setters leave
the original collection unchanged.

## Paths

Compositions made only from generated record fields retain a dotted path:

```rescript
let path = (Lens.id->personAddressLens->addressCountryLens).path
// Some("address.country")
```

Helpers whose traversal cannot be represented as a stable record path set the
path to `None`.

## Development

```sh
bun run build       # Build the native PPX, library, and test package
bun run test        # Build and run the property-based tests
bun run format      # Format ReScript sources
bun run format:check
```

The tests use `fast-check` to verify the identity, get-put, put-get, and put-put
lens laws, including generated and nested compositions.
