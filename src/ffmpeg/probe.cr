require "json"

module FFmpegGUI::FFmpeg
  record MediaInfo, duration : Float64?, summary : String, video : Bool,
    video_size : Tuple(Int32, Int32)?

  module Probe
    EXECUTABLE = "ffprobe"

    def self.args(path : String) : Array(String)
      ["-v", "error", "-show_format", "-show_streams", "-of", "json", File.expand_path(path)]
    end

    def self.parse(text : String) : MediaInfo
      json = JSON.parse(text)
      duration = json["format"]?.try(&.["duration"]?).try(&.as_s?).try(&.to_f64?)
      duration = nil unless duration && duration.finite? && duration > 0
      streams = json["streams"]?.try(&.as_a?) || [] of JSON::Any
      first_video = streams.find { |stream| stream["codec_type"]?.try(&.as_s?) == "video" }
      summary = streams.join("\n") { |stream| describe_stream(stream) }
      MediaInfo.new(duration, summary, !first_video.nil?, first_video.try { |stream| video_size(stream) })
    end

    private def self.describe_stream(stream : JSON::Any) : String
      type = stream["codec_type"]?.try(&.as_s?) || "?"
      label = type.in?("video", "audio") ? I18n.t!("media.#{type}") : type
      codec = stream["codec_name"]?.try(&.as_s?) || "?"
      if type == "video" && (size = video_size(stream))
        "#{label}: #{codec}  #{size[0]} × #{size[1]}"
      else
        "#{label}: #{codec}"
      end
    end

    private def self.video_size(stream : JSON::Any) : Tuple(Int32, Int32)?
      width = stream["width"]?.try(&.as_i?)
      height = stream["height"]?.try(&.as_i?)
      {width, height} if width && height
    end
  end
end
