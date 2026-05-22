# Efude

Efude is a simple macOS paint app inspired by
[Paintbrush](https://paintbrush.sourceforge.io/).

The name comes from "絵筆", meaning paint brush in Japanese.

## Current Features

- New canvas sheet with common size presets
- Separate Toolbox window
- Pencil/brush, eraser, fill, color picker, text, selection, line, rectangle, and ellipse tools
- Foreground/background color selection
- Canvas resize, crop to selection, and clear selection commands
- PNG open and save
- Pixelated rendering without antialiasing
- Zoom controls in the document status bar

## Development

Open the project in Xcode:

```sh
open Efude.xcodeproj
```

Or build from the command line:

```sh
xcodebuild -scheme Efude -project Efude.xcodeproj -configuration Debug build
```

For local run verification, use:

```sh
./script/build_and_run.sh --verify
```

## Notes

Efude is still an early clone/prototype. The current focus is matching the basic
Paintbrush-style editing flow and window layout before polishing file handling,
tool behavior, and document persistence.
