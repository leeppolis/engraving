# Engraving

**Engraving** is a small macOS app for turning photographs and other images into a monochrome, banknote-inspired engraving. It offers two methods: a halftone dot screen with Twirl distortion, and a sine-wave line pattern. The interface and controls are in English.

## Use the app

1. Download and open `dist/Engraving.dmg` from this repository.
2. Drag `Engraving.app` onto the **Applications** shortcut in the mounted disk image, then open it from Applications.
3. Load an image with **Choose image** or drag an image file into the workspace. Portraits, landscapes, and other images are supported.
4. Adjust the settings in the left panel. The preview updates automatically after a short pause.
5. Select **Save PNG** to export the current result.

The preview is scaled down to keep adjustments responsive. Export renders the image at the original pixel dimensions. The result is monochrome and retains transparency where it exists in the source.

## Controls

| Setting | Range | Default | Effect |
| --- | ---: | ---: | --- |
| **Contrast** | 0–200 | 100 | Changes tonal separation before the image is combined with the screen pattern. 50 is neutral; 100 applies 3× contrast, and the maximum value applies 17×. Values above 100 rise more sharply. |
| **Brightness** | −100 to +100 | 0 | Adds or subtracts brightness before compositing. Each displayed step maps to 5.1 internal brightness levels; extreme settings can clip highlights or shadows. |
| **Shadow adjustment** | −200% to +200% | 0% | Positive values lift darker tones; negative values deepen them. A soft mask from the original grayscale image limits the change to shadows. |
| **Highlight adjustment** | −200% to +200% | 0% | Positive values pull lighter tones down to recover detail; negative values brighten them. A soft mask from the original grayscale image limits the change to highlights. |
| **Texture size** | 1–50 | 10 | In Twirl Engraving, sets dot spacing. In Pattern Engraving, sets both line width and the gap between lines. |
| **Texture angle** | 0°–90° | 45° | In Twirl Engraving, rotates the dot grid. |
| **Twirl angle** | −200° to +200° | +100° | In Twirl Engraving, applies macOS's radial Twirl distortion around the image center. |
| **Texture zoom** | −100% to +100% | 0% | In Pattern Engraving, scales the line pattern from half size to double size. |
| **Wavelength** | 1–500 px | 159.5 px | Sets the fixed sine-wave wavelength in Pattern Engraving. |
| **Amplitude** | 0–200 px | 34 px | Sets the fixed sine-wave displacement in Pattern Engraving. |
| **Scale horizontal / vertical** | 0–100% | 100% / 100% | Horizontal scale controls the sine wave's progression along the lines; vertical scale controls how far they bend. |

The displayed Contrast and Brightness values are mapped to stronger internal adjustments so that useful changes are available across the slider ranges.

## How the effect is made

1. The source is converted to grayscale. Contrast and brightness are applied, followed by separate shadow and highlight adjustments. The latter use tonal masks from the original grayscale image so the selected areas remain identifiable even after strong global changes.
2. **Twirl Engraving** creates the irregular dot screen, renders it on an expanded canvas, then applies macOS Core Image's Twirl distortion before cropping to the photo bounds.
3. **Pattern Engraving** is selected by default. It creates horizontal parallel lines whose width and gap match Texture size. A single fixed wavelength and amplitude drive one continuous sine wave; horizontal and vertical scale control its progression and bend strength. The effect layer extends beyond the photo bounds, then Texture zoom scales it from 0.5× to 2×.
4. The selected texture is combined with the adjusted grayscale image using Hard Mix. A final two-level posterize step ensures the output contains only black and white (plus alpha for transparent source pixels).

The irregular edge treatment is a procedural approximation; it does not call Photoshop's proprietary **Torn Edges** filter. Processing happens locally on the Mac.

## Prebuilt app and security

The compiled `Engraving.app` bundle is distributed in `dist/Engraving.dmg` and can be run on a compatible Mac. It is ad-hoc signed, but it does not have an Apple Developer ID signature or Apple notarization, so macOS may display a Gatekeeper warning when it is opened. The source code is included here for anyone who wants to inspect how the app works before running it.

## Build from source

Requirements: Xcode command-line tools and macOS 14 or later on Apple Silicon.

From this directory, run:

```sh
./build-app.sh
```

The script compiles the icon and app, then ad-hoc signs `Engraving.app` in this directory. No Apple Developer certificate is required for this local build. The app icon source image is `Assets/AppIcon.png`.
