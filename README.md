# Newtv1

**0.14.2 (28) is a local developer preview.** Start a fresh request after a microphone change or sleep. See [implementation status](docs/IMPLEMENTATION_STATUS.md), [voice acceptance](docs/VOICE_ACCEPTANCE.md), and [distribution](docs/DISTRIBUTION.md).

The main workspace uses a neutral monochrome palette and a single Home composer. Switch Command, Talk, Guide, Dictate or Agent through the compact mode menu; voice and typed requests keep their existing behavior and review rules. Home, Tasks, Workflows and Notch Studio stay prominent, while every other page is available under More tools or ⌘K search. Example requests fill the composer without executing, recent activity shows the last three requests, and screen/guided controls remain collapsed until needed. Settings and the Command library stay pinned at the bottom of the sidebar.

**Hardware black** is the minimal appearance: a fully opaque black surface attached to the top bezel, no glass, colored chrome, border or idle glow, and a resting footprint only 24 points wider than the hardware camera cutout. The camera cutout itself cannot display content. Answers expand immediately beneath it while remaining centered and attached. Hover expands after a 0.3-second delay; automatic execution expansion and the default waveform are disabled; explicit talk/review controls remain available. Timers and other modules stay in the activities menu instead of automatically replacing the minimal voice view. Notch Studio preserves all customization and provides **Restore previous appearance** for the one-time migration backup. The new profile field defaults off when importing older profiles.

The focused notch keeps one status heading, the current transcript/answer, and one full-width action. The ellipsis menu holds pinning, activities, quick actions, workspace access and customization. Idle shortcut rows, the target-app badge and nested voice-card decoration are removed. Expanded geometry reserves room for controls with no scrolling; the nonactivating panel accepts keyboard focus for in-notch text correction.

## Finding your way around

**Home** brings voice settings, core permissions and notch customization together above the conversation. The sidebar keeps Workspace and Personalize visible, with secondary utilities and integrations under **More tools**; opening a tool expands that group automatically. All pages remain available through search. Press **⌘K** to search pages and settings by task words such as “microphone”, “models”, “updates”, “clipboard” or “permissions”; press Return to open the first matching settings category or page. The header's **Back/Forward** buttons (⌘[ / ⌘]) retain up to 30 page visits for the window session. Navigation never runs commands or changes permissions.

## Direct commands and new controls

Explicit interactive AI requests for opening apps, arranging windows, volume, appearance, scrolling and local filename search now run without an additional Newtv1 review. For example, “please open Safari” can be translated and run directly. macOS privacy grants still apply; the app cannot grant them itself. Other model actions, scheduled/resumed tasks, screen-guided actions, communications, file actions and shell commands retain their existing review behavior. AI shell plans remain rejected.

- **Correct speech in the notch:** choose “Correct last voice request”, edit the captured sentence, then run it. No command is executed while editing.
- **Media source selection:** Now Playing → Playback options offers Automatic or any currently detected Spotify, Music, VLC or connected browser source. The choice applies to notch playback controls and lasts for the session. Voice media routing retains its separate active-source behavior.
- **Teach a command task:** say `teach task NAME`, run supported local commands, then `save taught task`. Successful commands are recorded as workflow lines (up to 20); run with `run NAME`. `cancel teaching` discards the recording. This is command teaching, not raw mouse recording. Inspect the saved workflow; transcripts containing sensitive text are stored locally if deliberately recorded.
- **Undo:** `undo last task` or the island menu restores captured window bounds, direct output-volume/mute settings, appearance and eligible same-filesystem regular-file moves/renames, in reverse order. File undo refuses changed files and occupied original paths. Other steps are not rolled back; closed windows, copies, Trash, cross-volume moves and external app effects are not covered. Undo is session-only, best effort and single-use; failures stop restoration.
- **Screen context:** `summarize this`, `rewrite this`, and `explain this error` prepare a screenshot and question using the existing preview-and-share flow. No selected-text extraction or automatic background sharing is implied.
- **Follow-ups:** `move it to the other display` works after an app/window task; `use Firefox instead` opens a replacement app after an app-opening task. They use the current target app and do not replay the previous task's other steps. Answer follow-ups continue using existing conversation history.
- **Offline voice:** `enable offline mode` selects Command mode, disables cloud AI/network speech and automatic cloud transcription, and enables the local Ollama planner. Apple on-device speech and an already installed Ollama model are required. This changes Newtv1's request routing; it does not disconnect other apps from the internet or install models.
- **Updates** in Settings → Advanced offers manual and optional daily checks. Stable is the default. Downloads require a publisher key, signed manifest and matching installer. Installation is manual.

The notch prioritizes new errors, review requests and microphone startup over previous answers. Its primary button offers **Review request** or **Stop task** when appropriate. Hold-to-talk hints explicitly say to release ⌥ Space; pause-to-send mode displays your configured pause duration. **Retry last voice request** is available in the notch after an error, uses the existing captured transcript, and retains normal action reviews. Hover to inspect the transcript before retrying. It never retries automatically. Notch answer pages preserve Unicode and citation links, prefer word boundaries, and show **Copied ✓** after a successful copy.

A native macOS voice control app built with SwiftUI, Speech, Accessibility, and Quartz. No JavaScript runtime, cloud account, or API key required for the built-in commands.

Version **0.13.2** prevents duplicate app sessions. Opening another development, installed or DMG copy activates the running copy instead of registering a second voice shortcut. A per-user process lock is acquired before services start and released automatically on exit or crash. Quit the running version before launching an updated build.

Version **0.13.1** improves Apple speech capture: recognition is attached before microphone audio arrives, word audio timestamps can rescue quiet speech missed by classification, and a stalled final result gets one bounded second pass over temporary local WAV files. Sound classifications cannot extend the timer over digital silence. The pause clock uses monotonic tasks instead of window run-loop timers, microphone UI updates are bounded, and installed voices/languages are cached. Audio stays on this Mac unless Apple network recognition was explicitly enabled. Temporary recordings are removed when the request completes or is cancelled. Failed or incomplete recognition is never automatically executed. **Settings → Voice → Voice check** shows the active microphone, input level and recognized sentence without running commands. **Check recognition engine** uses generated local audio without opening the microphone. Turn **Keep listening for more requests** off for one request followed by microphone shutdown after the configured pause (normally two seconds).

