module

public import ShakeRegeneratedDecl.Gen -- shake: keep
public import ShakeRegeneratedDecl.User -- shake: keep

/-! Root module (the `Mathlib` analog): imports both `Gen` and `User` so a single
environment contains two copies of `foo_apply` — the situation `lake shake` mis-analyzes.
This builds fine; importing two modules that each define `foo_apply` is allowed. -/
