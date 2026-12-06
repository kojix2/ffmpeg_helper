module FFmpegGUI::FFmpeg
  module PreviewFrame
    WIDTH       = 480
    HEIGHT      = 270
    STRIDE      = WIDTH * 4
    FRAME_BYTES = STRIDE * HEIGHT

    def self.args(path : String, seconds : Float64) : Array(String)
      ["-v", "error", "-nostdin", "-ss", seconds.to_s, "-i", File.expand_path(path),
       "-map", "0:v:0", "-frames:v", "1", "-an", "-sn",
       "-vf", "scale=#{WIDTH}:#{HEIGHT}:force_original_aspect_ratio=decrease,pad=#{WIDTH}:#{HEIGHT}:(ow-iw)/2:(oh-ih)/2,setsar=1",
       "-pix_fmt", "rgba", "-f", "rawvideo", "pipe:1"]
    end
  end
end
