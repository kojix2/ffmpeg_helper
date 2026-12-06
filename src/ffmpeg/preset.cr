module FFmpegGUI::FFmpeg
  enum OutputMode
    Video
    Audio
    GIF
    StreamCopy
  end

  # The output file extension and the stream encoders are separate choices.
  record OutputPreset, key : String, extension : String, muxer : String, mode : OutputMode,
    video_encoder : String? = nil, audio_encoder : String? = nil do
    def title : String
      I18n.t!("presets.#{key}.title")
    end

    def detail : String
      I18n.t!("presets.#{key}.detail")
    end

    def crf? : Bool
      mode.video?
    end

    def encoder_preset? : Bool
      video_encoder.in?("libx264", "libx265")
    end

    def video_filters? : Bool
      mode.video? || mode.gif?
    end

    def can_exclude_audio? : Bool
      mode.video? || mode.stream_copy?
    end

    def encode_audio?(exclude_audio : Bool) : Bool
      !audio_encoder.nil? && !(exclude_audio && can_exclude_audio?)
    end

    def audio_bitrate? : Bool
      mode.video? || audio_encoder == "libmp3lame"
    end
  end

  MP4_H264 = OutputPreset.new("mp4", "mp4", "mp4", :video, video_encoder: "libx264", audio_encoder: "aac")
  WEBM_VP9 = OutputPreset.new("webm", "webm", "webm", :video, video_encoder: "libvpx-vp9", audio_encoder: "libopus")
  MP3      = OutputPreset.new("mp3", "mp3", "mp3", :audio, audio_encoder: "libmp3lame")
  WAV_PCM  = OutputPreset.new("wav", "wav", "wav", :audio, audio_encoder: "pcm_s16le")
  GIF      = OutputPreset.new("gif", "gif", "gif", :gif, video_encoder: "gif")
  MKV_COPY = OutputPreset.new("mkv", "mkv", "matroska", :stream_copy)
  MP4_HEVC = OutputPreset.new("hevc", "mp4", "mp4", :video, video_encoder: "libx265", audio_encoder: "aac")
  FLAC     = OutputPreset.new("flac", "flac", "flac", :audio, audio_encoder: "flac")
  PRESETS  = {MP4_H264, WEBM_VP9, MP3, WAV_PCM, GIF, MKV_COPY, MP4_HEVC, FLAC}
end