## Workspace

**Settings → Access → Permission health center** checks Mac control, microphone, speech recognition, Screen Recording, camera, Calendar read access, and notification authorization without requesting new grants. It shows the running bundle path, version, signing type and code hash, detects disk-image launches, and compares the signature/path with a locally recorded baseline. First inspection records a baseline; later changes remain flagged until you choose **Record this version as baseline**. This acknowledges a change rather than repairing or granting access. Use **Refresh** after changing System Settings.

Optional camera, Calendar, and notification access are labeled separately. Automation permissions are per target app and have a Settings shortcut. Keychain access is not probed: the health check never reads saved keys or provokes a credential prompt. Granted status reflects the OS authorization API, not a completed end-to-end operation. Development signatures can change on rebuild; the center explains when renewed privacy or Keychain approval may be needed.

The focused notch includes visible live-activity switches, target-app and execution feedback, quick controls at rest, and a seekable Spotify/Music timeline with elapsed and remaining time. It continues to show one activity without a scrolling dashboard. Playback seeking needs the player's Automation permission.

Use `move window to next display` / `move window to previous display` to center the focused window on another monitor. `next space` and `previous space` use the Mac's configured Control-arrow shortcuts. `save workspace coding` records one window per running app; `restore workspace coding` applies those bounds to currently running apps after review, fitting windows onto an available screen if the original display was disconnected. It stores app identifiers and bounds locally, not document titles. Up to 20 layouts are supported. Closed apps are skipped.

`find files named report` searches Spotlight's local home-folder index and reveals up to 20 matches in Finder. Results depend on indexing and file permissions. Direct local commands also work in Talk mode. Message text containing “then” stays literal, and relative alarm durations reject overflow or trailing words.

File actions require review: `copy file ~/Documents/report.pdf to ~/Desktop/report-copy.pdf`, `move file ~/Downloads/report.pdf to ~/Documents/report.pdf`, `rename file ~/Documents/report.pdf to final-report.pdf`, and `trash file ~/Downloads/old-report.pdf`. Copy/move destinations are complete paths including the filename. Existing destinations are never overwritten. Trash uses Finder's recoverable Trash; relative paths, root, and the home folder itself are rejected. File permissions still apply. Filesystem operations run off the main thread; a submitted copy or move may finish after Stop and is never retried automatically.

Open **Set up features** in the sidebar or **Settings → Setup** for shortcuts to permissions, AI providers, screen reading, browser integration, connected services, workflows, local AI, and memory preferences. Status labels describe configuration or permission grants, not verified service availability. Newt runs and builds independently of Ultharness.

Version 0.11 brings a consistent charcoal-and-mint workspace, clearer typography, shared buttons and focused text fields, grouped navigation with page search, and pinned Settings and Command library controls. **Newt** is the main voice and text workspace, with compact mode selection and suggestions that fill a draft. Utilities use an adaptive card grid; task conversations and advanced browser setup expand when needed. Notch Studio retains your chosen notch colors and live preview.

**Settings** is split into **Voice**, **AI**, **Access**, **Privacy**, and **Advanced**. Conversation memory is under Privacy; pause duration, language, playback, and wake phrases are under Voice. Page and settings-tab changes return the content to the top. Workflow and command-review dialogs share the same visual style. This release preserves saved workflows, provider credentials, permission requirements, and the two-second speech endpoint.

## System Controls

Open **System Controls** in the sidebar. Its native controls and direct voice commands use the same typed actions, work in workflows, and appear in reviewed AI plans.

| Control | Example commands |
| --- | --- |
| Appearance and Dock | `dark mode`, `light mode`, `toggle appearance`, `hide dock`, `show dock` |
| Wi-Fi power | `wifi on`, `wifi off` |
| Audio routing | `audio output MacBook Pro Speakers`, `audio input USB Microphone` |
| Levels and microphone | `volume up`, `volume down five percent`, `microphone volume fifty`, `mute microphone`, `unmute microphone` |
| Display and playback | `brightness up`, `brightness down three steps`, `sleep display`, `play pause`, `next track`, `previous track` |
| Timed keep-awake | `keep awake for thirty minutes`, `allow sleep` |
| Window quarters | `top left quarter`, `top right quarter`, `bottom left quarter`, `bottom right quarter` |
| Settings shortcuts | `open displays settings`, `open sound settings`, `open wifi settings`, `open bluetooth settings` |

Wi-Fi off and display sleep require review. Device names must match exactly and uniquely; the device picker uses stable IDs. Microphone mute uses hardware mute when available, otherwise zero input gain with an in-memory restore level. A device can reject gain or mute changes; the app reports that limitation. Use the microphone button to unmute when Newt cannot hear you. Brightness keys require a compatible display, media keys target macOS’s active player, and both need Mac control permission. Their actual effects need inspection. Appearance and Dock changes use System Events Automation permission. Opening Bluetooth settings does not toggle Bluetooth.

Keep-awake sessions last 1–180 minutes and prevent idle system sleep, while display sleep, manual sleep, lid closure and system power policies still apply. Timeout, Stop All, or quitting releases Newtv1’s assertion. These new system actions remain review-only for scheduled routines. Quarter-window commands use the display’s available frame, with existing verification reporting when an app enforces a larger minimum size. No new command runs an arbitrary shell script.

### Screen access

**System Controls → What’s on your screen** shows Screen Recording permission, display selection, a local preview and local text extraction. `read my screen` captures a fresh image and reads text locally. `what is on my screen` opens a preview and a question draft. `ask about my screen Where is Save?` fills a question about a fresh preview. `discard screen` removes the current preview and local text.

Screen Recording is a macOS grant and must be enabled for the current app copy. Captures exclude Newtv1’s own windows, remain in memory, and expire after two minutes. Local OCR uses Apple Vision with automatic language detection and bounded image/text sizes. It runs in a separate CPU reader process with private pipes and a 30-second deadline so a recognition failure cannot terminate the workspace. Click **Share once with PROVIDER** to send the displayed screenshot and question for a visual answer. That approval is consumed once; provider and model are fixed for the request. Screen contents are treated as untrusted data by the visual guide. No background screen stream or automatic screenshot upload is enabled.

