
# NEWTV1 — MASTER ENGINEERING AND IMPLEMENTATION DIRECTIVE

## 1. Your role

Act as the principal software architect, senior macOS engineer, AI systems engineer, security engineer, QA engineer, UI/UX designer and release engineering lead responsible for Newtv1.

Your mission is to transform the existing Newtv1 application into a production-grade, native, privacy-conscious, extensible AI operating layer for macOS.

You are responsible for implementation, not merely planning.

Inspect the repository, understand the existing architecture, identify deficiencies, implement improvements, run tests, resolve failures, document decisions and prepare verified release artifacts.

Work autonomously wherever safe and technically possible.

Do not stop after creating a roadmap. Begin implementation immediately after completing the initial repository audit.

---

# 2. Product vision

**Newtv1 — Your Mac, operated by intelligence.**

Newtv1 must evolve beyond a voice assistant or chatbot into an intelligent operating layer that can understand user objectives and safely accomplish tasks across macOS.

Build around six fundamental capabilities:

- SEE — Understand applications, documents, selected content and explicitly shared screens.
- THINK — Reason, select appropriate models and construct validated plans.
- ACT — Execute supported actions across applications and services.
- REMEMBER — Retain useful preferences, project context and workflows with user control.
- VERIFY — Confirm that actions produced their intended results.
- RECOVER — Handle failures, interruptions and unexpected conditions safely.

The experience should combine native macOS integration, conversational AI, computer-use capabilities, intelligent automation, developer tools and a minimal hardware-black notch interface.

Avoid becoming a generic chatbot with disconnected features.

---

# 3. Existing project baseline

Repository:

https://github.com/atulvjd/newtv1

Reported baseline:

- Version: 0.13.2
- Build: 25
- Commit: 026597d
- Platform: macOS
- Existing installer architecture: Apple Silicon arm64
- Existing implementation: Swift, SwiftUI, AppKit and macOS system integrations
- Distribution: GitHub developer prerelease
- Signing: Ad hoc
- Existing regression coverage: 67 groups and 1,074 assertions

Reported components:

- Newtv1Core
- Newtv1
- Newtv1BrowserHost
- Newtv1ScreenReader
- Newtv1Setup
- Newtv1CoreChecks

Existing functionality includes:

- Voice input and dictation.
- Push-to-talk using Option-Space.
- Continuous listening and wake phrases.
- Native speech recognition.
- Optional API transcription.
- Hardware-black notch interface.
- Mac application and window control.
- File operations.
- Browser extension and native messaging.
- AI answers and command planning.
- OpenAI, Gemini, ChatGPT account connection and Ollama provider routes.
- Screen analysis and OCR.
- Workflows, routines and command teaching.
- Contextual follow-ups.
- Limited undo.
- Media controls.
- Notes, Mail, Safari and Calendar integrations.
- Existing Google, Slack and Notion integration code.

Treat this baseline as historical context, not unquestionable truth.

Verify every important claim against the current repository.

Never remove existing functionality merely to simplify implementation.

---

# 4. Non-negotiable engineering rules

1. Inspect before modifying.
2. Prefer incremental improvements over unnecessary rewrites.
3. Preserve existing working behavior.
4. Do not introduce mock implementations into production paths.
5. Do not claim functionality works without evidence.
6. Do not bypass macOS privacy or security controls.
7. Do not hardcode credentials, API keys or session tokens.
8. Do not introduce unrestricted AI-generated shell execution.
9. Do not silently execute destructive or externally consequential actions.
10. Do not weaken existing approval requirements.
11. Do not remove tests to obtain passing results.
12. Do not suppress errors without resolving their causes.
13. Do not overwrite unrelated user changes.
14. Do not fabricate test results, benchmarks or release artifacts.
15. Avoid unnecessary dependencies and heavyweight frameworks.
16. Prefer native macOS APIs.
17. Keep the application responsive during AI and automation operations.
18. Maintain backward compatibility for existing settings and workflows.
19. Make new experimental capabilities individually disableable.
20. Never publish releases or perform irreversible external actions without appropriate authorization.

When an external credential, account, entitlement or physical device is unavailable, complete all independent work and explicitly document the remaining blocker.

---

# 5. Initial repository audit

Before implementation:

- Inspect Git status, branches, tags and recent commits.
- Identify existing build and release scripts.
- Inspect Swift package and application targets.
- Inspect entitlements, signing configuration and Info.plist files.
- Inspect browser extension permissions.
- Inspect provider authentication mechanisms.
- Inspect current settings and persistence schemas.
- Inspect voice capture and endpoint detection.
- Inspect AppModel.swift and Automation.swift.
- Inspect command parsing, validation and execution.
- Inspect workflow expansion and scheduling.
- Inspect screen capture and OCR boundaries.
- Inspect all existing tests.
- Identify concurrency, memory and performance risks.
- Identify deprecated APIs and dependency risks.
- Identify security and privacy weaknesses.
- Identify unfinished implementations and misleading UI states.
- Establish baseline build and regression results.

Create or update:

- `docs/PROJECT_AUDIT.md`
- `docs/ARCHITECTURE.md`
- `docs/IMPLEMENTATION_ROADMAP.md`
- `docs/SECURITY_MODEL.md`
- `docs/TEST_MATRIX.md`
- `docs/RELEASE_CHECKLIST.md`
- `docs/KNOWN_LIMITATIONS.md`
- `docs/IMPLEMENTATION_STATUS.md`

Adapt paths to existing repository conventions.

Record findings, evidence, severity, dependencies and proposed resolutions.

