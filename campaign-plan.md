
## Increment 0 ADDENDUM — the gate is DESIGN-entangled (found probing module 2)
Probing cdb_compiler branch coverage surfaced **F-C1c** (gorovehq#10): the statement handlers are
pervasively **fail-open about required operands** — "CREATE STORE x MODEL" (no type), "INSERT INTO",
"GRANT", "UPDATE x SET", "ROTATE MASTER", etc. all compile OK instead of rejecting. They use lenient
proc_match, not strict proc_expect, so **there is no error branch to cover** for a missing operand.

**Consequence for the campaign:** the CMBQL-stack branches (cdb_compiler 745 + cdb_proc 475 +
cdb_eval 301 + cdb_query 299 ≈ **1,820 branches**, a third of the gap) are largely **uncoverable by
input until the handlers are made strict** — i.e. covering them is entangled with a large per-handler
**strict-parser design change** (F-C1c remediation), high blast radius (must not break optional/flux
forms, cf. F-C1b). That is design work + risk, not test-writing, and belongs to a maintainer /
explicit user decision — not autonomous grinding.

**Revised shape of the gate:**
- ~1,820 CMBQL-stack branches: blocked behind the F-C1c strict-parser design change (big, risky).
- ~1,500 I/O/storage branches (db/doc/catalog/pager/journal): fault-injection test campaign (tractable).
- ~215 unbuilt-tail: dead weight (exclude).
- remainder: deep concurrency/CRDT/recovery scenarios (hard).

**Revised recommendation:** the full 90% branch gate needs a **strict-parser design decision** first
(invest in F-C1/F-C1c strict handlers → unlocks ~1,820 branches AND closes the fail-open findings),
plus the fault-injection campaign. Without the strict-parser investment, **scope the gate (T1)** to
the built, coverable modules + crypto-100, and track the CMBQL-stack coverage as dependent on the
F-C1c design fix. This is a genuine fork for the user.
