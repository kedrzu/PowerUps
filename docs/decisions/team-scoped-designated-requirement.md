# The designated requirement names the team, not the certificate

December 2026.

## Context

TCC stores the Accessibility grant together with the app's designated requirement and checks the
running binary against it. Xcode's default requirement pins the leaf certificate's common name
(`certificate leaf[subject.CN] = "Apple Development: …"`). On 2026-12-08 a new Apple Development
certificate was issued and the old one revoked. The installed app, signed with the old one, kept its
row in System Settings and its switch on, but tccd failed the signature check
(`CSSMERR_TP_CERT_REVOKED`), WindowServer refused the event tap ("Sender lacks privileges to install
non-process event taps"), and middle-click closing stopped with nothing in the menu. After a relaunch
`AXIsProcessTrusted()` read false.

## Decision

`project.yml` passes its own requirement to `codesign`:

```
identifier "<bundle id>" and anchor apple generic and certificate leaf[subject.OU] = "36227N57ZP"
```

Any Apple-issued certificate of the team satisfies it: Apple Development and Developer ID, renewed
or rotated. Debug and Release keep separate grants through their bundle identifiers.
`scripts/dist.sh` refuses a release whose requirement lost the team clause.

The menu also learned to say when a grant is listed but not honoured (`AccessibilityGrant`), since a
grant made before this change, or any future TCC mismatch, fails the same silent way.

## Consequences

- A grant made once survives every certificate change of the team. The grants made before this
  change pin the old certificate and have to be renewed once (`docs/RELEASING.md`).
- The requirement is as strong as the team: a binary signed by any certificate of team `36227N57ZP`
  with the same bundle id inherits the grant. The team has one member.
- To reverse: delete `DESIGNATED_REQUIREMENT_FLAGS` and its uses in `project.yml` and the check in
  `scripts/dist.sh`; Xcode's default comes back, and with it a lost grant on every certificate change.