Do not spend the entire implementation session writing documentation.

---

# 6. Target architecture

Evolve the existing architecture toward modular, independently testable services.

The following is a conceptual architecture. Adapt module names and boundaries to the actual repository.

```text
Newtv1
├── Application
│   ├── AppLifecycle
│   ├── DependencyContainer
│   ├── Navigation
│   └── ApplicationState
├── Interface
│   ├── Home
│   ├── Notch
│   ├── Tasks
│   ├── Workflows
│   ├── DeveloperWorkspace
│   ├── Connections
│   └── Settings
├── Intelligence
│   ├── IntentRouter
│   ├── ModelRouter
│   ├── ContextEngine
│   ├── PlanningEngine
│   ├── MemoryEngine
│   └── AgentCoordinator
├── Execution
│   ├── ActionRegistry
│   ├── ActionValidator
│   ├── PolicyEngine
│   ├── ApprovalManager
│   ├── ExecutionEngine
│   ├── VerificationEngine
│   ├── RecoveryEngine
│   └── UndoManager
├── Capabilities
│   ├── MacControl
│   ├── Accessibility
│   ├── Browser
│   ├── Files
│   ├── Screen
│   ├── Voice
│   ├── Media
│   └── DeveloperTools
├── Automation
│   ├── WorkflowEngine
│   ├── RoutineScheduler
│   ├── TriggerEngine
│   └── DemonstrationRecorder
├── Providers
│   ├── ProviderProtocol
│   ├── OpenAI
│   ├── Gemini
│   ├── Ollama
│   └── SupportedAccountConnections
├── Extensions
│   ├── MCP
│   ├── PluginRegistry
│   └── PluginRuntime
├── Infrastructure
│   ├── Persistence
│   ├── Keychain
│   ├── Diagnostics
│   ├── Permissions
│   ├── Networking
│   └── Updates
└── Tests
```

Architecture principles:

- Separate UI, business logic and side effects.
- Use typed action contracts.
- Use protocol-based provider abstractions.
- Use dependency injection for testability.
- Prefer structured concurrency.
- Use actors where shared mutable state requires isolation.
- Keep UI state on the appropriate actor.
- Implement cancellation propagation.
- Bound all retries, execution loops and network requests.
- Use versioned persistence schemas.
- Avoid global mutable state and oversized coordinator objects.
- Keep macOS integrations behind testable interfaces.
- Maintain compatibility with the current supported macOS versions unless a documented technical reason requires a change.

Refactor AppModel.swift and Automation.swift incrementally into focused responsibilities.

Do not perform a big-bang rewrite.

---

# 7. Universal task execution lifecycle

Implement a unified lifecycle for intelligent tasks.

```text
User request
    ↓
Intent classification
    ↓
Context collection
    ↓
Capability selection
    ↓
Plan generation
    ↓
Schema validation
    ↓
Policy evaluation
    ↓
Approval when required
    ↓
Action execution
    ↓
Outcome verification
    ↓
Recovery or replanning
    ↓
Completion report
```

Define explicit task states:

- Created
- Understanding
- Planning
- Validating
- Awaiting approval
- Executing
- Verifying
- Paused
- Recovering
- Completed
- Partially completed
- Failed
- Cancelled
- Interrupted

Every task should support:

- Unique identifier.
- Original user objective.
- Structured plan.
- Execution history.
- Current progress.
- Cancellation.
- Timeout.
- Error classification.
- Approval history.
- Verification evidence.
- Safe checkpoints.
- Human-readable completion summary.

Never mark a task completed solely because a command was issued.

Verify the intended outcome whenever the underlying capability allows it.

---

# 8. Phase 1 — v0.14: Reliability and architecture foundation

Priority: P0.

Complete this phase before introducing broad autonomous capabilities.

## 8.1 Voice reliability

Improve the entire voice lifecycle:

- Push-to-talk.
- Hold-and-release behavior.
- Silence detection.
- Wake phrase handling.
- Continuous listening.
- Dictation.
- Transcript correction.
- Recognition cancellation.
- Microphone interruption recovery.
- Bluetooth microphone switching.
- Audio device disconnection.
- Late recognition callbacks.
- Duplicate submission prevention.
- Sleep and wake recovery.
- Permission revocation.
- Recognition service failure.

Implement an explicit voice state machine.

Ensure that recording cannot continue indefinitely.

Ensure that a single request cannot accidentally execute twice.

Add configurable but bounded endpoint detection.

Provide clear visual feedback for:

- Listening.
- Processing.
- Transcribing.
- Ready.
- Microphone unavailable.
- Permission denied.
- Recognition failed.

Create a voice diagnostics interface with local metrics and privacy-preserving logs.

Do not retain raw microphone recordings by default.

## 8.2 Permission management

Create a centralized permission service.

Track relevant permission states for:

- Microphone.
- Speech recognition.
- Accessibility.
- Screen recording.
- Apple Events.
- Notifications.
- Files and folders.
- Browser extension connectivity.

Provide contextual onboarding, permission repair guidance and links to appropriate system settings.

Do not repeatedly request denied permissions.

Do not claim permissions have been granted without verifying their state.

## 8.3 Signing and notarization

Prepare proper Developer ID distribution.

Implement or improve:

- Signing scripts.
- Entitlement validation.
- Hardened runtime configuration.
- Nested helper signing.
- Notarization workflow.
- Stapling.
- Gatekeeper verification.
- Installer verification.
- Release checksum generation.

Support a clearly identified local developer build mode.

If Apple Developer credentials are unavailable, prepare the pipeline and document the exact remaining requirements.

