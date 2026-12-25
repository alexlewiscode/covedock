# GlassPanel prototype

A compact macOS 26 SwiftUI clock presented in a native Liquid Glass `NSPanel`. The panel uses AppKit's nonactivating panel style and is ordered to the front without making the app active or taking key-window status. It stays visible across Spaces.

## Build and launch

```sh
swift build
swift run GlassPanel
```

The prototype updates on minute boundaries and uses the system locale and time format.

## Automatic focus smoke test

Run from Terminal and leave the same application in front:

```sh
swift run GlassPanel --smoke-test-seconds 5
```

The process records the frontmost application at launch, displays the panel for five seconds, then prints the final frontmost app, whether the panel is key or the app is active at the end, and whether frontmost app identity stayed the same. It exits automatically. For a useful result, keep another app in front and avoid clicking the panel during the interval.

## Manual typing check

1. In Terminal, enter `sleep 3; .build/debug/GlassPanel` and press Return.
2. Use the three second delay to switch to another app and place the insertion point in a text field.
3. Type several characters without clicking the clock.
4. Confirm the characters continue to appear in the other app and its insertion point remains active.
5. Close the prototype with Control-C in Terminal.

## Local typing regression check

After `swift build`, run `swift Tests/TypingProbe.swift` in a graphical session. The probe briefly activates a separate AppKit window. Leave it focused until it exits. It sends an “a” to its own field, launches the panel, then sends a “b” through the same app’s event dispatcher. It checks the active app, key window, field editor and resulting text. No global input injection or Accessibility permission is needed.

On macOS 26.5 the field retained focus and contained “ab”. The panel reported visible, non-key and inactive, with the same foreground process at both samples. This tests programmatic AppKit events. The manual check above covers physical typing.
