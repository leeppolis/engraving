# Engraving

**Engraving** is a small macOS app for turning photographs and other images into a monochrome, banknote-inspired engraving. It creates a black-and-white result with a rotated dot texture, irregular dot edges, and a full-frame twirl. The interface and controls are in English.

## Use the app

1. Open `Engraving.app`.
2. Load an image with **Choose image** or drag an image file into the workspace. Portraits, landscapes, and other images are supported.
3. Adjust the settings in the left panel. The preview updates automatically after a short pause.
4. Select **Save PNG** to export the current result.

The preview is scaled down to keep adjustments responsive. Export renders the image at the original pixel dimensions. The result is monochrome and retains transparency where it exists in the source.

## Controls

| Setting | Range | Default | Effect |
| --- | ---: | ---: | --- |
| **Contrast** | 0–200 | 100 | Changes tonal separation before the image is combined with the screen pattern. 50 is neutral; 100 applies 3× contrast, and the maximum value applies 17×. Values above 100 rise more sharply. |
| **Brightness** | −100 to +100 | 0 | Adds or subtracts brightness before compositing. Each displayed step maps to 5.1 internal brightness levels; extreme settings can clip highlights or shadows. |
| **Shadow adjustment** | −200% to +200% | 0% | Positive values lift darker tones; negative values deepen them. A soft mask from the original grayscale image limits the change to shadows. |
| **Highlight adjustment** | −200% to +200% | 0% | Positive values pull lighter tones down to recover detail; negative values brighten them. A soft mask from the original grayscale image limits the change to highlights. |
| **Texture size** | 1–50 | 10 | Sets the dot-screen spacing in pixels. Smaller values make a finer, denser texture; larger values make coarser dots. |
| **Twirl angle** | −200° to +200° | +100° | Twists the screen pattern across the full image. Positive and negative values turn in opposite directions; 0° disables the twist. |

The displayed Contrast and Brightness values are mapped to stronger internal adjustments so that useful changes are available across the slider ranges.

## How the effect is made

1. The source is converted to grayscale. Contrast and brightness are applied, followed by separate shadow and highlight adjustments. The latter use tonal masks from the original grayscale image so the selected areas remain identifiable even after strong global changes.
2. A neutral dot screen is created at a 45° angle using the selected texture size. Its dot edges receive a fixed irregular treatment inspired by the **Torn Edges** step in the reference workflow, with a one-pixel antialias transition for more responsive tonal blending.
3. The screen is twirled by the selected angle. The distortion radius is based on the image diagonal so the effect spans the whole frame.
4. The adjusted grayscale image and screen are combined with a Hard Mix operation.
5. A final two-level posterize step ensures the output contains only black and white (plus alpha for transparent source pixels).

The irregular edge treatment is a procedural approximation; it does not call Photoshop's proprietary **Torn Edges** filter. Processing happens locally on the Mac.

## Build from source

Requirements: Xcode command-line tools and macOS 14 or later on Apple Silicon.

From this directory, run:

```sh
./build-app.sh
```

The script compiles the icon and app, then ad-hoc signs `Engraving.app` in this directory. No Apple Developer certificate is required for this local build. The app icon source image is `Assets/AppIcon.png`.