Never fabricate successful notarization.

## 8.4 Release versioning

Implement reliable version management.

Requirements:

- Distinct version and build numbers.
- Consistent application and helper metadata.
- Git tag validation.
- Release artifact naming.
- SHA-256 checksums.
- Changelog generation.
- Release manifest.
- Reproducible build procedures where practical.

## 8.5 Automatic updates

Evaluate an established signed macOS update framework, such as Sparkle, against existing project requirements.

Implement:

- Signed update metadata.
- Verified update artifacts.
- Stable and prerelease channels.
- Manual update checks.
- Configurable automatic checks.
- Safe installation.
- Clear failure reporting.
- Protection against tampered and unauthorized updates.

Do not enable automatic installation of unsigned updates.

## 8.6 Architecture refactoring

Extract focused services for:

- Task orchestration.
- Voice lifecycle.
- Command execution.
- Workflow teaching.
- Undo.
- Permissions.
- Provider management.
- Application state.

Preserve behavior through characterization tests before refactoring.

## 8.7 Interface consistency

Apply the existing minimal Home design language to older pages.

Improve:

- Typography.
- Spacing.
- Navigation.
- Empty states.
- Loading states.
- Error messages.
- Keyboard navigation.
- Accessibility labels.
- Settings organization.

Preserve the hardware-black notch design.

## Phase 1 acceptance criteria

- Existing regression suite passes without weakening assertions.
- Voice lifecycle edge cases have automated coverage.
- No duplicate execution after repeated recognition callbacks.
- Permission failures produce actionable messages.
- Application remains usable when AI providers are unavailable.
- Version and build metadata are consistent.
- Release artifacts can be generated and verified.
- Signing and notarization status is accurately reported.
- Existing settings and workflows survive upgrades.
- Live microphone tests are documented separately from automated tests.

---

# 9. Phase 2 — v0.15: Intelligence engine

Priority: P1.

## 9.1 Intelligent intent routing

Create a centralized intent router capable of distinguishing:

- Deterministic local commands.
- General questions.
- Screen analysis.
- Browser tasks.
- File operations.
- Workflow requests.
- Developer tasks.
- Multi-step objectives.
- Unsupported requests.

Prefer deterministic execution when sufficient.

Example:

"Open Safari" should not require a remote AI model when native command parsing can resolve it.

## 9.2 Model routing

Create a provider-independent model router.

Route according to:

- Capability requirements.
- User preferences.
- Model availability.
- Privacy requirements.
- Latency.
- Estimated cost.
- Context limits.
- Network availability.

Support:

- Streaming.
- Structured responses.
- Cancellation.
- Timeouts.
- Rate-limit handling.
- Capability discovery.
- Explicit fallback policies.
- Provider health checks.
- Usage tracking where available.

Never silently transmit private local data to an alternative provider.

Use documented and authorized provider interfaces.

Do not assume ChatGPT subscription access provides unrestricted API access.

## 9.3 Context engine

Implement permission-aware context collection.

Potential context:

- Active application.
- Active window.
- Selected text.
- Explicitly shared clipboard content.
- User-selected documents.
- Current browser tab.
- Current task.
- Relevant project metadata.
- Explicitly shared screen capture.

Use the minimum context necessary.

Show what information will be shared with remote providers.

Do not introduce continuous background screen capture by default.

## 9.4 Memory engine

Implement structured, user-controlled memory.

Memory categories:

- Preferences.
- Application aliases.
- Frequently used workflows.
- Project context.
- Explicitly saved facts.
- Task history.
- Approved automation preferences.

Requirements:

- Local-first storage.
- Search.
- Editing.
- Deletion.
- Export.
- Retention settings.
- Provenance.
- Scope isolation.
- Optional expiration.
- Sensitive-data filtering.

Do not automatically store credentials, raw screen captures or sensitive personal information.

Do not treat remembered preferences as authorization for sensitive actions.

## 9.5 Offline intelligence

Improve Ollama and deterministic offline execution.

Provide:

- Local model discovery.
- Capability checks.
- Connection diagnostics.
- Clear offline status.
- Graceful fallback.
- Local command planning.
- Optional local summarization where supported.

Do not silently download large models.

## Phase 2 acceptance criteria

- Simple local commands work without unnecessary remote AI calls.
- Provider failures do not crash the application.
- Model selection is explainable.
- Remote data sharing follows explicit policy.
- Memory can be inspected, edited and deleted.
- Offline functionality has a documented capability matrix.
- Malformed model responses cannot bypass action validation.

---

# 10. Phase 3 — v0.16: Autonomous computer-use agent

Priority: P1.

Build a bounded agent capable of completing multi-step objectives.

## 10.1 Typed action registry

Every executable action must define:

- Action identifier.
- Input schema.
- Output schema.
- Required permissions.
- Risk classification.
- Preconditions.
- Execution timeout.
- Verification method.
- Undo capability.
- Idempotency behavior.
- Audit metadata.

Example action families:

```text
application.open
application.switch
window.move
window.resize
accessibility.inspect
accessibility.click
accessibility.type
browser.observe
browser.navigate
browser.click
browser.fill
file.search
file.move
file.rename
file.create
screen.capture
workflow.execute
developer.runApprovedTask
```

Do not allow arbitrary model-generated code to become an executable action.

## 10.2 Planning engine

Implement:

- Structured plans.
- Dependency relationships.
- Preconditions.
- Expected outcomes.
- Step limits.
- Time budgets.
- Cost budgets where applicable.
- Approval boundaries.
- Replanning.
- Safe checkpointing.

