/-! Delegated authorization for an agent: the claim of the authn and authz slides, and where it fails.

Assumptions, which the theorems take as given and do not prove: credentials come only from a
trusted issuer (no forged `Cred`), every exchange keeps the subject, and every path to a
service goes through `accepts` or `hop`. The model says nothing about a real identity
provider or token format; each deployment must show that its flow has these properties.

The claim: "the agent can never do more than the signed-in user". It holds when each hop gets
its own credential for the next service (audience-bound, scope only narrowed, same subject)
and every service checks the credential at its own boundary. It fails when a tool uses its
own, more privileged identity: then the service checks that identity, not the user. -/
namespace Agents

/-- Principals, services and actions, and what each service lets each principal do. -/
structure Org where
  Principal : Type
  Service : Type
  Action : Type
  may : Principal → Service → Action → Prop

/-- A credential: whom it speaks for, which service accepts it, which actions it covers. -/
structure Cred (O : Org) where
  subject : O.Principal
  audience : O.Service
  scope : O.Action → Prop

variable {O : Org}

/-- The check at a service's own boundary: the credential is for this service, the action is
in its scope, and the subject has the permission here. -/
def Cred.accepts (c : Cred O) (svc : O.Service) (a : O.Action) : Prop :=
  c.audience = svc ∧ c.scope a ∧ O.may c.subject svc a

/-- Token exchange on behalf of the subject: a credential for the next service, same subject,
scope narrowed. -/
def Cred.exchange (c : Cred O) (next : O.Service) (narrow : O.Action → Prop) : Cred O :=
  { subject := c.subject, audience := next, scope := fun a => c.scope a ∧ narrow a }

/-- The credential after a chain of hops (harness, MCP server, …). -/
def Cred.chain (c : Cred O) : List (O.Service × (O.Action → Prop)) → Cred O
  | [] => c
  | (s, n) :: rest => (c.exchange s n).chain rest

theorem Cred.chain_subject (c : Cred O) (hops : List (O.Service × (O.Action → Prop))) :
    (c.chain hops).subject = c.subject := by
  induction hops generalizing c with
  | nil => rfl
  | cons h t ih => obtain ⟨s, n⟩ := h; exact ih (c.exchange s n)

theorem Cred.chain_scope (c : Cred O) (hops : List (O.Service × (O.Action → Prop)))
    (a : O.Action) : (c.chain hops).scope a → c.scope a := by
  induction hops generalizing c with
  | nil => exact id
  | cons h t ih => obtain ⟨s, n⟩ := h; exact fun hs => (ih (c.exchange s n) hs).1

/-- Delegation is safe: whatever any service accepts at the end of a delegated chain, the
signed-in user may do at that service, and it was in the scope of the user's sign-in. -/
theorem delegated_within_user (login : Cred O) (hops : List (O.Service × (O.Action → Prop)))
    (svc : O.Service) (a : O.Action) (h : (login.chain hops).accepts svc a) :
    O.may login.subject svc a ∧ login.scope a := by
  obtain ⟨_, hs, hm⟩ := h
  exact ⟨login.chain_subject hops ▸ hm, login.chain_scope hops a hs⟩

/-- One validated hop: the hop first checks that the incoming credential was issued for
itself, and only then exchanges it for the next service. A credential for anyone else stops
the chain (`none`). -/
def Cred.hop (c : Cred O) (self next : O.Service) (narrow : O.Action → Prop)
    [Decidable (c.audience = self)] : Option (Cred O) :=
  if c.audience = self then some (c.exchange next narrow) else none

/-- A credential that crossed validated hops keeps the subject and only loses scope. -/
theorem Cred.hop_spec {c c' : Cred O} {self next : O.Service} {narrow : O.Action → Prop}
    [Decidable (c.audience = self)] (h : c.hop self next narrow = some c') :
    c.audience = self ∧ c'.subject = c.subject ∧ c'.audience = next ∧
      ∀ a, c'.scope a → c.scope a := by
  unfold Cred.hop at h
  split at h
  · cases h; exact ⟨by assumption, rfl, rfl, fun _ hs => hs.1⟩
  · contradiction

/-- A hop refuses a credential issued for another service: passing a token through fails. -/
theorem Cred.hop_refuses {c : Cred O} {self next : O.Service} {narrow : O.Action → Prop}
    [Decidable (c.audience = self)] (h : c.audience ≠ self) : c.hop self next narrow = none := by
  simp [Cred.hop, h]

/-- A route of checked hops: each hop checks the incoming credential's audience, then exchanges
it for the next service. Any failed check stops the whole route (`none`). -/
def Cred.hops [DecidableEq O.Service] (c : Cred O) :
    List (O.Service × O.Service × (O.Action → Prop)) → Option (Cred O)
  | [] => some c
  | (self, next, n) :: rest => (c.hop self next n).bind (·.hops rest)

/-- A credential that crossed any number of checked hops keeps the subject and only loses scope. -/
theorem Cred.hops_spec [DecidableEq O.Service] {c c' : Cred O}
    {route : List (O.Service × O.Service × (O.Action → Prop))} (h : c.hops route = some c') :
    c'.subject = c.subject ∧ ∀ a, c'.scope a → c.scope a := by
  induction route generalizing c with
  | nil => cases h; exact ⟨rfl, fun _ hs => hs⟩
  | cons x rest ih =>
    obtain ⟨self, next, n⟩ := x
    simp only [Cred.hops, Option.bind_eq_some_iff] at h
    obtain ⟨d, hd, hr⟩ := h
    obtain ⟨_, hsub, _, hsc⟩ := Cred.hop_spec hd
    obtain ⟨hsub', hsc'⟩ := ih hr
    exact ⟨hsub'.trans hsub, fun a hs => hsc a (hsc' a hs)⟩

/-- Checked delegation is safe: whatever a service accepts at the end of a route of checked
hops, the signed-in user may do there, and it was in the scope of the user's sign-in. -/
theorem checked_within_user [DecidableEq O.Service] (login c : Cred O)
    (route : List (O.Service × O.Service × (O.Action → Prop))) (h : login.hops route = some c)
    (svc : O.Service) (a : O.Action) (hacc : c.accepts svc a) :
    O.may login.subject svc a ∧ login.scope a := by
  obtain ⟨hsub, hsc⟩ := Cred.hops_spec h
  obtain ⟨_, hs, hm⟩ := hacc
  exact ⟨hsub ▸ hm, hsc a hs⟩

/-- Audience binding: a credential issued for one service (the MCP server) is refused by
another (ArcGIS). Passing the user's token straight through is not delegation. -/
theorem audience_bound (c : Cred O) {svc svc' : O.Service} (hne : svc ≠ svc')
    (hc : c.audience = svc) (a : O.Action) : ¬ c.accepts svc' a :=
  fun ⟨haud, _⟩ => hne (hc ▸ haud)

/-- One user, one service account, one service; the user may only read. -/
def twoPrincipals : Org where
  Principal := Bool   -- true: the signed-in user, false: the tool's service account
  Service := Unit
  Action := Bool      -- true: edit, false: read
  may p _ a := p = false ∨ a = false

/-- The failure: a tool that calls the service with its own service-account credential gets
an edit accepted that the user may not do. The service checked the account, not the user. -/
theorem app_identity_escalates :
    let app : Cred twoPrincipals := { subject := false, audience := (), scope := fun _ => True }
    app.accepts () true ∧ ¬ twoPrincipals.may true () true := by
  refine ⟨⟨rfl, trivial, Or.inl rfl⟩, ?_⟩
  intro h
  cases h <;> contradiction

end Agents
