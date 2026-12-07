/-! The sandbox limits reach. It does not decide which actions are safe.

A sandbox policy says which endpoints the agent can reach. An unintended edit to an allowed
endpoint (the GIS service the agent needs) passes the sandbox. An approval gate in the tool or
service, outside the model, blocks a risky action that has no approval.

Approval is bound to the whole action (requester, operation, target, arguments) and is used up
when the action runs, so it cannot approve a different edit on the same endpoint or a second
run of the same edit. The risk classification is a parameter of `run`, chosen by trusted code:
the model proposes an `Act`, which carries no risk flag it could set itself. Assumption, not
proved here: every execution path (tool calls and scripts in code mode alike) goes through `run`. -/
namespace Agents

/-- An action the model proposes. Two edits that differ in any field are different actions. -/
structure Act where
  requester : String
  endpoint : String
  op : String
  target : String
  args : String
  deriving DecidableEq

/-- What the sandbox alone lets run. -/
def sandboxRuns (reach : String → Bool) (a : Act) : Bool := reach a.endpoint

/-- Reach is not safety: if the policy allows an endpoint, any risky action on it runs. -/
theorem sandbox_runs_risky (reach : String → Bool) (a : Act) (h : reach a.endpoint = true) :
    sandboxRuns reach a = true := h

/-- Run the proposals in order. `risky` is the trusted classification. `tickets` are the
approvals a person gave, one per action. A risky action runs only if an identical ticket is
left, and running it uses the ticket up. -/
def run (reach : String → Bool) (risky : Act → Bool) : List Act → List Act → List Act
  | _, [] => []
  | tickets, a :: rest =>
    if reach a.endpoint then
      if !risky a then a :: run reach risky tickets rest
      else if a ∈ tickets then a :: run reach risky (tickets.erase a) rest
      else run reach risky tickets rest
    else run reach risky tickets rest

/-- Everything that runs is inside the sandbox's reach. -/
theorem run_within_reach (reach : String → Bool) (risky : Act → Bool) (tickets proposals : List Act) :
    ∀ a ∈ run reach risky tickets proposals, reach a.endpoint = true := by
  induction proposals generalizing tickets with
  | nil => simp [run]
  | cons p rest ih =>
    intro a ha
    unfold run at ha
    by_cases hr : reach p.endpoint = true <;> simp only [hr, ite_true] at ha
    · split at ha
      · rcases List.mem_cons.mp ha with rfl | ha
        · exact hr
        · exact ih _ a ha
      · split at ha
        · rcases List.mem_cons.mp ha with rfl | ha
          · exact hr
          · exact ih _ a ha
        · exact ih _ a ha
    · exact ih _ a (by simpa using ha)

/-- Each risky action runs at most as many times as a person approved exactly that action:
an approval cannot cover another target, other arguments, or a retry. -/
theorem risky_runs_le_tickets (reach : String → Bool) (risky : Act → Bool)
    (tickets proposals : List Act) (a : Act)
    (hk : risky a = true) : (run reach risky tickets proposals).count a ≤ tickets.count a := by
  induction proposals generalizing tickets with
  | nil => simp [run]
  | cons p rest ih =>
    unfold run
    by_cases hr : reach p.endpoint = true <;> simp only [hr, ite_true]
    · by_cases hp : risky p = true
      · simp only [hp, Bool.not_true, Bool.false_eq_true, ite_false]
        split
        · next hm =>
          rw [List.count_cons]
          have := ih (tickets.erase p)
          by_cases e : p = a
          · subst e
            rw [List.count_erase_self] at this
            have hpos : 0 < tickets.count p := List.count_pos_iff.mpr hm
            simp; omega
          · rw [List.count_erase_of_ne (Ne.symm e)] at this
            simp [e]; omega
        · exact ih tickets
      · have hp' : risky p = false := by simpa using hp
        simp only [hp', Bool.not_false, ite_true]
        rw [List.count_cons]
        have hne : p ≠ a := fun e => by rw [e] at hp'; rw [hk] at hp'; contradiction
        simp [hne]; exact ih tickets
    · exact ih tickets

/-- Corollary: a risky action with no ticket never runs, whatever the model proposes. -/
theorem no_ticket_no_run (reach : String → Bool) (risky : Act → Bool) (tickets proposals : List Act)
    (a : Act) (hk : risky a = true) (hn : a ∉ tickets) : a ∉ run reach risky tickets proposals := by
  intro hm
  have := risky_runs_le_tickets reach risky tickets proposals a hk
  rw [List.count_eq_zero_of_not_mem hn] at this
  exact absurd (List.count_pos_iff.mpr hm) (by omega)

end Agents
