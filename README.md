# `lake shake` suggests an import that breaks the build

Minimal reproduction (no Mathlib, 4 small files) of a `lake shake` bug:
**shake adds an `import` for a constant that the importing module generates itself**, and
applying that suggestion breaks the build.

This was hit in practice by Mathlib's `shake --fix` workflow: it added
`import Mathlib.CategoryTheory.ConcreteCategory.Elementwise` to
`Mathlib/CategoryTheory/Limits/Types/{Limits,Colimits}.lean`, which then failed to build
with a panic (`Lean exited with code 134`).

Toolchain: `leanprover/lean4:v4.31.0-rc1` (see `lean-toolchain`).

## Reproduce

```sh
lake build          # succeeds: this is the "master" state
lake shake          # ⛔ suggests:  ShakeRegeneratedDecl/User.lean: add #[import ShakeRegeneratedDecl.Gen]
lake shake --fix    # applies that suggestion
lake build          # ⛔ now fails (see below)
```

The failing build prints:

```
PANIC at Lean.MapDeclarationExtension.insert Lean.EnvExtension:159:4:
cannot insert `foo_apply` into `Lean.declRangeExt`, it is not defined in the current
module but in `ShakeRegeneratedDecl.Gen`
error: Lean exited with code 134
```

(To restore: change `import ShakeRegeneratedDecl.Gen` in `User.lean` back to nothing, i.e.
`git checkout` / remove that line.)

## Files

| file | role | mathlib analog |
|---|---|---|
| `ShakeRegeneratedDecl/Attr.lean` | defines `@[relatedDecl]` (which generates `<d>_apply`) and a source decl `foo` | `@[elementwise]` (`Mathlib/Util/AddRelatedDecl.lean`) |
| `ShakeRegeneratedDecl/Gen.lean` | `attribute [relatedDecl] foo` ⇒ generates **its own** `foo_apply` | `…ConcreteCategory.Elementwise` |
| `ShakeRegeneratedDecl/User.lean` | `attribute [relatedDecl] foo` ⇒ generates **its own** `foo_apply`; also `useFooApply` references `foo_apply` | `…Limits.Types.Limits` |
| `ShakeRegeneratedDecl.lean` | imports `Gen` and `User` | `Mathlib` (root) |

`@[relatedDecl]` models `@[elementwise]`/`@[reassoc]`: applied to `d`, it creates a real
constant `d_apply` baked into the `.olean` of *whichever module applies it*. So `Gen` and
`User` each contain their own `foo_apply`. `User` builds fine without importing `Gen`: its
reference to `foo_apply` is satisfied by the copy it generates itself.

## The actual bug (not the panic)

The panic is only the *symptom*. The bug is that **`lake shake` suggests the import at all**:

```
ShakeRegeneratedDecl/User.lean:
  add #[import ShakeRegeneratedDecl.Gen]
    because `useFooApply` refers to `foo_apply`
```

`User` does not need `Gen`: it generates its own `foo_apply`. The import is unnecessary, and
harmful, because re-importing `foo_apply` and then regenerating it is a conflict. A more
robust `@[elementwise]` would turn the panic into a graceful "already declared" error — but
the shake suggestion would still be wrong and the build would still fail. So the panic is
incidental; the bug to fix is the suggestion.

## Root cause in shake, and a fix

`Lake/CLI/Shake.lean` loads all modules into one environment. `foo_apply` exists in **both**
`Gen` and `User`, but `getModuleIdxFor? foo_apply` resolves to a single module (`Gen` here).
When analyzing `User`, shake sees `useFooApply` reference `foo_apply`, resolves it to `Gen`
(`calcNeeds` / `getDepConstName?`), and — not realizing `User` defines `foo_apply` itself —
records a dependency on `Gen` and suggests importing it.

shake's existing escape hatches don't cover this:
* `reservedNames` (`Shake.lean:176`, via `isReservedName`) only covers Lean's *built-in*
  reserved names (equation lemmas, etc.), not attribute-generated names.
* `recordIndirectModUse` (`Lean/Elab/Declaration.lean:340`) records the *source* decl an
  attribute is applied to (`foo`), not the generated *target* (`foo_apply`).

**Suggested fix:** when a referenced constant `c` resolves to module `j ≠ i`, do not record a
dependency on `j` if `c` is also defined in module `i` itself (it is locally
generated/regenerated, so no import is needed). Equivalently, restore the heuristic the
Batteries `Shake/Main.lean` had and the Lake rewrite dropped: *"If a constant is found in
multiple modules, assume it is an auto-generated definition created on demand … safe to
ignore."*

## The secondary (panic) issue

Independently, generating a declaration whose name already exists in an *imported* module
hard-panics rather than erroring gracefully. `addRelatedDecl`
(`Mathlib/Util/AddRelatedDecl.lean:67`) calls `addDeclarationRangesFromSyntax tgt …`
*before* the `addDecl` that would report a clean "already declared" error. That call reaches
`Lean.addDeclarationRanges` → `MapDeclarationExtension.insert`, which `panic!`s
(`Lean/EnvExtension.lean:156-159`) for any name in an imported module. Worth hardening (in
Mathlib, or by making the insert a catchable error in core), but it does not fix the build —
the import shake added is genuinely wrong.
