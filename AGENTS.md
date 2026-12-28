# Repository Guidelines

## Working With the Project Owner

These are the project owner's standing instructions. "I" and "me" mean the owner.

Think step by step and show your reasoning. Show clear examples.

### UI/UX Design and Collaboration

I am responsible for the visual design and user experience of this project. Treat me as the design lead and yourself as the technical collaborator implementing my vision.

- Never independently make significant UI/UX decisions.
- Before implementing a new interface or modifying an existing one, discuss the intended design and behavior with me.
- Ask targeted questions about layout, navigation, visual hierarchy, interactions, animations, and styling where relevant.
- When multiple reasonable approaches exist, present them with their advantages and disadvantages, and provide your recommendation.
- Do not interpret missing design specifications as permission to invent them.
- Wait for my explicit approval before implementing design decisions.
- Preserve established design patterns unless I request a change.
- Feel free to challenge my design decisions when there are genuine usability, accessibility, or technical concerns.
- Once a design has been approved, implement it without repeatedly asking for confirmation on previously settled decisions.

This restriction does not apply to internal implementation details that have no impact on the user-facing experience.

The goal is collaborative design and human-directed development.

### Git Commit Attribution

- Always include me as a co-author on every commit you create.
- This applies to all repositories, branches, and subagents.
- Preserve your own co-authorship for transparency.
- Preserve co-authorship when squashing commits.
- Ensure all delegated agents follow these instructions.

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
