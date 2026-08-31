type t<'whole, 'focus> = {
  path: option<string>,
  get: 'whole => 'focus,
  set: ('focus, 'whole) => 'whole,
}

let view = (lens: t<'whole, 'focus>, state: 'whole): 'focus => lens.get(state)

let set = (lens: t<'whole, 'focus>, value: 'focus, state: 'whole): 'whole => lens.set(value, state)

let over = (lens: t<'whole, 'focus>, update: 'focus => 'focus, state: 'whole): 'whole =>
  lens.set(update(lens.get(state)), state)

let effect = (lens: t<'whole, 'focus>, run: 'focus => unit, state: 'whole): unit =>
  run(lens.get(state))

let id: t<'value, 'value> = {
  path: Some(""),
  get: value => value,
  set: (value, _state) => value,
}

let combinePath = (outerPath, innerPath) =>
  switch (outerPath, innerPath) {
  | (Some(""), path) => path
  | (path, Some("")) => path
  | (Some(outerPath), Some(innerPath)) => Some(outerPath ++ "." ++ innerPath)
  | (None, Some(_)) => None
  | (Some(_), None) => None
  | (None, None) => None
  }

let compose = (outer: t<'whole, 'outer>, inner: t<'outer, 'inner>): t<'whole, 'inner> => {
  path: combinePath(outer.path, inner.path),
  get: state => inner.get(outer.get(state)),
  set: (value, state) => outer.set(inner.set(value, outer.get(state)), state),
}

module Option = {
  let orElse = (outer: t<'whole, option<'value>>, fallback: 'value): t<'whole, 'value> =>
    compose(
      outer,
      {
        path: None,
        get: value => value->Belt.Option.getWithDefault(fallback),
        set: (value, _state) => Some(value),
      },
    )

  let orExn = (outer: t<'whole, option<'value>>): t<'whole, 'value> =>
    compose(
      outer,
      {
        path: None,
        get: Belt.Option.getExn,
        set: (value, _state) => Some(value),
      },
    )
}

module Result = {
  let orElse = (outer: t<'whole, result<'value, 'error>>, fallback: 'value): t<'whole, 'value> =>
    compose(
      outer,
      {
        path: None,
        get: value => value->Belt.Result.getWithDefault(fallback),
        set: (value, _state) => Ok(value),
      },
    )

  let orExn = (outer: t<'whole, result<'value, 'error>>): t<'whole, 'value> =>
    compose(
      outer,
      {
        path: None,
        get: Belt.Result.getExn,
        set: (value, _state) => Ok(value),
      },
    )
}

module Array = {
  let normalizedIndex = (values: array<'value>, index) =>
    index < 0 ? values->Belt.Array.length + index : index

  let updateAtIndex = (values: array<'value>, index, value): array<'value> => {
    let index = normalizedIndex(values, index)

    if index < 0 || index >= values->Belt.Array.length {
      values
    } else {
      values->Belt.Array.mapWithIndex((currentIndex, currentValue) =>
        currentIndex == index ? value : currentValue
      )
    }
  }

  let atOrElse = (outer: t<'whole, array<'value>>, index, fallback: 'value): t<'whole, 'value> =>
    compose(
      outer,
      {
        path: None,
        get: values =>
          values
          ->Belt.Array.get(normalizedIndex(values, index))
          ->Belt.Option.getWithDefault(fallback),
        set: (value, values) => updateAtIndex(values, index, value),
      },
    )

  let atOrExn = (outer: t<'whole, array<'value>>, index): t<'whole, 'value> =>
    compose(
      outer,
      {
        path: Some("[" ++ index->Int.toString ++ "]"),
        get: values => values->Belt.Array.getExn(normalizedIndex(values, index)),
        set: (value, values) => updateAtIndex(values, index, value),
      },
    )

  let find = (outer: t<'whole, array<'value>>, expected: 'value) =>
    compose(
      outer,
      {
        path: None,
        get: values => values->Belt.Array.getBy(value => value === expected),
        set: (replacement, values) =>
          switch replacement {
          | Some(replacement) =>
            values->Belt.Array.map(value => value === expected ? replacement : value)
          | None => values
          },
      },
    )

  let findByLens = (outer: t<'whole, array<'value>>, expected: 'field, fieldLens) => {
    let fieldLens = fieldLens(id)

    compose(
      outer,
      {
        path: None,
        get: values => values->Belt.Array.getBy(value => view(fieldLens, value) === expected),
        set: (replacement, values) =>
          switch replacement {
          | Some(replacement) =>
            values->Belt.Array.map(value =>
              view(fieldLens, value) === expected ? replacement : value
            )
          | None => values
          },
      },
    )
  }
}

module List = {
  let normalizedIndex = (values: list<'value>, index) =>
    index < 0 ? values->Belt.List.length + index : index

  let updateAtIndex = (values: list<'value>, index, value): list<'value> => {
    let index = normalizedIndex(values, index)

    if index < 0 || index >= values->Belt.List.length {
      values
    } else {
      values->Belt.List.mapWithIndex((currentIndex, currentValue) =>
        currentIndex == index ? value : currentValue
      )
    }
  }

  let atOrElse = (outer: t<'whole, list<'value>>, index, fallback: 'value): t<'whole, 'value> =>
    compose(
      outer,
      {
        path: None,
        get: values =>
          values
          ->Belt.List.get(normalizedIndex(values, index))
          ->Belt.Option.getWithDefault(fallback),
        set: (value, values) => updateAtIndex(values, index, value),
      },
    )

  let atOrExn = (outer: t<'whole, list<'value>>, index): t<'whole, 'value> =>
    compose(
      outer,
      {
        path: None,
        get: values => values->Belt.List.getExn(normalizedIndex(values, index)),
        set: (value, values) => updateAtIndex(values, index, value),
      },
    )

  let find = (outer: t<'whole, list<'value>>, expected: 'value) =>
    compose(
      outer,
      {
        path: None,
        get: values => values->Belt.List.getBy(value => value === expected),
        set: (replacement, values) =>
          switch replacement {
          | Some(replacement) =>
            values->Belt.List.map(value => value === expected ? replacement : value)
          | None => values
          },
      },
    )

  let findByLens = (outer: t<'whole, list<'value>>, expected: 'field, fieldLens) => {
    let fieldLens = fieldLens(id)

    compose(
      outer,
      {
        path: None,
        get: values => values->Belt.List.getBy(value => view(fieldLens, value) === expected),
        set: (replacement, values) =>
          switch replacement {
          | Some(replacement) =>
            values->Belt.List.map(value =>
              view(fieldLens, value) === expected ? replacement : value
            )
          | None => values
          },
      },
    )
  }
}
