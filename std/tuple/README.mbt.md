# graft-lang/std/tuple

Positional tuples, `#(...)` named tuples, struct projection, and compile-time type equality for [Graft](https://github.com/graft-lang/graft).

## Example

```gmbt
#derive(Eq, Debug)
pub(all) struct User {
  id : Int
  name : String
  age : Int
}

let row : @tuple.FromStruct[User] = @tuple.from_struct({ id: 1, name: "ada", age: 30 })
let names = @tuple.struct_field_names[User]() // ["id", "name", "age"]
let picked = @tuple.pick[@tuple.FromStruct[User], ("name", "id")](row)
let user : User = @tuple.to_struct(row)

let same = @tuple.const_bool[@tuple.TypeEq[Int, Int]]() // true
let joined = @tuple.concat((1, "a"), (true, 2.5))
let canon = @tuple.canonical(#(z = 3, a = "hi", m = true))
```

## What's included

- Struct projection: convert between structs and named tuples (`FromStruct`, `from_struct`, `to_struct`, `struct_field_names`).
- Positional operations: `concat`, `map`, `head`, `tail`, `at`, `take`, `drop_n`, `split_at`, `reverse`, `zip`, `unzip`.
- Row operations: `has_key`, `pick`, `drop`, `rename`, `merge`, `align`, `canonical`, `field_names`.
- Type-level utilities: `TypeEq[A, B]` and compiler intrinsics.
