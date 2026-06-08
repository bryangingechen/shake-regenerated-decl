module

public import ShakeRegeneratedDecl.Attr -- shake: keep

/-! `Gen` applies `@[relatedDecl] foo`, generating `foo_apply` as a constant in its own
`.olean`. Plays the role of `Mathlib.CategoryTheory.ConcreteCategory.Elementwise`. -/

@[expose] public section

attribute [relatedDecl] foo
