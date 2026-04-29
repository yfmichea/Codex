# CursorC

CursorC is a small macOS utility for classroom podium Macs. It moves the pointer to the center of a selected display when a global shortcut is pressed.

## What it does

- Default selected-target shortcut: `Control + Option + Command + C`
- Per-display shortcuts: assign a different shortcut to Display 1, Display 2, Display 3, and so on
- Target choices: main display, display containing pointer, or a numbered display
- Display setup: automatically detect active displays, or define a manual display count for predictable classroom configurations
- Startup behavior: when the app starts, it can move the pointer to the center of the main display
- Login behavior: the preferences window can install a per-user LaunchAgent so the app runs after login

## Build

```bash
./CursorCenter/Scripts/build.sh
```

The app bundle will be created at:

```text
CursorCenter/Build/CursorC.app
```

## Add an app icon

1. Save a square PNG as:

```text
CursorCenter/Resources/icon.png
```

2. Create the macOS icon file:

```bash
./CursorCenter/Scripts/make-icon.sh
```

3. Rebuild the app:

```bash
./CursorCenter/Scripts/build.sh
```

The build script packages `CursorCenter/Resources/CursorCenter.icns` into the app automatically.

## Install

```bash
./CursorCenter/Scripts/install.sh
```

Then open `/Applications/CursorC.app`, choose preferences from the menu bar item, and turn on `Start at login`.

## Classroom setup notes

- Use `Main display` if the goal is always to recover the cursor to the podium screen.
- Use `Display containing pointer` if the goal is to snap the cursor to the center of whichever screen it is already on.
- Use a numbered display when a room layout has a reliable monitor order.
- Use `Display shortcuts` when users need direct shortcuts like one combo for Display 1, another for Display 2, and another for Display 3.
- If a display-specific shortcut points to a monitor that is not connected, CursorC will show that the display is not currently available.

## Assumptions

- This app is intended to run for the logged-in podium user, not as a system-wide daemon before login.
- The Mac can run command-line Swift tools from Apple Command Line Tools or Xcode.
- The app is unsigned. If macOS blocks first launch, approve it in System Settings or sign/notarize it before wider deployment.