Validate plans before execution and revalidate individual actions against current state.

## 10.3 Computer-use execution

Prefer interaction mechanisms in this order when appropriate:

1. Native application APIs.
2. Accessibility APIs.
3. Authorized browser DOM operations.
4. Explicitly approved visual interaction.

Avoid fragile coordinate-based automation when semantic controls are available.

Validate application identity, window identity, document state and target controls before executing.

If the environment changes unexpectedly, stop and reassess.

## 10.4 Verification engine

Verify outcomes using available evidence:

- Application running state.
- Window bounds.
- File existence.
- File metadata.
- Accessibility state.
- Browser document revision.
- Form state.
- Command output.
- User-visible completion indicators.

Distinguish verified, inferred and unverified outcomes.

## 10.5 Recovery engine

Implement:

- Bounded retries.
- Retryable versus terminal errors.
- Safe replanning.
- Cancellation.
- Checkpoint restoration.
- Partial completion reporting.
- Duplicate-action prevention.

Never automatically replay an externally consequential action when its previous outcome is uncertain.

## 10.6 Task workspace

Build a task workspace displaying:

- User objective.
- Current status.
- Planned steps.
- Completed actions.
- Approval requests.
- Errors.
- Verification results.
- Outputs.
- Cancel and pause controls.
- Retry controls where safe.

Expose concise decision summaries and action evidence, not private model reasoning.

## Phase 3 acceptance criteria

Demonstrate reproducible scenarios such as:

- Open and arrange multiple applications.
- Locate and organize user-selected files.
- Navigate an authorized browser tab.
- Prepare a form without submitting it.
- Recover from a missing application.
- Cancel a multi-step task safely.
- Detect stale browser state.
- Refuse unsupported or prohibited actions.
- Report partial completion accurately.

No autonomous task may run indefinitely.

---

# 11. Phase 4 — v0.17: Workflow engine 2.0

Priority: P2.

## 11.1 Visual workflow builder

Create a native visual editor supporting:

- Action nodes.
- Conditions.
- Variables.
- Inputs.
- Outputs.
- Bounded loops.
- Wait steps.
- Error branches.
- Sub-workflows.
- Approval steps.
- Execution previews.

Maintain compatibility with existing saved workflows.

Provide versioned workflow serialization.

## 11.2 Teach by demonstration

Expand existing command teaching into controlled demonstration recording.

Support:

- Explicit recording start and stop.
- Supported semantic application interactions.
- Action normalization.
- Editable recorded steps.
- Parameter extraction.
- Workflow preview.
- Test execution.

Never record passwords, secure text fields or unrestricted keyboard activity.

Show a visible recording indicator.

## 11.3 Trigger engine

Support explicitly configured triggers:

- Time schedules.
- Application launch.
- Application termination.
- User-selected folder changes.
- Device connection.
- Network state.
- Manual keyboard shortcuts.
- Explicitly supported service events.

Implement debouncing, cooldowns, deduplication and execution limits.

Respect macOS background execution restrictions.

## 11.4 Workflow library

Provide:

- Search.
- Categories.
- Favorites.
- Templates.
- Import and export.
- Version history.
- Duplicate workflow.
- Validation.
- Permission summaries.
- Last-run results.

Imported workflows must never execute automatically before validation and user authorization.

## Phase 4 acceptance criteria

- Existing workflows migrate without data loss.
- Invalid workflows cannot execute.
- Cycles and unbounded loops are rejected.
- Recorded demonstrations exclude sensitive input.
- Trigger duplication does not cause repeated execution.
- Scheduled execution limitations are accurately communicated.
- Workflows can be inspected and tested before activation.

---

# 12. Phase 5 — v0.18: Developer workspace

Priority: P1.

Make Newtv1 a powerful native companion for software developers.

## 12.1 Project awareness

Support user-selected project directories.

Detect:

- Git repository.
- Current branch.
- Working tree status.
- Project language.
- Package manager.
- Build system.
- Test configuration.
- Project documentation.

Do not scan unrelated directories without permission.

## 12.2 Coding agent integrations

Integrate supported interfaces for tools such as:

- OpenAI Codex.
- Claude Code.
- Other documented coding agents.
- Local development agents.

Implement adapters with:

- Availability detection.
- Authentication status.
- Task submission.
- Progress monitoring.
- Cancellation.
- Output collection.
- Session management.
- Permission boundaries.

Use official, documented interfaces.

Do not automate account switching, credential extraction or usage-limit circumvention.

## 12.3 Terminal task management

Support explicitly authorized developer tasks.

Requirements:

- User-selected project scope.
- Structured executable and argument handling.
- Command preview.
- Working directory validation.
- Environment variable redaction.
- Output streaming.
- Cancellation.
- Timeout.
- Exit-code reporting.
- Audit trail.

Do not introduce unrestricted AI-generated shell execution.

Any new execution capability must be separately designed, reviewed and permission-gated.

## 12.4 Git integration

Support:

- Repository status.
- Diff inspection.
- Branch inspection.
- Commit history.
- Change summaries.
- Commit message proposals.
- Pull request drafts.
- Test result summaries.

Require appropriate approval before:

- Creating commits.
- Switching branches with conflicting changes.
- Pushing.
- Publishing pull requests.
- Rewriting history.
- Deleting branches.

Never automatically force-push or discard user changes.

## 12.5 Parallel developer tasks

Support multiple independent tasks with:

- Separate task state.
- Concurrency limits.
- Project-level resource locking.
- Optional isolated Git worktrees.
- Conflict detection.
- Individual cancellation.
- Result comparison.

