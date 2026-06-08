module

public import Lean -- shake: keep

/-!
`@[relatedDecl]`, applied to a declaration `d`, generates a sibling declaration `d_apply`.
It is a minimal model of `Mathlib.Util.AddRelatedDecl.addRelatedDecl`, the helper behind the
mathlib attributes `@[elementwise]` and `@[reassoc]`.

The property that matters: the generated `_apply` declaration is a real constant baked into
the `.olean` of *whichever module applies the attribute*. So if two unrelated modules both
apply `@[relatedDecl] foo`, each ends up with its own copy of `foo_apply`.

This file also defines the source declaration `foo`.
-/

@[expose] public section

/-- Source declaration the attribute is applied to (stands in for a mathlib lemma). -/
theorem foo : True := trivial

end

open Lean Elab

public meta section

initialize registerBuiltinAttribute {
  name := `relatedDecl
  descr := "test attribute modeling @[elementwise]/@[reassoc]: generates `<decl>_apply`"
  applicationTime := .afterCompilation
  add := fun src ref _kind => do
    let tgt := src.appendAfter "_apply"
    -- `addRelatedDecl` step that panics if `tgt` is already an *imported* constant
    -- (`Lean/EnvExtension.lean:159`, via `Mathlib/Util/AddRelatedDecl.lean:67`).
    Lean.Elab.addDeclarationRangesFromSyntax tgt ref ref
    addDecl <| .thmDecl {
      name := tgt, levelParams := [], type := .const ``True [], value := .const ``True.intro []
    }
}
