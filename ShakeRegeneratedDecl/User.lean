module

public import ShakeRegeneratedDecl.Attr -- shake: keep

/-!
`User` independently applies `@[relatedDecl] foo`, generating its **own** copy of `foo_apply`,
and then references `foo_apply`. It does **not** import `Gen`, and it builds fine: the
reference is satisfied by the copy `User` generates itself.

Yet `lake shake` suggests adding `import ShakeRegeneratedDecl.Gen` here, "because `useFooApply`
refers to `foo_apply`" — a name `User` generates itself. Applying that suggestion makes `User`
import a `foo_apply` it then tries to regenerate, which fails the build.

Plays the role of `Mathlib.CategoryTheory.Limits.Types.Limits` on master, where the deprecated
alias `Limit.w_apply` references the generated `limit.w_apply`.
-/

@[expose] public section

-- `User`'s own copy of `foo_apply`.
attribute [relatedDecl] foo

-- References `foo_apply`; satisfied locally, needs no import of `Gen`.
theorem useFooApply : True := foo_apply
