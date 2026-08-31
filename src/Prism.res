type t<'focus, 'source> = {
  up: 'source => option<'focus>,
  down: 'focus => 'source,
}

let set = (prism: t<'focus, 'source>, value: 'focus): 'source => prism.down(value)

let view = (prism: t<'focus, 'source>, source: 'source): option<'focus> => prism.up(source)

let over = (prism: t<'focus, 'source>, update: 'focus => 'focus, source: 'source): 'source =>
  switch prism.up(source) {
  | Some(value) => prism.down(update(value))
  | None => source
  }

let compose = (outer: t<'middle, 'source>, inner: t<'focus, 'middle>): t<'focus, 'source> => {
  up: source =>
    switch outer.up(source) {
    | Some(value) => inner.up(value)
    | None => None
    },
  down: value => outer.down(inner.down(value)),
}

module Option = {
  let some: t<'value, option<'value>> = {
    up: value => value,
    down: value => Some(value),
  }
}

module Result = {
  let ok: t<'value, result<'value, 'error>> = {
    up: result =>
      switch result {
      | Ok(value) => Some(value)
      | Error(_) => None
      },
    down: value => Ok(value),
  }

  let error: t<'error, result<'value, 'error>> = {
    up: result =>
      switch result {
      | Error(error) => Some(error)
      | Ok(_) => None
      },
    down: error => Error(error),
  }
}
