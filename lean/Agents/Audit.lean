/-! Replay needs captured state. A trace of steps alone does not reproduce an answer.

An answer depends on the prompt and on the state it read (data version, model version). If the
trace leaves that state out and the answer depends on it, no replay function can rebuild the
answer from the trace. With the state captured, replay is the same computation. -/
namespace Agents

/-- If two states give two answers to one prompt, no function of the prompt alone replays both. -/
theorem no_replay_without_state {P S A : Type} (answer : P → S → A) (p : P) (s s' : S)
    (h : answer p s ≠ answer p s') : ¬ ∃ replay : P → A, ∀ x, replay p = answer p x := by
  rintro ⟨replay, hr⟩
  exact h ((hr s).symm.trans (hr s'))

/-- With the state in the trace, replay reproduces every answer. -/
theorem replay_with_state {P S A : Type} (answer : P → S → A) :
    ∃ replay : P × S → A, ∀ p s, replay (p, s) = answer p s :=
  ⟨fun t => answer t.1 t.2, fun _ _ => rfl⟩

end Agents
