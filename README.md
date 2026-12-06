# FFmpeg Helper

A small native GUI for building and running FFmpeg commands. 

Built with [Crystal](https://crystal-lang.org/) and [UIng](https://github.com/kojix2/uing).

<img width="486" height="354" src="https://github.com/user-attachments/assets/00a11a5e-4e19-44d3-bb98-c8e4064ef988" />

Requires Crystal 1.21+, `ffmpeg`, `ffprobe`, and [UIng's platform dependencies](https://kojix2.github.io/uing/books/guide_en/installation.html).

```sh
shards install
make
bin/ffmpeg_helper
```

Open a file from the toolbar or drop it onto the window. If you drop multiple items, FFmpeg Helper opens the first file and skips folders.

Output presets combine a file format with stream encoders or stream copy. For example, the two MP4 presets use H.264 or HEVC, while the MKV preset copies the first video and audio streams without re-encoding. Crop, scale, and frame-rate filters require video encoding. Trim points in stream copy mode are subject to keyframe seeking.

The FFmpeg-facing code lives in [`src/ffmpeg/`](src/ffmpeg). The preset catalog defines the formats, encoders, and available controls. The conversion builder, `ffprobe` metadata reader, and single-frame preview each have their own module. The GUI uses these modules to run the standalone FFmpeg tools.

Supports English, Japanese, Simplified Chinese, and Spanish (`--lang en|ja|zh|es`). 

[MIT](LICENSE)