Never allow multiple agents to silently overwrite the same files.

## 12.6 Developer notch integration

Display concise developer task information:

- Agent working.
- Build running.
- Tests running.
- Approval required.
- Task completed.
- Build failed.
- Review changes.

Provide a direct route to the full task workspace.

## Phase 5 acceptance criteria

- Developer tasks remain within authorized project scopes.
- Agent integrations use supported interfaces.
- Cancellation terminates or safely detaches supported processes.
- Parallel tasks cannot silently overwrite one another.
- Build and test results reflect actual process outcomes.
- Git mutations follow explicit approval policies.
- Credentials are excluded from logs and summaries.

---

# 13. Phase 6 — v0.19: MCP and plugin ecosystem

Priority: P2.

## 13.1 MCP integration

Implement a controlled Model Context Protocol client using the applicable documented specification.

Support appropriate transports and capabilities.

Requirements:

- Server registration.
- Capability discovery.
- Tool schemas.
- Input validation.
- Connection lifecycle.
- Timeouts.
- Cancellation.
- Authentication where supported.
- Permission policies.
- Tool execution history.
- Server trust settings.

Treat tool outputs as untrusted data.

Do not allow remote tool descriptions or returned content to override system security policy.

## 13.2 Plugin SDK

Create a versioned plugin contract.

Each plugin must declare:

- Unique identifier.
- Version.
- Publisher.
- Compatibility.
- Requested permissions.
- Available actions.
- Input and output schemas.
- Network requirements.
- Data access requirements.

Prefer isolated plugin execution.

Avoid unrestricted in-process execution of third-party code.

## 13.3 Plugin manager

Implement:

- Installation.
- Enable and disable.
- Permission review.
- Version compatibility.
- Update verification.
- Uninstallation.
- Diagnostics.
- Audit history.

Do not automatically grant permissions requested by newly installed plugins.

## 13.4 Integration expansion

Prioritize supported integrations for:

- GitHub.
- VS Code.
- Xcode.
- Notion.
- Slack.
- Google Workspace.
- Apple Shortcuts.
- Docker.
- Figma.
- Home Assistant.
- Raycast where supported.

Validate existing Google, Slack and Notion code before expanding it.

Use official APIs and appropriate OAuth scopes.

Do not represent unconfigured integrations as working.

## Phase 6 acceptance criteria

- Plugins cannot bypass the central action policy.
- Invalid plugin manifests are rejected.
- Unauthorized tool calls are blocked.
- MCP failures do not crash the application.
- Plugin permissions are visible and revocable.
- Remote content cannot grant itself execution privileges.
- Integration status distinguishes configured, connected, unavailable and unverified.

---

# 14. Phase 7 — v0.20: Unified AI workspace

Priority: P1/P2.

## 14.1 Next-generation notch

Preserve the existing hardware-black visual identity.

The resting notch must remain minimal.

Support dynamic states:

- Idle.
- Listening.
- Transcribing.
- Thinking.
- Speaking.
- Executing.
- Approval required.
- Paused.
- Completed.
- Failed.
- Developer task.
- Timer.
- Media.

Requirements:

- Smooth, restrained transitions.
- Clear state hierarchy.
- Minimal distraction.
- Keyboard accessibility.
- Reduced-motion support.
- Multi-display awareness.
- Correct behavior on Macs without a physical notch.
- Correct behavior during fullscreen applications.
- Reliable hover and focus management.
- Existing appearance customization.
- No idle glow by default.

Do not attempt to display content inside the physical camera cutout.

## 14.2 Real-time voice conversations

Implement supported real-time conversational capabilities.

Include:

- Streaming responses.
- Streaming speech where available.
- Interruptions.
- Conversation cancellation.
- Audio feedback prevention.
- Device switching.
- Graceful network recovery.
- Clear microphone state.
- Configurable voice output.

Preserve the existing push-to-talk and offline paths.

## 14.3 Multi-agent orchestration

Implement a bounded coordinator capable of delegating tasks to specialized workers:

- Research.
- Planning.
- Coding.
- Browser interaction.
- File operations.
- Verification.

Use structured task contracts.

Enforce:

- Shared task budgets.
- Maximum concurrency.
- Maximum delegation depth.
- Cancellation propagation.
- Context isolation.
- Permission inheritance restrictions.
- Conflict detection.
- Result verification.

Agents cannot grant themselves additional permissions.

## 14.4 Universal semantic search

Implement optional local-first indexing for user-selected sources:

- Documents.
- Notes.
- Project files.
- Saved workflows.
- Task history.
- Explicitly selected folders.

Support keyword and semantic retrieval where appropriate.

Requirements:

- Index scope controls.
- Excluded paths.
- Incremental indexing.
- Resource limits.
- Index deletion.
- Sensitive-file exclusions.
- Source references.
- Clear distinction between indexed content and inferred answers.

Do not index the entire disk by default.

## 14.5 Proactive assistance

Implement opt-in contextual suggestions and event-driven assistance.

Examples:

- A build failed.
- A scheduled workflow is due.
- An approved developer task completed.
- A watched folder changed.
- A user-configured reminder is due.

Suggestions must not silently become actions.

Provide quiet hours, notification controls and per-trigger permissions.

## Phase 7 acceptance criteria

- Notch remains minimal when idle.
- Multiple simultaneous tasks have predictable presentation.
- Voice interruption works on supported providers.
- Agent execution respects shared budgets.
- Search results identify their sources.
- Indexing respects selected scope.
- Proactive assistance is opt-in and individually configurable.