## ChatGPT account connection (0.13)

Choose **Settings → AI → Provider → ChatGPT account**, then **Continue with ChatGPT**. Newtv1 opens OpenAI’s browser authorization page, where you choose the account/workspace and approve plan usage. Eligible local-app access depends on your ChatGPT plan and OpenAI’s availability. It does not import your ChatGPT conversations. The existing Gemini/OpenAI API options remain available.

After sign-in, Newtv1 lists the models returned for that account. Choose one, enable AI questions and actions, and use it for answers, web search where permitted, reviewed action plans, browser plans, diagrams, routine proposals, and screenshots you explicitly share once. API-key billing and ChatGPT-plan limits remain separate. Manage the app’s allowance under **ChatGPT Settings → Usage**.

The connection uses a stable per-installation host ID, loopback-only callback, state, nonce and PKCE. It verifies the ID token’s RSA signature, issuer, audience, nonce and expiration before selecting the account. Registrations remain separate even when emails match. Session tokens are stored in macOS Keychain, refreshed serially near expiry, and never included in the app or DMG. Reconnect retains the issued client registration; signing out attempts remote refresh-token revocation before clearing tokens locally, with an explicit message if remote revocation was not confirmed.

Responses use the documented streaming contract and are accepted only after a completed terminal response. Text and refusal events are reconstructed when the terminal envelope omits message bodies. An interrupted stream, refusal, plan-limit failure, or invalid model cannot become an executable partial plan. This route does not support audio transcription, hosted computer-use, or automatic access to ChatGPT chats. Voice commands use Apple recognition; choose an API provider if you need cloud transcription. Newtv1’s local action reviews and screen-sharing controls still apply.

