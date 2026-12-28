# Architecture

The existing Swift package is retained. Newtv1Core holds deterministic contracts; Newtv1 owns MainActor UI and OS side effects; BrowserHost and ScreenReader isolate native messaging and OCR. AppModel still orchestrates requests; Automation executes typed Actions. Existing workflow resolution, review and provider validation remain authoritative.

## First extraction

VoiceRequestLifecycle is a pure Sendable value owned by SpeechController on MainActor. States: idle, authorizing, listening, transcribing, delivered, cancelled. A session UUID authorizes transitions and a claim can succeed only once per utterance. Continuous capture explicitly re-arms the current session. Stop invalidates the session before cancelling capture/providers. Native recognition additionally retains per-segment generation checks; cloud callbacks validate the outer request token. No prompt, transcript or raw audio is stored by the lifecycle.

## Application services

ApplicationServices.swift separates credential resolution, workflow replacement and expansion, task creation, restart recovery, action dispatch and undo storage. AppModel still owns published state and coordinates approval, planning and progress. Undo records successful steps only. Cancellation is checked after asynchronous inverse capture and before dispatch. Persisted task and workflow formats are unchanged.

PermissionHealth centralizes voice and control status, screen and control prompts, Finder preflight, browser freshness, and a session-level folder outcome. Calendar and notification stores still execute feature-specific requests. A single Finder check cannot establish access to every app.

SpeechController observes workspace sleep, polls selected input and permissions every half second during active sessions and rechecks before delivery. A change cancels the request. If the input changes and returns between polls the change may be missed. Cloud capture creates a fresh generation per segment. Voice diagnostics keep twelve mode/outcome/duration entries in memory.

UpdateCenter owns channel preferences and scheduling independently of view lifetime. SignedUpdate validates detached signatures, build progression, platform and installer bytes. See DISTRIBUTION.md for the publisher process.