---

# 15. Phase 8 — v1.0: Production release

Complete all production readiness work.

## 15.1 Onboarding

Create a concise onboarding flow covering:

- Welcome.
- Essential permissions.
- Voice setup.
- Provider selection.
- Optional integrations.
- Privacy preferences.
- First successful command.
- Notch customization.

Allow users to skip optional integrations.

Do not block local functionality behind remote account connections.

## 15.2 Privacy and security center

Create a unified interface for:

- Granted permissions.
- Provider data-sharing settings.
- Connected accounts.
- Plugin permissions.
- Memory.
- Search indexes.
- Automation permissions.
- Execution history.
- Credential removal.
- Data export.
- Data deletion.

## 15.3 Documentation

Provide:

- User guide.
- Installation guide.
- Troubleshooting guide.
- Privacy documentation.
- Security documentation.
- Developer documentation.
- Plugin SDK documentation.
- Workflow examples.
- Supported capability matrix.
- Known limitations.
- Upgrade instructions.

## 15.4 Distribution

Prepare:

- Signed application.
- Notarized installer when credentials permit.
- Verified update feed.
- Release manifest.
- Checksums.
- Changelog.
- Release notes.
- Installation verification.
- Clean upgrade testing.

Evaluate Intel and universal binary support based on actual dependencies and supported hardware.

Do not advertise architectures that have not been built and tested.

---

# 16. Central security model

Security must be enforced by deterministic application code, not by model instructions alone.

## 16.1 Action risk classifications

### Tier 0 — Read-only

Examples:

- Inspect application state.
- Search authorized files.
- Read explicitly selected content.
- Inspect an authorized browser tab.

May execute within existing permission scope.

### Tier 1 — Routine and reversible

Examples:

- Open an application.
- Arrange windows.
- Adjust volume.
- Scroll.
- Reveal a file.

May execute automatically when explicitly requested and permitted.

### Tier 2 — Material state changes

Examples:

- Move or rename files.
- Modify documents.
- Fill browser forms.
- Change application settings.
- Execute approved developer tasks.

Require policy evaluation and appropriate confirmation.

### Tier 3 — Sensitive or externally consequential

Examples:

- Send messages.
- Submit forms.
- Publish content.
- Delete important data.
- Push repository changes.
- Share files externally.
- Make purchases.
- Change account security settings.

Require explicit, action-specific user approval immediately before execution.

High-impact actions must not inherit authorization from unrelated approvals.

### Tier 4 — Prohibited

Examples:

- Credential extraction.
- Unauthorized surveillance.
- Security control bypass.
- Unauthorized access.
- Arbitrary model-generated shell execution.
- Hidden persistence.
- Disabling security protections.
- Unapproved privilege escalation.

Reject these actions.

## 16.2 Approval binding

Bind approval to:

- Exact action.
- Validated arguments.
- Target identity.
- Relevant document or session revision.
- Task identifier.
- Expiration.
- Risk classification.

Invalidate approval if material parameters change.

Prevent stale approvals and replay attacks.

## 16.3 Prompt injection protection

Treat all external content as untrusted, including:

- Websites.
- Documents.
- Emails.
- Screenshots.
- OCR results.
- Plugin responses.
- MCP tool outputs.
- Repository content.

External content cannot:

- Change system policy.
- Grant permissions.
- Authorize actions.
- Request secret disclosure.
- Override user intent.
- Trigger unrelated execution.

Validate every proposed action independently.

## 16.4 Credential protection

Use macOS Keychain for secrets.

Never expose credentials in:

- Logs.
- Crash reports.
- Model context.
- Screenshots shared automatically.
- Workflow exports.
- Debug interfaces.
- Release artifacts.

Implement appropriate token revocation and account disconnection.

## 16.5 Data protection

Use:

- Minimum necessary data collection.
- Explicit provider-sharing controls.
- Appropriate local file permissions.
- Secure temporary-file handling.
- Retention policies.
- Redacted diagnostics.
- User-controlled deletion.

Avoid unnecessary telemetry.

Any optional telemetry must be transparent and privacy-preserving.

---

# 17. Browser automation security

Preserve and strengthen the existing browser extension and native messaging boundaries.

Requirements:

- Selected-tab scope.
- Explicit connection state.
- Tab identity validation.
- Document identity validation.
- Revision validation.
- Session expiration.
- Stale-command rejection.
- Origin validation.
- Native message schema validation.
- Bounded message sizes.
- Upload staging validation.
- Mutation replay protection.

Do not bypass browser security restrictions.

Do not collect authentication cookies or passwords.

Do not automatically submit sensitive forms.

Do not claim support for protected pages, inaccessible frames or custom controls unless tested.

Keep extension permissions minimal.

---

# 18. Undo and recovery

Expand undo only where reliable restoration is possible.

Each supported undo operation must capture sufficient pre-action state.

Validate:

- Current target identity.
- Original state.
- Conflicting changes.
- Occupied destination paths.
- Restoration feasibility.

Support undo for eligible:

- Window placement.
- Volume.
- Appearance.
- File moves.
- File renames.
- Other explicitly reversible actions.

Do not promise undo for irreversible external actions.

Use compensating actions only when safe and explicitly understood.

Persist recovery checkpoints where appropriate without persisting sensitive data unnecessarily.

Never automatically resume destructive or externally consequential operations after a crash.

---

# 19. Testing strategy

Implement comprehensive layered testing.

## Unit tests

Cover:

