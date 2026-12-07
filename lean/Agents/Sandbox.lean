/-! The sandbox limits reach. It does not decide which actions are safe.

A sandbox policy says which endpoints the agent can reach. An unintended edit to an allowed
endpoint (the GIS service the agent needs) passes the sandbox. An approval gate in the tool or
service, outside the model, is what blocks a risky action without approval. -/
namespace Agents

/-- An action the model proposes: the endpoint it calls, and whether it is risky (an edit). -/
structure Act where
  endpoint : String
  risky : Bool

/-- What the sandbox alone lets run. -/
def sandboxRuns (reach : String → Bool) (a : Act) : Bool := reach a.endpoint

/-- What runs when the tool also enforces approval for risky actions. -/
def gatedRuns (reach : String → Bool) (approved : Act → Bool) (a : Act) : Bool :=
  reach a.endpoint && (!a.risky || approved a)

/-- Reach is not safety: if the policy allows an endpoint, any risky action on it runs. -/
theorem sandbox_runs_risky (reach : String → Bool) (e : String) (h : reach e = true) :
    sandboxRuns reach ⟨e, true⟩ = true := h

/-- The gate: a risky action runs only if it was approved, and only inside the sandbox's reach. -/
theorem gate_sound (reach : String → Bool) (approved : Act → Bool) (a : Act)
    (h : gatedRuns reach approved a = true) :
    reach a.endpoint = true ∧ (a.risky = true → approved a = true) := by
  simp only [gatedRuns, Bool.and_eq_true, Bool.or_eq_true, Bool.not_eq_true'] at h
  obtain ⟨hr, hg⟩ := h
  refine ⟨hr, fun hk => ?_⟩
  rcases hg with hg | hg
  · rw [hk] at hg; contradiction
  · exact hg

/-- The gate does not depend on the model: whatever list of actions the model proposes, every
risky action that runs was approved. -/
theorem gate_model_independent (reach : String → Bool) (approved : Act → Bool)
    (proposals : List Act) :
    ∀ a ∈ proposals.filter (gatedRuns reach approved), a.risky = true → approved a = true := by
  intro a ha
  exact (gate_sound reach approved a (List.mem_filter.mp ha).2).2

end Agents
