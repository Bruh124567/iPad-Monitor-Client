# Repository Guidelines

## Working With the Project Owner

These are the project owner's standing instructions. "I" and "me" mean the owner.

### Project

- What it is: iPad as a second monitor for Windows
- Who it's for: Someone who wants their iPad to act as a second monitor

### Planning

- Before starting threads for anything beyond a small fix, plan it with me in the project conversation:
  1. Interview me until you could write the full spec. Ask about anything that could make the result better: goals, users, UX, edge cases, architecture, scope. I'm happy to answer lots of questions.
  2. Don't ask what you can learn from the code or docs. Group related questions, start with the most important, and give your recommendation for each.
  3. Challenge my idea if you see a problem or a better option.
  4. Give me 2-3 approaches with tradeoffs and your pick, then wait for my approval.
- Include the approved plan and my answers in each thread's task. Threads should build from it without repeating questions, but stop and ask if something new comes up that would affect the result.
- For small, clear fixes, just do it.

### UI and UX

- If DESIGN.md exists, read it before any UI work and follow it. Ask before adding new colors, fonts, spacing or component styles.
- For a new screen or major visual change:
  1. Ask for reference screenshots, who the screen is for, and its one main action, unless I've already told you.
  2. Make 3 quick static mockups that differ in layout and mood, not just color. Wait for me to pick.
- Settle the first look in one thread. Once I approve it, record its colors, fonts, spacing and component styles in DESIGN.md, and get that merged before starting other UI threads.
- Avoid unless I ask: purple/blue gradients, grids of identical rounded cards, an icon above every heading, emoji as icons, glows, glass effects, oversized heroes, vague marketing copy.
- Use realistic content. Cover empty, loading, error and mobile states.
- Screenshot the result at desktop and mobile widths, compare it with the approved mockup, and fix differences before showing me.

### Finishing

- Run the checks and show me the results. Say plainly what you couldn't verify.
- Don't merge or deploy without my approval.

### Git

- Include me as a co-author on every commit: `Co-authored-by: Bruh124567 <81039620+Bruh124567@users.noreply.github.com>`
- Keep your own authorship, and preserve co-authorship when squashing.
- Make sure delegated agents follow these rules.

## Project Structure & Module Organization

This is the iPad app for iPad Monitor. The Windows host lives in [ipad-monitor-host](https://github.com/Bruh124567/ipad-monitor-host). The app is written in Swift with UIKit, uses only Apple frameworks, and has no storyboards or package dependencies.

- `IPadMonitor.xcodeproj` contains one iPad-only app target, `IPadMonitor`.
- `Sources/AppDelegate.swift` and `Sources/SceneDelegate.swift` start the app and create the window.
- `Sources/RootViewController.swift` owns the link to the PC and swaps between the disconnected and connected screens.
- `Sources/DisconnectedViewController.swift`, `Sources/ConnectedViewController.swift`, and `Sources/SettingsViewController.swift` are the app's screens.
- `Sources/LinkServer.swift` listens on TCP port 7878 and handles the connection. The PC reaches that port through the USB cable, so no Wi-Fi is involved.
- `Sources/Protocol.swift` contains the wire protocol: message IDs, feature flags, and frame encoding and parsing.
- `Sources/H264Stream.swift` splits the PC's H.264 messages into the parts VideoToolbox needs. It uses only Foundation.
- `Sources/H264Decoder.swift` decodes those with VideoToolbox.
- `Sources/VideoView.swift` draws raw and decoded frames with Metal, and the PC's mouse pointer on top of them.
- `Sources/AppSettings.swift` stores the touch, audio, and overlay settings in `UserDefaults`.
- `Sources/AppIcon.icon` is the Icon Composer app icon.
- `.github/workflows/ios.yml` builds the app on a macOS runner.

The app shows H.264 video and the host's uncompressed test picture. It shows "Waiting for video…" until the first frame, and "Video paused" when the PC pauses video or frames stop for 2 seconds. The touch and audio switches are synced with the PC, but the app does not send touches or play sound yet.

## Working With the Windows Host

`PROTOCOL.md` in the host repository describes every message. `Sources/Protocol.swift` here and `src/protocol.h` there must match it. When a message changes, update `PROTOCOL.md` first, then both sides, and link the two pull requests. All integers are little-endian.

For example, a new feature flag needs the same bit in `FeatureFlags` here and in the host's `kFeature...` constants.

## Build and Run

Open `IPadMonitor.xcodeproj` in Xcode on a Mac, select an iPad, and run the `IPadMonitor` target. Running on a real iPad needs a signing team you have access to.

To check that the app compiles without signing it:

```sh
xcodebuild -project IPadMonitor.xcodeproj -scheme IPadMonitor \
  -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO build
```

GitHub Actions runs this same build on every push and pull request (`.github/workflows/ios.yml`). It checks only that the app compiles. It does not sign the app, run it, or produce a download.

The project lists its files individually. Add each new Swift file to the `IPadMonitor` target, or Xcode will not compile it.

## Coding Style & Naming Conventions

Use Swift 5 language mode, four-space indentation, and same-line opening braces. Follow the existing code:

- `PascalCase` types, `camelCase` functions and properties, and `final` classes.
- Views and constraints are built in code.
- `LinkServer` does its network work on its own queue. Its delegate callbacks arrive on the main queue, except `linkDidReceiveFrame` and `linkDidDecodeFrame`, which don't. Update UIKit only on the main queue.

No formatter or linter is configured.

## Testing Guidelines

The repository has no automated tests. Build the app, then test changes on an iPad connected by USB to a PC running `ipad_host`:

- The app shows the waiting screen, connects, and displays the PC's picture.
- Changing a setting on either side while connected updates the other side.
- Live video appears, the pointer follows the PC's mouse, and video returns after switching apps or unlocking the PC.
- Unplugging the cable shows the connection lost alert, and the app connects again afterward.

If you cannot build or run the app, say so in the pull request and list what still needs testing.

## Commit & Pull Request Guidelines

- Use short, imperative commit messages, such as `Show an alert when the PC connection is lost`. Keep commits focused on one logical change.
- Make sure the local checkout is up-to-date before making any commits.
- Describe the change and how it was tested in pull requests. Link relevant issues and include screenshots for visible changes.
- Document every new feature or milestone, and update existing documentation as necessary before committing.
- Avoid unrelated changes to `project.pbxproj`, signing settings, or OS metadata files (e.g., `.DS_Store`).