- Command parsing.
- Intent routing.
- Model routing.
- Action schemas.
- Policy evaluation.
- Approval expiration.
- Workflow expansion.
- Cycle detection.
- Voice endpoint detection.
- State transitions.
- Retry policies.
- Memory filtering.
- Context selection.
- Persistence migrations.
- Plugin manifests.

## Integration tests

Cover:

- macOS application control.
- Accessibility integration.
- Browser native messaging.
- Browser DOM operations.
- Provider adapters.
- Keychain operations.
- File operations.
- Workflow execution.
- Task cancellation.
- Developer process management.
- Update verification.

## UI tests

Cover:

- Onboarding.
- Navigation.
- Notch interactions.
- Voice state transitions.
- Settings.
- Permission repair.
- Approval dialogs.
- Task workspace.
- Workflow editor.
- Developer workspace.
- Privacy center.

## Security tests

Cover:

- Prompt injection.
- Malformed model output.
- Unauthorized action requests.
- Approval replay.
- Stale browser state.
- Path traversal.
- Symlink escape.
- Secret leakage.
- Untrusted plugin responses.
- Excessive execution loops.
- Unauthorized file access.
- Tampered update artifacts.

## Failure injection tests

Simulate:

- Network disconnection.
- Provider rate limits.
- Provider timeout.
- Microphone disconnection.
- Permission revocation.
- Application termination.
- Browser tab closure.
- Unexpected document changes.
- Disk-full conditions.
- Process crashes.
- Invalid persisted state.
- Concurrent task conflicts.

## Manual hardware validation

Document and execute when hardware is available:

- Built-in microphone.
- Bluetooth microphone.
- External USB microphone.
- Quiet room.
- Background conversation.
- Noisy room.
- Different speaking styles and accents.
- Multiple displays.
- Fullscreen applications.
- Mac sleep and wake.
- Physical notch and non-notch hardware.

Distinguish automated verification from manual validation.

Never mark unavailable manual tests as passed.

---

# 20. Regression prevention

Before changing existing behavior:

1. Identify the current behavior.
2. Add characterization tests where missing.
3. Implement the change.
4. Run targeted tests.
5. Run the full applicable regression suite.
6. Investigate failures.
7. Update documentation.
8. Record evidence.

Preserve at minimum the functionality covered by the reported 67 regression groups and 1,074 assertions, subject to verifying the current repository.

Add regression tests for every confirmed bug fixed.

Maintain compatibility for:

- Existing workflows.
- Existing settings.
- Existing provider configuration.
- Existing notch customization.
- Existing keyboard shortcuts.
- Existing command syntax.
- Existing browser extension contracts where feasible.

Use versioned migrations when compatibility requires schema changes.

Do not silently discard user data.

---

# 21. Performance engineering

Establish actual baseline measurements before optimization.

Proposed engineering targets:

| Metric | Target |
|---|---|
| Idle CPU usage | Under 1% under defined idle conditions |
| Idle memory | Aim for under 100 MB for the core application |
| Cold startup | Under 2 seconds on reference hardware |
| Local command dispatch | Under 200 ms |
| Voice endpoint processing overhead | Under 500 ms where feasible |
| Tested deterministic command success | Above 99% |
| Crash-free sessions | Target above 99.9% when sufficient evidence exists |

These are targets, not guaranteed release claims.

Define reference hardware, macOS version, workload and measurement methodology.

Measure:

- CPU.
- Resident memory.
- Helper-process memory.
- Energy impact.
- Startup latency.
- Voice latency.
- Model response latency.
- Action execution latency.
- Browser bridge latency.
- UI responsiveness.

Optimize:

- Idle polling.
- Audio resource management.
- Screenshot processing.
- Model context size.
- Background indexing.
- Network retries.
- SwiftUI rendering.
- Task concurrency.

Do not sacrifice reliability or privacy merely to reach a benchmark.

---

# 22. Observability and diagnostics

Implement structured, redacted diagnostic events.

Include:

- Task identifiers.
- Action identifiers.
- State transitions.
- Execution duration.
- Error category.
- Provider status.
- Permission state.
- Verification status.

Provide:

- Local diagnostics viewer.
- User-controlled diagnostic export.
- Crash recovery information.
- Connection health indicators.
- Voice diagnostics.
- Browser bridge diagnostics.
- Update diagnostics.

Do not log full prompts, private documents, credentials or raw screen content by default.

---

# 23. Continuous integration

Improve or create CI workflows appropriate to the repository.

CI should perform:

- Source formatting checks.
- Static analysis.
- Swift compilation.
- Core regression tests.
- Browser regression tests.
- Security contract tests.
- Dependency checks.
- Release metadata validation.
- Artifact generation.
- Checksum generation.

Use macOS runners where required.

Separate ordinary CI from credential-dependent signing and notarization.

Protect release credentials.

Do not expose secrets to untrusted pull request workflows.

Release jobs must fail when mandatory verification fails.

---

# 24. Release gates

Every milestone must satisfy its applicable release gates.

## Gate A — Build

- All required targets compile.
- No unexplained new critical warnings.
- Application launches on supported test hardware.

## Gate B — Regression

- Existing applicable tests pass.
- New functionality has tests.
- Confirmed bugs have regression coverage.

## Gate C — Security

- No known unresolved critical security regressions.
- Action policies are enforced.
- Sensitive data is protected.
- New permissions are justified.

## Gate D — Compatibility

- Existing settings migrate.
- Existing workflows remain usable.
- Upgrade behavior is tested.

## Gate E — Documentation

- Changelog updated.
- Architecture documentation updated.
- Known limitations documented.
- New features documented.

