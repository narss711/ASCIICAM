# ASCII CAM

ASCII CAM is a standalone retro camera and local Web filter lab. It accepts
images, videos, pasted media, dropped files, and live camera input, then renders
the result through canvas-based ASCII and shape filters.

## Run

```bash
cd "/Users/lutan/Documents/New project/ASCII-CAM"
python3 -m http.server 5173
```

Open `http://localhost:5173`.

Camera APIs require a secure context. `localhost` works in modern browsers.

## Styles

- Characters
- Dither
- Block
- Dots
- Mixed
- Pixel Art
- Mosaic
- LEGO
- Cross
- Diamond
- Lines
- Diagonal
- Braille
- Voxel
- Disco

## Export

- `Export PNG` saves the current filtered canvas frame.
- `Record` records the filtered canvas stream and saves MP4 when the browser
  supports H.264 MediaRecorder, otherwise WebM.
- In the Capacitor iOS shell, exports are written into the app Documents folder
  and surfaced through the iOS share/save sheet when native plugin proxies are
  available.

## Reference Analysis

The public ASCII Magic app exposes a canvas editor with image/video input, a
hidden source video element, an output canvas, render mode presets, and export
actions. Its style system is organized around a shared source-to-canvas pipeline:
load media, sample it down to a grid, transform brightness/color through
settings, then render each cell using a mode-specific primitive such as text,
block cells, dots, line strokes, mosaic tiles, LEGO-like studs, Braille cells,
or animated disco colors.

This local implementation follows the same architecture without depending on
the remote bundle: every requested style is implemented as a local renderer over
the sampled canvas grid.

## References

- ASCII Magic: https://www.ascii-magic.com/app
- ASCII-Video: https://github.com/AlexEidt/ASCII-Video
