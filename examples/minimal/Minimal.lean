/-! Minimal Lean target exercised by the action's self-test workflow.

This file imports nothing and proves a trivial fact, so the CI run
exercises the elan install + Lake cache path without burning time on
Mathlib. The action's Mathlib codepath is covered by downstream
consumers (e.g. `aeneas-ci`'s sibling example with Mathlib). -/

theorem succ_pos (n : Nat) : 0 < n.succ := Nat.succ_pos n