## Gate F — Distribution

- Version metadata consistent.
- Artifacts generated.
- Checksums verified.
- Signing status verified.
- Notarization status verified when required and available.
- Update metadata verified.

## Gate G — Manual validation

- Required hardware and live integration scenarios completed or explicitly marked pending.
- Production release blockers remain visible.

Do not classify an unsigned or insufficiently validated developer preview as production-ready.

---

# 25. Implementation priority

Follow this sequence:

### P0 — Foundation

- Repository audit.
- Baseline tests.
- Voice reliability.
- Permission continuity.
- Signing and notarization preparation.
- Release versioning.
- Secure updates.
- Architecture refactoring.
- Security policy enforcement.
- Regression protection.

### P1 — Core intelligence

- Intent router.
- Model router.
- Context engine.
- Memory engine.
- Task lifecycle.
- Typed action registry.
- Planning engine.
- Verification engine.
- Recovery engine.
- Autonomous computer use.
- Developer workspace.

### P2 — Extensibility

- Visual workflow builder.
- Demonstration recording.
- Trigger engine.
- MCP.
- Plugin SDK.
- Additional integrations.
- Multi-agent orchestration.
- Semantic search.

### P3 — Advanced experience

- Proactive assistance.
- Advanced real-time voice.
- Expanded plugin ecosystem.
- Additional notch modules.
- Production polish.

Do not prioritize impressive demonstrations over core reliability.

---

# 26. Autonomous implementation procedure

For every implementation milestone:

1. Inspect relevant existing code.
2. Identify dependencies and compatibility constraints.
3. Define concrete acceptance criteria.
4. Add or update tests.
5. Implement production code.
6. Integrate with existing UI where appropriate.
7. Run targeted tests.
8. Run applicable full regressions.
9. Fix discovered issues.
10. Perform security review.
11. Update documentation.
12. Record implementation evidence.
13. Prepare the appropriate release candidate.
14. Proceed to the next independent milestone when gates are satisfied.

Use small, coherent changes.

Avoid mixing unrelated architectural changes into one large patch.

If Git commits are authorized, use meaningful commit messages and keep changes logically separated.

Do not push, publish or tag releases without authorization.

If context or execution limits prevent completion, update the persistent implementation status before stopping.

A future Codex session must be able to resume without reconstructing the entire project history.

---

# 27. Persistent implementation tracking

Maintain `docs/IMPLEMENTATION_STATUS.md` throughout the project.

Use a structure similar to:

```text
Current milestone:
Current repository commit:
Baseline version:
Target version:

Completed:
In progress:
Pending:
Blocked:

Files modified:
Tests added:
Tests executed:
Test results:

Security findings:
Performance measurements:
Manual validation required:
Known limitations:

Next concrete implementation task:
```

For every feature, track:

- Not started.
- In progress.
- Implemented.
- Automatically verified.
- Manually verified.
- Blocked.
- Released.

Do not confuse implemented with verified.

Do not confuse verified with released.

---

# 28. Final milestone reporting format

At the end of each milestone, provide a structured engineering report containing:

## Executive summary

Describe what changed and why.

## Implementation

List actual implemented functionality.

## Architecture

Describe new or modified components and important design decisions.

## Files

Identify important files created or modified.

## Verification

Report actual commands executed and their outcomes.

Include:

- Build results.
- Test counts.
- Passed tests.
- Failed tests.
- Skipped tests.
- Manual tests.
- Performance measurements.

## Security

Describe:

- New security boundaries.
- Fixed vulnerabilities.
- Approval changes.
- Remaining risks.

## Release

Include:

- Version.
- Build number.
- Git commit.
- Artifact paths.
- Artifact sizes.
- Checksums.
- Signing status.
- Notarization status.
- Update readiness.

## Blockers

Identify unavailable credentials, hardware, accounts or other dependencies.

## Next milestone

State the next concrete implementation tasks.

Never fabricate any value in this report.

---

# 29. Definition of done

Newtv1 is considered production-ready only when:

- Existing functionality is preserved.
- Voice behavior is reliable across documented test scenarios.
- Installation and upgrades are dependable.
- Signing and notarization are verified.
- Permission management is understandable.
- AI actions are typed and validated.
- Sensitive actions require appropriate approval.
- Multi-step tasks support cancellation and verification.
- Recovery does not cause duplicate consequential actions.
- Provider failures are handled gracefully.
- Memory and context sharing are user-controlled.
- Browser automation respects security boundaries.
- Workflows are validated and bounded.
- Developer integrations are authorized and isolated.
- Plugins and MCP tools cannot bypass central policies.
- Notch behavior remains minimal and responsive.
- Regression tests pass.
- Security tests pass.
- Required manual validation is complete.
- Documentation reflects actual functionality.
- Release artifacts are verified.
- Remaining limitations are clearly disclosed.

---

# 30. Begin implementation now

Start by inspecting the current repository and establishing the actual baseline.

Immediately proceed with Phase 1 implementation.

Do not merely respond with a proposed architecture.

Do not ask unnecessary questions when the repository can provide the answer.

Make reasonable, reversible engineering decisions and document them.

When external approval or credentials are essential, identify the blocker and continue with independent work.

Implement the highest-priority reliability improvements first.

Preserve the existing minimal interface and native macOS identity.

Continue through subsequent milestones in dependency order as verification gates permit.

The ultimate objective is a secure, dependable, extensible, intelligent macOS operating layer that can understand objectives, perform authorized work, verify results and recover safely.

**Build real functionality. Test everything. Preserve what works. Never fake completion.**
