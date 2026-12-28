# Security model

Preserve deterministic Action.needsConfirmation, model-plan validation and browser session/revision/expiry checks. Fresh low-risk interactive requests retain their existing allowlist. No approval policy is weakened by this milestone. AI-generated shell remains rejected. Browser, OCR, documents and future plugin outputs are untrusted data and cannot grant permission.

Credentials remain in Keychain. No credentials, prompts or transcripts enter release manifests or lifecycle state. A stale cloud session cannot update current state or submit its result. Claims are invalidated before asynchronous teardown. Continuous utterances require explicit re-arm; underlying recorder generation checks remain essential.

Ad hoc signing is developer-only. Installer digests validate integrity, not independent publisher authenticity. Installation is manual. The bundled publisher key must verify the detached manifest signature before download. A signed digest and size must match before the file moves to Downloads. GitHub listing data alone cannot authorize an installer. A preview without a key is limited to release discovery. Checks are opt-in and send no transcript or credentials. See DISTRIBUTION.md for offline signing requirements. Notarization script refuses non-Developer-ID apps; credentials use an existing Keychain notary profile. CI has contents:read only, no release secrets, and performs no publishing. Third-party CI actions currently use major-version references; pinning audited SHAs is pending.

Not established: universal approval tokens, plugin isolation, complete data-redaction audit, cross-process cancellation guarantees. No production-security certification claimed.
