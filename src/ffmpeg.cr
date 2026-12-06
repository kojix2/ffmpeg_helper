require "./localization"

module FFmpegGUI::FFmpeg
  EXECUTABLE = "ffmpeg"
end

require "./ffmpeg/preset"
require "./ffmpeg/conversion"
require "./ffmpeg/probe"
require "./ffmpeg/preview_frame"
