# Icon Resources

Place the source icon PNG here:

```text
CursorCenter/Resources/icon.png
```

Use a square image, preferably `1024x1024`.

Then create the macOS `.icns` file:

```bash
./CursorCenter/Scripts/make-icon.sh
```

The build script will copy `CursorCenter.icns` into the app bundle automatically.