Implementation references: [OpenAI local-app sign-in](https://developers.openai.com/siwc/token-sharing-open-source), [account and session lifecycle](https://developers.openai.com/siwc/token-sharing-open-source/profiles-and-sessions), [models and inference](https://developers.openai.com/siwc/token-sharing-open-source/models-and-inference), and [preview limitations](https://developers.openai.com/siwc/token-sharing-open-source/preview-limitations).

## Companion modes

Open **Newt** from the sidebar or notch window button. Its mode selector and the notch's mode menu share the same selection:

| Mode | Behavior |
| --- | --- |
| Command | Direct local commands and workflows |
| Talk | Questions, cited web answers, and contextual follow-ups |
| Guide | Capture, preview, approve sharing once, and ask about the screen |
| Dictate | Insert recognized speech into the last active app's focused field |
| Agent | Translate a task into a reviewed plan and show execution in Tasks |

**Settings → Voice** has recognition language, vocabulary, push-to-talk, installed Mac voices, and playback speed. Local memory is under **Settings → Privacy**. The normal listening button captures one request: speak naturally, then pause for **two seconds**. Newt closes the microphone, finalizes transcription, and submits the request. Apple SoundAnalysis detects speech locally in both Apple and cloud recording modes; steady noise does not keep the acoustic timer running, and late transcript updates do not restart it. The notch shows transcription separately from active microphone capture. Cloud transcription adds provider processing time after the microphone stops. Settings includes a 0.6–3 second pause control, with 2 seconds as the default. Version 0.10.1 resets the pause to 2 seconds and turns off continuous listening and hold-to-talk once on upgrade. You can change these again afterward. Hold-to-talk uses Option–Space and sends on release without a wake phrase. Enable Keep listening for more requests for continuous wake-phrase operation. Continuous Dictate inserts text after each pause; say “Newt, stop dictation” (or your custom phrase) to end it. Switch to the destination field before starting.

Spoken replies are opt-in. Recognition pauses during playback and resumes only if it was already listening. Starting to talk interrupts playback. Languages and on-device availability depend on Apple; network recognition remains separately opt-in. This is not a streaming audio-to-audio service.

### Screen context and guidance

Manual capture requires macOS 14+ and Screen Recording permission. Choose a display and **Capture preview**, review it, then use **Share once with PROVIDER** for a visual answer. Newtv1 excludes its own windows. Previews stay in memory for up to two minutes and are dropped after an analysis request. **Read screen text locally** uses Apple Vision without an API request.

Guide answers can include up to eight validated rectangles. **Show highlights** draws numbered, click-through marks for 15 seconds. They do not click or type. Capture again when the layout changes. **Hide highlights**, `Newt, hide guide`, switching target apps, and Stop remove the marks.

### Tasks and conversation history

Agent tasks show a goal, approval state, proposed steps, progress, and result. Plans execute one at a time and stop on the first error. During agent-driven Mac control, Escape or physical mouse input cancels execution; completed actions are not rolled back. Follow-ups in Tasks retain the original goal and recent conversation. Opt in to fresh control labels to continue a paused guided task in another eight-observation batch. Local memory optionally retains task conversations across launches.

Up to 30 question/answer pairs stay in memory, and recent text supplies follow-up context. **Remember conversations on this Mac** optionally writes text history to `~/Library/Application Support/Newtv1/conversations.json` with owner-only file permissions. Screenshots and keys are excluded. Disabling memory stops loading/saving; **Clear conversation history** removes previously saved text after confirmation.

Read the [HeyClicky review](docs/HEYCLICKY_REVIEW.md) for the public-site research, feature map, privacy comparison, gaps, and acceptance milestones. Complete parity and measured superiority are not claimed.

Newtv1 lives at the MacBook notch. It starts as an accessory app with no Dock icon or dashboard window. Hover over the notch to expand it; move away to collapse it. Click the sparkle or pin button to keep the controls expanded. The compact wings show microphone and execution status without placing controls behind the camera. The default Dynamic Island stays compact at rest and expands into one focused activity. The activities menu opens every enabled module. The optional horizontal layout wraps modules into rows above listening controls without scrolling. The expanded panel includes live transcription, listening, Stop, and a command-center button. Closing the command center leaves the notch running.

## Browser tasks and routines (0.7)

Reload the unpacked extension after upgrading. Click **Connect this tab**, then open **Browser** in Newtv1, inspect the text/control preview, enable sharing with your selected AI provider and describe a task. Every click, text replacement, selection, scroll or Back action is reviewed. Newt observes again after execution. Changed documents, stale control revisions and expired commands are rejected; missing receipts never cause automatic mutation replay. Passwords, frames and arbitrary scripts are unavailable. File attachments require choosing one file up to 20 MB and approving the displayed website in Newtv1; sites may upload immediately. File bytes are not sent to the AI provider. Crossing to a different website requires reconnecting. Browser task goals and recent observations support follow-ups and opt-in local history. After restarting, reconnect a tab and explicitly continue. Upload bytes and permission grants are excluded from history. Optional inspection continuation runs observe/scroll actions automatically; clicks, edits and uploads retain review.

Say **“browser …”** to open a task draft, or **“schedule …” / “every …”** to preview a routine. Routines supports creating, updating, pausing, resuming and removing schedules from a sentence. Review the commands, local date/time and recurrence before saving. Weekly routines can select several weekdays. Saving never runs the task immediately; due occurrences wait for review while Newtv1 is open. Settings includes saved response-style preferences for answers and task planning.

Full parity remains incomplete: fully unattended agents, multi-account service management, production account registration and signed automatic updates require further work or external setup. Browser action code has regression coverage; installed-extension/account end-to-end validation remains pending.

## Notch Studio

Open **Notch Studio** in the command-center sidebar, use the sliders button in the expanded notch, or choose **Customize Notch** in the menu-bar menu. Changes are saved locally and applied to the real panel immediately. The live preview shows the same module content and chosen finish.

- **Five presets:** Default, Minimal, Studio, Focus, and Island.
- **Appearance:** choose black, a tinted gradient, or glass; pick any accent color; adjust opacity, border strength, corner radius, microphone waveform, and module spacing.
- **Layout:** attach to the hardware notch or use a floating island; select a display; choose a full-width horizontal bar or vertical panel, adjust bar height or custom width, resting wing width, floating gap and horizontal offset. Camera clearance and screen boundaries are enforced. A disconnected display falls back to an available display.
- **Wing actions:** independently assign microphone, expand/pin, Brain, command center, numbered controls, screenshot, or clock.
- **Sections:** show, hide, and reorder Voice, Shortcuts, Workflows, Activity, Clock, Timer, and Notes. Move sections with the up/down buttons. Listening, Stop, customization, and command-center controls stay available even with all sections hidden.
- **Quick buttons:** create, edit, reorder, and remove up to eight named buttons using SF Symbols and supported commands. Workflow buttons resolve against your saved workflows. Risky commands keep their normal approval sheet; importing a profile never executes its commands.
- **Behavior:** set hover activation and closing delays, expansion for listening/execution/errors, pinning on the next launch, and animation. macOS Reduce Motion is respected.
- **Motion:** the status point breathes gently at rest, sends out audio-responsive ripples while listening, and shows orbiting trails while working. The command-center orb uses the same visual language. The notch expands over 420 ms and closes over 260 ms, with its native window and contents resizing together; interrupted transitions continue from their current frame. Turn motion off in Behavior, or use macOS Reduce Motion for a static indicator and immediate resizing. Appearance includes a status-motion preview that needs no microphone or API access.
- **Profiles:** export or import versioned JSON through the Profiles menu. Profiles include notch appearance, layout, behavior, sections, and custom button commands. They exclude API keys, scratchpad notes, saved workflows, and question history. Review imported button commands in Modules before using them. Profiles are limited to 128 KB and imported values are normalized to valid bounds.

The Timer section offers 5-, 15-, and 25-minute session timers. Timed voice reminders and alarms use persistent Newtv1 alerts delivered through macOS notifications. Undated reminders still use the Reminders app. Messages and calls require review. Media commands target the running Music or Spotify player; `play song …` opens a Spotify search. The Clock follows your Mac's local time. Scratchpad text is autosaved locally.

### Reminders and alarms

Say `remind me tomorrow at 7 am to call Dad`, `remind me to exercise every day at 6 pm`, or `remind me every weekday at 9 am to start work`. `set an alarm tomorrow at 7 am called Morning` creates a named alarm; `set an alarm for ten minutes` creates an alert named Alarm. Bare clock hours use the 24-hour clock: 7 means 07:00. The review shows the resolved date, time zone, and recurrence before anything is scheduled. Past times, invalid hours, and unsupported durations are rejected. Repetition follows the stored time zone across daylight-saving changes.

`show alerts` opens **Utilities → Reminders & alarms**. The Timer activity in the notch shows two saved alerts with Snooze and Cancel controls. Scheduling enables this module if hidden; it can be hidden again in Notch Studio. Say `snooze reminder call Dad for ten minutes` or `cancel reminder call Dad`; names must match exactly. All changes require review. Snoozing a repeating reminder adds a one-time alert and retains its regular schedule. Cancel removes that reminder's pending and delivered notifications, including its snooze.

Up to ten alerts are saved locally across launches. macOS receives the notification schedule and does not need Newtv1 to stay open. Allow Newtv1 in Notifications when prompted. Focus, notification settings, sound settings, and Mac sleep affect delivery; this is a notification reminder, not a wake-from-sleep alarm clock. Newtv1 timed alerts do not sync to Apple Reminders or Calendar. Older reminders and Calendar alarm events created by previous versions remain in those apps and are managed there. Expired one-time alerts stay visible for snoozing or cancellation; cancellation frees a saved-alert slot.

The modular customization approach takes inspiration from [Vorssaint's Dynamic Island](https://github.com/vorssaint/vorssaint-utils). Newtv1's configuration model, profile format, panel implementation, and editor are original to this project; the external toolkit is not installed or bundled.

The panel uses [NSScreen safe-area and auxiliary-area geometry](https://developer.apple.com/documentation/appkit/nsscreen/auxiliarytoprightarea-gr2n) and follows the built-in notched display when available. Reconnecting displays recalculates placement. A display without a camera cutout gets a top-center island. The panel joins desktop Spaces and uses the full-screen auxiliary window behavior; system-owned screens such as the lock screen remain outside its control.

Newtv1 is a working first implementation, not a kernel extension or a claim of superiority to commercial voice assistants. Its control comes from macOS permissions. It does not bypass System Integrity Protection, control secure password fields, or guarantee access to every app.

## Build and open

Microphone, speech recognition, camera, and notifications now check the existing macOS authorization before requesting access. Denied grants direct you to Settings rather than requesting again. Reopening an unchanged signed app should retain its grants. Ad hoc builds have a hash-based identity, so replacing the executable after development changes can require approval again; a stable Apple Development or Developer ID certificate is needed to address that across builds. Install the DMG app into Applications and run that copy consistently instead of running it from the mounted image. The DMG preserves the existing signature without re-signing.

Requires an Apple silicon or Intel Mac running macOS 13+, and the Xcode command line tools with Swift 5.9+.

```sh
bash scripts/build-app.sh
open dist/Newtv1.app
```

The build script produces an ad hoc signed application bundle. Launch the `.app`, rather than `swift run`, so macOS associates microphone and speech permissions with Newtv1. You can move the bundle to Applications manually. For a consistent identity across rebuilds, set `NEWTV1_SIGN_IDENTITY` to your Apple signing identity. Distribution to other Macs requires Developer ID signing and notarization.

To build a faster development bundle:

```sh
bash scripts/build-app.sh debug
```

### DMG installer

```sh
bash scripts/build-dmg.sh
```

This builds the release app and creates `dist/Newtv1-VERSION-ARCH.dmg` with a SHA-256 checksum beside it. Use `bash scripts/build-dmg.sh --skip-build` to package an existing verified `dist/Newtv1.app` without rebuilding or changing its signature. The image includes the app, an Applications shortcut, installation instructions, and optional browser integration files. The packager verifies the disk-image checksum, mounts it read-only, checks the bundled app signature and file contents, then ejects it.

Open the DMG and drag **Newtv1.app** to **Applications**. Quit any copy running directly from the DMG before opening the installed copy, so multiple versions do not compete for the microphone and shortcut. Copy optional browser integration files to a permanent location before loading the extension; setup instructions are included under Extras. Keys, credentials, conversations, and personal preferences are not packaged. The current `Newtv1-0.13.1-arm64.dmg` is an Apple Silicon development build, not Apple-notarized. The packaging script uses the architecture and version of the supplied app; public releases still require Developer ID signing and notarization.

## First run

1. Open Newtv1. Hover over the notch, then choose **Set up Accessibility**, or open **Settings** from the menu-bar icon. Turn on Newtv1 in macOS System Settings. If necessary, add `dist/Newtv1.app` with the `+` button.
2. Click **Start listening**. Allow the Microphone and Speech Recognition prompts. Recognition defaults to on-device English (`en-US`); it will stop with an explanation if the recognizer cannot run on-device. You can explicitly enable Apple network recognition in Settings.
3. Switch to the app you want to control. Hold **Option–Space**, speak, then release to submit the request. No wake phrase is needed. Hold-to-talk is enabled once on upgrade; the Voice setting can restore toggle mode.
4. Say **“Newt, show numbers”**, pause, then **“Newt, click twelve”**. Or say **“Newt, open Safari then left half”**. Default wake phrases are “Newt”, “New”, “Hey Newt”, and “Hey New”. `Newtv1` is the app name, not a wake phrase. Set an optional custom phrase in Settings; it replaces the defaults and also accepts “Hey” before it. Clearing the field restores Newt/New. Changing the phrase stops recognition so it can restart with updated vocabulary.

The renamed app has a new bundle identity, `dev.newtv1.mac`, so macOS may ask you to grant its privacy permissions again. Previous saved workflows and preferences are copied from the original development app’s defaults on first launch. Quit the old development app before using Option–Space in Newtv1 so both versions do not compete for the same shortcut.

### Mac control permission already on, but commands still fail

On macOS 27, the permission pane is **Privacy & Security → Device Control and Data Access**; older macOS versions call it **Accessibility**. The app's Settings page shows the detected pane name, running version, and exact application path. The version is also visible in the sidebar.

If the app still reports no access while its switch is on, quit Newtv1, remove the old Newtv1 entry from that pane, add the exact `.app` displayed in Newtv1 Settings, turn it on, and reopen it. Grant the permission to Newtv1 rather than the old development app. macOS may ask you to authenticate this change. The app cannot grant itself access.

This project uses an ad hoc development signature when `NEWTV1_SIGN_IDENTITY` is unset. Rebuilding changes the app's signed identity and may invalidate a previous privacy grant. A stable Apple signing identity is the intended path for daily-use builds. The build script reports when it used development signing.

Newtv1 checks whether an entire expanded command plan needs Mac control access **before executing its first step**. A blocked workflow opens setup instead of launching apps and then failing on its first window action. A pending request can be retried manually after access is detected; granting access does not execute it automatically. Stopping or quitting the app discards the waiting request.

Listening starts manually. Single-request capture accepts speech directly, waits for quiet audio and a stable transcript, finalizes recognition, then stops the microphone and submits once. Continuous listening applies the configured wake phrase. Local recognition preserves text across recognition segments. Cloud recording retains bounded segments and transcribes them together after you finish. Initial silence stops capture after 12 seconds. Requests have a three-minute recording limit, which shows an error before executing an incomplete request. Microphone power guides pause detection and can be affected by background voices or noise.

**Option–Space** defaults to hold-to-talk: capture continues through pauses while held, and release stops capture and finalizes one request. If release happens during microphone startup, finalization runs as soon as startup completes. Transcription may take a moment after release. Requests that normally require review still show their review. The on-screen listening button retains pause-to-submit behavior. **Command–period** inside Newtv1 and **Stop All Actions** stop execution. Completed actions are not rolled back.

## Commands

| Control | Examples |
| --- | --- |
| Apps | `open Safari`, `switch to Notes`, `quit Safari` |
| Browser | `go to apple.com`, `search for coffee`, `new tab`, `next tab`, `go back` |
| Click | `show numbers`, `click twelve`, `click Save`, `hide numbers` |
| Input | `type Hello world`, `press command shift s`, `press return`, `copy`, `paste`, `undo` |
| Scroll | `scroll down`, `scroll up five`, `scroll right 3` |
| Windows | `left half`, `right half`, `top half`, `bottom half`, `maximize window`, `center window`, `minimize window` |
| Mac | `volume fifty`, `mute`, `unmute`, `take a screenshot`, `lock screen`, `sleep my mac`, `restart my mac`, `shut down` |
| Settings & files | `open settings`, `open Wi-Fi settings`, `open downloads`, `show documents`, `reveal ~/Documents` |
| Reminders & alarms | `remind me to call Dad in ten minutes`, `set an alarm for two hours` |
| Messages & calls | `send message to Alex saying I am on my way`, `facetime Priya`, `call 5551234` |
| App skills | `create note Ideas saying Tea then coffee`, `draft mail to alex@example.com subject Lunch saying Shall we meet?`, `draft mail reply saying Thanks` |
| Safari | `list safari tabs`, `next safari tab`, `previous safari tab`, `close safari tab` |
| Calendar attendee draft | `prepare calendar event Review tomorrow at 3 pm for thirty minutes with alex@example.com` |
| Media | `play`, `pause`, `stop music`, `shuffle music`, `repeat track`, `next song`, `play song Midnight City` |
| Sequences | `open Safari then left half`, `wait 2 seconds`, `run focus mode` |
| Shell | `shell pwd` — always requires on-screen approval |

Literal commands (`type`, `write`, `dictate`, `search`, `shell`) consume the entire remainder, including the word “then”. For example, `open Notes then type tea then coffee` types “tea then coffee”. Use separate workflow lines for sequences involving literal commands.

Quit, lock, sleep, restart, shutdown, and shell steps open a review sheet **before any step in that plan executes**. While listening, “Newt, confirm” approves non-shell, non-AI plans and “Newt, cancel” dismisses them. Shell and AI plans require an on-screen click. Shell commands run through `/bin/zsh -c` as your current user, not root, with a 30-second process timeout and at most 16 KiB displayed output. Stop/timeout terminates the direct process; detached subprocesses may survive. Do not start persistent background jobs through this command runner.

## Workflows

Create and edit routines in **Workflows**. Put one command on each line. Say `Newt, run focus mode` to run the included example:

```text
open Safari
left half
open Notes
right half
volume 25
```

Workflows can call other workflows. Cycles, more than eight nested calls, and more than fifty expanded actions are rejected. All steps are parsed before execution; execution stops at the first failure. Workflows and settings are stored in Newtv1’s macOS UserDefaults domain, `dev.newtv1.mac`. Activity is kept in memory and is not written to an audit file.

## Optional local natural-language planner

The built-in parser works without a model. For freer phrasing, install and start [Ollama](https://ollama.com), download a local model that supports structured outputs, then enable **Natural language with Ollama** in Newtv1 Settings and enter the exact installed model name.

Newtv1 sends unrecognized requests to `http://127.0.0.1:11434/api/chat`, along with the target app name and saved workflow names. It does not send screenshots or file contents. It refuses HTTP redirects and model names containing `cloud`; the Ollama server configuration and the selected model still determine where inference runs. There is no model bundled in this project.

The model returns canonical commands using [Ollama structured outputs](https://github.com/ollama/ollama/blob/main/docs/capabilities/structured-outputs.mdx). Newtv1 validates and expands them through the same parser as direct commands. Routine interactive plans listed above can run directly; other AI plans retain on-screen review. Generated shell steps are rejected even when nested inside a workflow. The planner is a translator, not a self-correcting agent: it cannot see or verify the screen, and model quality will affect results.

## OpenAI brain and web search

Open **Settings → OpenAI brain** to save or replace an API key in macOS Keychain. Keys are never stored in source files, preferences, environment files, or activity history. Use the remove button to disconnect. Enable the brain to use OpenAI for questions and natural-language action planning; the OpenAI option takes precedence over Ollama when both are enabled. The default model is `gpt-5.4-mini`, and you can choose another compatible Responses API model in Settings.

- `ask Why is the sky blue?` — answer a question.
- `research the latest Mac news` or `look up the weather in Mumbai` — search the web and show a cited answer.
- `search for interesting science discoveries` — use the brain when enabled; the original browser-search behavior remains when disabled.
- Describe a Mac task in your own words — review the translated steps before approving them.
- Say `Newt, ask …` to use the brain by voice. Read answers in the **Brain** tab, also accessible from the notch's sparkle button in its footer.

The client uses the official [Responses API structured output format](https://developers.openai.com/api/docs/guides/structured-outputs) for action translation and [web search](https://developers.openai.com/api/docs/guides/tools-web-search) for lookups. Search citations appear as clickable inline links. Search is limited to two tool calls per answer; requests have finite output and time limits. Responses are requested with `store: false`. API usage and searches consume API credits; model access and quota depend on your OpenAI project.

Text questions, recent conversation context, and searches are sent to OpenAI. Action planning also sends the last target app name and workflow names. Guide mode separately sends a screenshot explicitly approved for that one request. These clients do not upload raw audio or local file contents. Search and guide answers cannot run actions. Generated actions use the interactive review policy above; scheduled, resumed and screen-guided plans retain review. Generated shell commands are rejected, including inside workflows. Text history is session-only unless the owner enables local memory.

For terminal setup, the build also produces `Newtv1Setup`. Run it with the absolute path to `dist/Newtv1.app`; it reads the key from hidden terminal input and saves it to Keychain with access for the signed app. Quit and reopen Newtv1 after terminal setup. macOS may request Keychain access again after rebuilding an ad hoc signed app. Rotate any key that has been exposed in chat or shared logs.

## Architecture

- `Newtv1Core`: independent parser, typed actions, risk classification, workflow expansion, model-plan validation.
- `SpeechController`: Apple Speech/AVAudioEngine, partial transcription, pause-to-submit, session reset, explicit microphone state.
- `Automation`: AXUIElement control discovery and window management, Quartz input events, numbered overlays, constrained app/URL launching, cancellable process execution.
- `AppModel`: last external app tracking, serialized execution, review queue, in-memory results, persistence, global Carbon hotkey.
- `LocalPlanner`: optional loopback-only Ollama client.
- `ContentView`: native command center, workflows, guide, settings, and review sheets.
- `NotchController`: persistent nonactivating notch panel, hardware cutout geometry, hover and pin behavior, display-change handling, and on-demand command-center window.

## Verification

```sh
swift run Newtv1CoreChecks
bash scripts/build-app.sh
codesign --verify --deep --strict dist/Newtv1.app
```

The dependency-free regression runner works with Command Line Tools alone; XCTest is not required. It exits nonzero on failure. Automated checks exercise parsing, literal text boundaries, numeric bounds, workflow expansion and cycles, maximum lengths, risk propagation, and generated-plan restrictions. They do not click your desktop, record your microphone, quit apps, lock the Mac, or execute arbitrary shell commands.

For end-to-end checks after granting permissions:

- Launch Newtv1: verify only the notch panel and menu-bar icon appear, with no Dock icon or dashboard. Hover to expand, click the sparkle to pin, and unpin then move away to collapse.
- In Notch Studio, try each preset, change the accent and placement, hide/reorder sections, and assign both wing buttons. Changes should update the real notch without a restart.
- Export a profile, change the layout, then import the profile and verify its settings return. Verify no imported command runs automatically. Reject an unsupported profile version or an oversized profile without changing settings.
- Add a quick button for `run focus mode`, edit it, and move it in the order. Try a shell button and confirm it still requires review before execution.
- Start and cancel a timer. Edit the scratchpad, quit and reopen Newtv1, and check that notes and notch settings persist while the timer does not.
- Open the command center from the notch, close it, and verify the notch stays visible. Confirming risky commands must still open the command center for review.

- Open TextEdit with a blank document. Switch back to Newtv1 and type `type Hello from Newtv1`. Verify it returns to TextEdit and types there.
- In a normal app window, try `left half`, `right half`, and `center window`.
- In Safari, run `show numbers`, then `click` a visible numbered control. Change apps and verify the old overlay disappears.
- Create a two-step workflow, run it, restart Newtv1, and verify it persists.
- Try `shell pwd`: verify the exact command appears for review and does not execute until clicked.
- Start a workflow containing `wait 10`, then stop it; later steps must not run.
- Enable listening and verify `Newt, open Notes` works while speech without the “Newt” prefix does not execute in wake-phrase mode.
- If using Ollama, review a plan for a freeform request before approving it.

## Current boundaries

- English recognition only. Microphone and Accessibility permissions must be granted by you in macOS.
- Accessibility coverage depends on the app. Custom canvases, games, some browser content, protected fields, and full-screen windows may restrict control. Number scanning is bounded to 150 controls, 1,200 visited nodes, and approximately two seconds; slow apps can make it take longer.
- Window tiling is across the visible bounds of the current window’s display. Spaces management and arbitrary mouse dragging are not implemented.
- Screen Recording permission is requested only for screenshots. If macOS requires it, quit and reopen Newtv1 after enabling it. Desktop folder access may also need approval.
- The global hotkey may conflict with another installed application. The menu bar toggle is an alternative.
- An ad hoc signature may need fresh privacy grants after rebuilding. Use a stable signing identity for daily use.
- No driver, kernel extension, root helper, endpoint security monitor, always-on startup daemon, or guaranteed “anything” automation is included. Apple documents [system extensions](https://developer.apple.com/system-extensions/) and [deprecated kernel extensions](https://developer.apple.com/support/kernel-extensions) for the capabilities that require them.

### Media in the notch

The **Now Playing** module shows Spotify, Apple Music, VLC and standard audio/video in an explicitly connected browser tab. Click **Connect media players** with a native player running and allow macOS Automation access. For YouTube or browser audio, reload the bundled extension after upgrading and click **Connect this tab**. Metadata stays local; Spotify artwork loads from its cover URL. A playing source takes priority over a paused one (connected browser first). Native polling never opens a closed player. Browser metadata expires after six seconds; controls are bound to the connected document and expire after four seconds. Disconnect from the module menu to stop monitoring.

Browser controls support play/pause and seeking for standard HTML media; next/previous buttons work on YouTube when its corresponding controls exist. Protected players, media inside frames, other sites' playlists and disconnected tabs are unsupported. Browser titles use the page title; browser/VLC artwork is unavailable. Basic voice media commands also target a playing connected browser tab when media monitoring is enabled, otherwise a running native player; VLC uses its public AppleScript interface. Shuffle/repeat remain Music/Spotify features. Browser command dispatch is reported as queued, without claiming playback was verified.

App skills always require review. Notes creates an escaped rich-text note. Mail opens an editable draft or replies to exactly one selected message; it never sends. Safari commands operate on its front window. Calendar attendee commands prepare a private temporary `.ics` file and open Calendar's import dialog for review and saving. EventKit cannot write attendees; Newtv1 does not send invitations or verify whether Calendar imports the attendee. Automation access is requested by macOS per controlled app.

Answers in the notch preserve inline bold, italics, code and clickable HTTP/HTTPS citations. Pages avoid scrolling; **Copy** copies the full answer and **Ask a follow-up** starts voice input using the current conversation context. Full block layouts such as tables remain best viewed using **Full answer**.

## Version 0.6 utilities and companion expansion

Open **Utilities** for Calendar, selected-folder Downloads, the file shelf, system readings, audio outputs, camera mirror, clipboard history, text snippets, and Newt's inbox. Enable their notch sections in **Notch Studio → Modules**. New sections start hidden so existing layouts are preserved. Clipboard monitoring is session-only and opt-in. Camera, Calendar, and folder access start only through their connection controls.

**Routines** saves once, daily, weekday, or weekly command sequences. Every due occurrence waits for review. Missed occurrences coalesce into one review; Newtv1 does not wake the Mac or execute while closed. **Tasks** shows local execution observations and offers reviewed remaining-step recovery. App launches and window geometry have postcondition checks; arbitrary click/typing outcomes are not automatically verified. Optional memory also retains task history. Interrupted tasks never restart themselves.

In **Companion → Agent**, preview target controls and optionally allow up to eight AX-label observations for one typed task. Newt proposes one reviewed action per round, observes again, and can replan. This sends the app/window title and control labels to OpenAI; field values and screenshots are excluded. Stop or declining a step ends that task's observation permission. Inspect an agent's final explanation before marking it complete.

**Diagrams** provides a local example, 2D node inspection, orbitable 3D scenes, and JSON import/export. AI generation requires the configured OpenAI key. Only bounded scene primitives and links are accepted; no generated code runs.

**Settings → Companion & voice** includes live spoken captions and optional automatic-language transcription through OpenAI. Automatic recognition is off by default and uses `gpt-4o-mini-transcribe`; audio segments are uploaded before wake-phrase filtering, with normal API costs. Hold-to-talk is preferable for deliberate short requests. Local Apple recognition remains the default. Speech segments pause recording while uploading; this is not a continuous realtime audio conversation.

The media module's menu can load timed `.lrc` lyrics for the current song. Audio output controls use system/device volume; per-app mixing is not implemented.

See [the current feature checklist and browser installation steps](docs/FEATURE_STATUS.md) for implemented features, validation boundaries, and remaining work. The earlier HeyClicky review describes the 0.5.0 baseline; this checklist describes 0.6.0.

### Connected services

Connections now includes read-only Gmail, Google Drive, Google Calendar, Slack and Notion viewers, with Keychain credentials, local content previews and explicit one-request AI sharing. Google requires your Desktop OAuth client; Slack and Notion require integration tokens and granted content access. Outlook and OneDrive are excluded as requested. See [setup and current limits](docs/FEATURE_STATUS.md#service-setup).

### Gemini provider (0.6.1)

Settings → AI brain now selects OpenAI or Gemini, with separate Keychain credentials and model settings. Gemini defaults to `gemini-2.5-flash` and uses Google's native API for answers, Google Search grounding, reviewed command planning, screen guidance, diagrams and optional audio transcription. Existing action, image and diagram validation still applies. Provider changes stop active listening/work and clear content-sharing approvals; conversational context is limited to the selected provider. Existing history without a provider is treated as OpenAI history.

Save a Gemini key in Settings, or use the built setup helper with `Newtv1Setup /absolute/path/to/Newtv1.app --gemini --verify` and enter the key through hidden stdin. Keys never belong in source code or the browser extension. Automatic audio transcription sends recordings to the selected provider only when explicitly enabled. Local Apple speech recognition remains the default.

Implementation references: [Gemini generateContent](https://ai.google.dev/api/generate-content), [structured output](https://ai.google.dev/gemini-api/docs/structured-output), and [Google Search grounding](https://ai.google.dev/gemini-api/docs/google-search).

## Reviewed service actions (0.8)

Connections → **Write to a connected service** supports Gmail drafts and sending, new Drive text files, Calendar events without attendees, Slack channel messages and appended Notion paragraphs. Fill in an explicit destination and content, review the frozen proposal, then confirm. The form sends to the named service without AI. Provider receipts are displayed; uncertain or failed writes are never retried automatically.

Google stays read-only by default. Enable **Request Google write permissions when connecting** and reconnect with your own Desktop OAuth client to request Gmail compose/send, Drive file creation and Calendar event scopes. Slack needs `chat:write` and channel membership; Notion needs Insert content. Provider setup and live validation remain required.

### Brave installation

Use `bash scripts/install-browser-host.sh EXTENSION_ID brave` after loading the unpacked extension. On macOS, Brave reads the Chrome-compatible native-host directory; the installer registers the same exact extension ID there and in Brave's directory. It copies the signed helper to `~/Library/Application Support/Newtv1/NativeHost/Newtv1BrowserHost`, so its launch path is stable outside Desktop. Re-run the installer after rebuilding the native helper. Other supported browser scopes are `chrome`, `edge`, `arc`, `vivaldi`, `chromium`, or `all` (the default).

Live validation on 14 November 2026: Brave extension 0.3.0 connected to the local demo, Gemini proposed text entry and a button click, each step was approved, and the page displayed “Hello, Newt.” This validates that fixture flow; it does not establish reliability on arbitrary websites.

## Task lifecycle and scheduled local runs (0.9)

Enable/reorder **Tasks** in Notch Studio to see the three newest unarchived Mac tasks with status and a link to their full conversation. Tasks supports names, search, archiving/restoring, voice follow-ups, and routine proposals from a task's goal. Typed follow-ups sent while a guided task is planning/running are queued; a proposal created before a new follow-up is discarded and replanned. Queues are bounded to eight messages and preserved by opt-in task history. Direct fixed-plan tasks must finish or be stopped before a new follow-up.

Routines → Edit/New → **Approve these local actions for automatic scheduled runs** binds approval to the exact expanded actions. Only app launches, window placement, volume/mute and waits qualify. Changing any referenced workflow returns the occurrence to review. Clicks, typing, shortcuts, web navigation, shell and account changes continue to require review. Runs serialize with other work and require Newtv1 to be open. Missed occurrences coalesce into one run. **Stop All Actions** pauses automatic routines until the Pause switch in Routines is turned off; normal quitting preserves the pause choice. Existing schedules remain review-first.

## Focused Dynamic Island (0.10)

The default notch now uses a compact pill and a 440-point expanded activity card. It shows one primary live activity and, when appropriate, a secondary indicator. Voice/attention, running tasks, timers and playing media take priority in that order; enabled modules remain in the activities menu. A running timer shows its countdown in compact mode.

Hover or press-and-hold to expand. Click the leading activity or secondary indicator to focus it; swipe horizontally between two live activities. Escape, the close button or an upward drag collapses it. Clicking outside collapses an unpinned island. The menu includes Keep expanded, workspace and customization. Listening, Stop and workspace stay directly accessible. Reduce Motion disables native window animation.

No module dashboard or scrolling is shown in the focused island. Module content determines the expanded height within the display bounds. Notch Studio has a matching focused preview and retains the optional horizontal/vertical layouts. Upgrading once selects the new layout and disables pinned-on-launch while preserving module preferences, accent, shortcuts and workflows.

This adapts the iPhone interaction model for a Mac pointer and physical camera cutout; it does not claim to reproduce Apple's private implementation.
