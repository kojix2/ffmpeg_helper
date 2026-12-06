module FFmpegGUI::FFmpeg
  record Crop, x : Int32, y : Int32, width : Int32, height : Int32 do
    def valid? : Bool
      x >= 0 && y >= 0 && width >= 2 && height >= 2
    end

    def filter : String
      "crop=#{width}:#{height}:#{x}:#{y}:exact=1"
    end
  end

  class Conversion
    VALUELESS_OPTIONS = ["-hide_banner", "-nostdin", "-y", "-n", "-nostats", "-an", "-vn"]

    property input = ""
    property output = ""
    property preset = MP4_H264
    property crf = 23
    property speed = "medium"
    property width = 0
    property fps = 0
    property audio_bitrate = 192
    property audio_sample_rate = 0
    property audio_channels = 0
    property? mute = false
    property start = ""
    property finish = ""
    property? overwrite = false
    property? strip_metadata = false
    property crop : Crop?

    def self.seconds(text : String) : Float64?
      return if text.strip.empty?
      parts = text.strip.split(':')
      raise ArgumentError.new(I18n.t!("settings.time_format")) unless 1 <= parts.size <= 3
      values = parts.map do |part|
        value = part.to_f64?
        raise ArgumentError.new(I18n.t!("settings.time_nonnegative")) unless value && value.finite? && value >= 0
        value
      end
      if values.size > 1 && values[1..].any? { |value| value >= 60 }
        raise ArgumentError.new(I18n.t!("settings.time_minute_second"))
      end
      values.reduce(0.0) { |total, value| total * 60 + value }
    end

    def duration(total : Float64?) : Float64?
      from = Conversion.seconds(start) || 0.0
      ending = Conversion.seconds(finish) || total
      ending.try { |value| value - from }
    end

    def validate!(total : Float64? = nil)
      validate_paths!
      validate_trim!(total)
    end

    private def validate_paths!
      raise ArgumentError.new(I18n.t!("settings.input_required")) unless File.file?(input)
      raise ArgumentError.new(I18n.t!("settings.output_required")) if output.empty?
      raise ArgumentError.new(I18n.t!("settings.output_directory")) unless Dir.exists?(File.dirname(File.expand_path(output)))
      same = File.expand_path(input) == File.expand_path(output)
      same ||= File.exists?(output) && File.same?(input, output, follow_symlinks: true)
      raise ArgumentError.new(I18n.t!("settings.distinct_files")) if same
      raise ArgumentError.new(I18n.t!("settings.output_exists")) if File.exists?(output) && !overwrite?
      expected = ".#{preset.extension}"
      raise ArgumentError.new(I18n.t!("settings.extension", extension: expected)) unless File.extname(output).downcase == expected
    end

    private def validate_trim!(total : Float64?)
      from = Conversion.seconds(start) || 0.0
      ending = Conversion.seconds(finish)
      raise ArgumentError.new(I18n.t!("settings.end_after_start")) if ending && ending <= from
      raise ArgumentError.new(I18n.t!("settings.start_after_duration")) if total && from >= total
      raise ArgumentError.new(I18n.t!("settings.end_after_duration")) if total && ending && ending > total + 0.05
    end

    def args : Array(String)
      validate_crop!
      args = ["-hide_banner", "-nostdin", overwrite? ? "-y" : "-n", "-progress", "pipe:1", "-nostats"]
      append_input_options(args)
      case preset.mode
      when .video?
        append_video_encoding(args)
      when .audio?
        append_audio_encoding(args)
      when .gif?
        append_gif_encoding(args)
      when .stream_copy?
        args.concat(["-map", "0:v:0?", "-map", "0:a:0?", "-c", "copy"])
        args << "-an" if mute?
      end
      args.concat(["-map_metadata", "-1"]) if strip_metadata?
      args << File.expand_path(output.empty? ? "output.#{preset.extension}" : output)
    end

    private def append_input_options(args : Array(String))
      from = Conversion.seconds(start) || 0.0
      ending = Conversion.seconds(finish)
      raise ArgumentError.new(I18n.t!("settings.end_after_start")) if ending && ending <= from
      args.concat(["-ss", from.to_s]) if from > 0
      args.concat(["-i", File.expand_path(input.empty? ? "input.mp4" : input)])
      args.concat(["-t", (ending - from).to_s]) if ending
    end

    private def validate_crop!
      return unless selected = crop
      raise ArgumentError.new(I18n.t!("settings.crop_requires_reencoding")) unless preset.video_filters?
      raise ArgumentError.new(I18n.t!("settings.crop_invalid")) unless selected.valid?
    end

    private def append_video_encoding(args : Array(String))
      args.concat(["-map", "0:v:0", "-map", "0:a:0?"])
      append_video_codec_options(args)
      filters = [] of String
      if selected = crop
        filters << selected.filter
      end
      filters << (width > 0 ? "scale=#{width}:-2" : "scale=trunc(iw/2)*2:trunc(ih/2)*2")
      filters << "fps=#{fps}" if fps > 0
      args.concat(["-vf", filters.join(',')])
      if (encoder = preset.audio_encoder) && preset.encode_audio?(mute?)
        append_audio_codec_options(args, encoder)
      else
        args << "-an"
      end
    end

    private def append_video_codec_options(args : Array(String))
      encoder = preset.video_encoder || raise "Missing video encoder in preset #{preset.key}"
      args.concat(["-c:v", encoder])
      args.concat(["-preset", speed]) if preset.encoder_preset?
      args.concat(["-crf", crf.to_s]) if preset.crf?
      args.concat(["-b:v", "0"]) if encoder == "libvpx-vp9"
      args.concat(["-pix_fmt", "yuv420p"])
      if preset.muxer == "mp4"
        args.concat(["-movflags", "+faststart"])
        args.concat(["-tag:v", "hvc1"]) if encoder == "libx265"
      end
    end

    private def append_audio_encoding(args : Array(String))
      encoder = preset.audio_encoder || raise "Missing audio encoder in preset #{preset.key}"
      args.concat(["-map", "0:a:0", "-vn"])
      append_audio_codec_options(args, encoder)
    end

    private def append_gif_encoding(args : Array(String))
      filters = [] of String
      if selected = crop
        filters << selected.filter
      end
      filters << "fps=#{fps}" if fps > 0
      filters << "scale=#{width}:-1:flags=lanczos" if width > 0
      filters << "split[a][b];[a]palettegen[p];[b][p]paletteuse"
      args.concat(["-map", "0:v:0", "-an", "-vf", filters.join(','), "-loop", "0"])
    end

    private def append_audio_codec_options(args : Array(String), encoder : String)
      args.concat(["-c:a", encoder])
      args.concat(["-b:a", "#{audio_bitrate}k"]) if preset.audio_bitrate?
      args.concat(["-ar", audio_sample_rate.to_s]) if audio_sample_rate > 0
      args.concat(["-ac", audio_channels.to_s]) if audio_channels > 0
    end

    def command : String
      arguments = args
      lines = [EXECUTABLE]
      index = 0
      while index < arguments.size - 1
        option = arguments[index]
        if VALUELESS_OPTIONS.includes?(option)
          lines << Process.quote(option)
        else
          lines << Process.quote([option, arguments[index + 1]])
          index += 1
        end
        index += 1
      end
      lines << Process.quote(arguments.last)
      {% if flag?(:win32) %}
        lines.join(" ^\r\n  ")
      {% else %}
        lines.join(" \\\n  ")
      {% end %}
    end
  end
end
