# Console release control

No application code or distribution payloads belong here. The dispatch checks only the frozen inventory. A custodian can run python3 preflight.py DIRECTORY with cosign installed against the separate signed statements. Reject changes to any subject or digest. Do not copy evidence archives here.

## Console 3.3.0 only

Merging this workflow does not authorize or start a release. The historical inventory and statement verifier remain separate. The new candidate is a single Linux AMD64 manifest pinned in console-330.sh. Do not construct an index or change its metadata.

1. Obtain express owner approval of the artifact, the reviewed main commit and public exposure during staging. Verify provenance and custody of the original archive. Confirm that no other writer will use the tag during this window. A GHCR tag check cannot ensure an atomic reservation.
2. After approval, an authorized custodian must make the exact image available by digest at ghcr.io/clavex-eu/clavex-frontend without the release tag. The public package can expose bytes at this point. Never paste credentials or a download URL into workflow inputs.
3. The owner dispatches publish.yml on protected main at the approved revision. The read-only job verifies the anonymous pull. A separate reviewer checks the commit, digest and approval record before authorizing console-oci. No approval is appropriate if the evidence is incomplete.
4. Only the environment job can request signing identity and package write in this workflow. It signs the fixed digest, verifies the registry signature as an anonymous reader and then adds only the exact version tag. A separate read-only runner repeats the pull and verification. Retain the run, approval, digest, signing identity and transparency evidence.
5. On any failure stop. Inspect the registry before deciding what remains. An image or signature may already be visible. No automatic re-dispatch, tag replacement, deletion or alias update. Any recovery needs a separate owner decision.

Repository-level package access is broader than an input allowlist. Keep changes to workflows under independent review and preserve the separate grant and creation-risk decision.
