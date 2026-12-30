# iPad Monitor design

How the iPad app looks and behaves. Read this before any UI work, and ask before adding a color, font, spacing or component style that isn't here.

This file covers the iPad app only. The Windows program will get its own window later and should look a little different, so that it fits in on Windows.

Labels used below:

- **Approved**: the project owner approved it, or decided it directly.
- **Current**: recorded from the app's code. The owner reviewed it for this file and asked for no change.
- **Not built yet**: a rule the app doesn't follow yet. New work follows it; fixing existing screens is separate work.
- **No label**: a rule proposed for this file. The owner reviewed it and asked for no change.

## Principles

- **Feel native.** Use Apple's system font, standard controls and default colors. (Approved)
- **The PC's picture comes first.** While video is playing, show as little on top of it as possible.
- **Don't restyle yet.** Getting the project working comes first. A later UI update will follow Apple's Human Interface Guidelines more closely, and may be a SwiftUI rebuild. (Approved)

## Status colors

Approved. Colors are Apple's system colors unless noted.

| Color | Meaning |
| --- | --- |
| Red | An error that needs the user's attention |
| Yellow | A warning, or a problem that may fix itself |
| Blue | Information |
| White | Anything else |

- Color never carries the meaning alone. The words must say it too.
- On yellow, use black text. White text on the plain system red or blue is below the contrast rule, so darken the fill and check it.
- Blue is also Apple's default color for buttons such as "Done". That use stays.

## Light and dark

- The video screen and the waiting screens are always black.
- Settings follows the iPad's light or dark mode. (Approved, not built yet: the app is always dark today.)
- Use UIKit's semantic colors in Settings so both modes work. `secondaryLabel` is only about 3.3:1 on a light gray sheet, so small text there needs a darker gray.

## Colors

Current.

| Use | Value |
| --- | --- |
| Video and waiting screens | `.black` |
| Settings sheet | `UIColor(white: 0.1, alpha: 1)` |
| Titles, setting names, spinner | `.white` |
| Descriptions, hint text, slider track | `.lightGray` |
| Settings footer | `.gray` (about 4.4:1, just below the contrast rule) |
| Settings button over video | `.darkGray` with white text |
| FPS and battery overlay | black at 55% with white text |
| Buttons and switches | Apple's defaults |

## Text

Current. Always the system font.

| Use | Size and weight |
| --- | --- |
| "Waiting for your PC" title | 30 bold |
| Settings title | 28 bold |
| "Waiting for video…" | `title3` text style |
| Setting names, "Done" | 17 semibold |
| Hint text | 17 regular |
| Labels over video | 14 medium; monospaced digits for the FPS and battery overlay |
| Setting descriptions, footer | 13 regular |

Text follows the iPad's text size setting. (Not built yet: most sizes are fixed.)

## Spacing

Current, in points.

- **Settings:** 24 between rows and above the title, 28 at the sides, 12 between a row's text and its switch, 2 between a setting's name and description, 24 between a slider's name and the slider.
- **"Waiting for your PC":** 18 between items, 32 above the Settings button, at least 40 at the sides, hint text at most 420 wide.
- **"Waiting for video…":** 16 between the spinner and text.
- **Labels over video:** 8 from the safe area and between labels; 4 above and below the text, 10 at its sides; corner radius 8.
- **Settings button over video:** 8 from the top safe area, 16 from the right edge; 10 above and below the text, 20 at its sides; corner radius 14.

## Screens

### Waiting for your PC

Current. Centered on black: large white spinner, title, hint text, then a gray capsule Settings button with a gear icon.

### Video

- The picture keeps its shape, with black bars around it. (Approved)
- The iPad draws the PC's mouse pointer. (Approved)
- Before the first picture, a large white spinner with "Waiting for video…" sits in the center. (Approved)
- The FPS and battery overlay sits at the top left. (Current)
- When video stops, "Video paused" appears at the top left under the overlay, or in its place when the overlay is off. (Approved)
  - Style today: white text on system red at 55%. **This is changing:** it is hard to read over a bright picture and doesn't match the status colors. Don't restyle it until the owner picks a replacement.
- Double-tapping the top-right corner shows a Settings button for 3 seconds. (Current)

### Settings

A page sheet with the title on the left and "Done" on the right. Changes apply immediately, so there is no Save button. (Current)

- **Switch row:** name and one-sentence description on the left, switch on the right. (Current)
- **Slider row:** name on the left, slider on the right, with `tortoise.fill` and `hare.fill` at its ends. The sliders line up with each other. (Approved)
- "Trackpad mode" sits under "Touch input". "Trackpad speed" and "Scroll speed" show only while it is on. (Approved)
- Put a setting that depends on another directly under it, and hide it while it has no effect.
- Settings scrolls when it doesn't fit. (Not built yet)

## Problems

| Situation | Show |
| --- | --- |
| It may fix itself and there is still a picture | A small label at the top left |
| There is no picture to show | A full-screen message on black |
| The connection drops | Apple's standard pop-up |

Say what happened, then what to do next if the user can do something. The "Connection Lost" pop-up doesn't yet say what to do next.

## Wording

- Short, plain sentences. No error codes or technical names.
- Always "your PC" and "this iPad". (Not built yet everywhere: Settings also says "the PC" and "the PC host".)
- Descriptions say what the setting does, in one or two sentences.

## Accessibility and layout

- Text has a contrast of at least 4.5:1 against its background. Over video, check it on both a white and a black picture.
- Anything tappable is at least 44 by 44 points.
- Every control has a VoiceOver name.
- Every screen works in portrait, landscape and split view.

## Motion

Only short fades and reveals, about 0.25 seconds. When Reduce Motion is on, use a plain fade or no animation. (Reduce Motion isn't built yet.)

## Avoid

Unless the owner asks: purple or blue gradients, grids of identical rounded cards, an icon above every heading, emoji as icons, glows, glass effects, oversized heroes and vague marketing copy.
