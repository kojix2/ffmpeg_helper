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

Supports English, Japanese, Simplified Chinese, and Spanish (`--lang en|ja|zh|es`). 

[MIT](LICENSE)
