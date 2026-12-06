require "spec"
require "file/tempfile"
require "../src/ffmpeg"

describe FFmpegGUI::FFmpeg::Conversion do
  it "keeps exposed preset options in sync with FFmpeg arguments" do
    settings = FFmpegGUI::FFmpeg::Conversion.new
    FFmpegGUI::FFmpeg::PRESETS.each do |preset|
      settings.preset = preset
      args = settings.args
      File.extname(args.last).should eq(".#{preset.extension}")
      args.includes?("-preset").should eq(preset.encoder_preset?)
      args.includes?("-crf").should eq(preset.crf?)
      args.includes?("-vf").should eq(preset.video_filters?)
      args.includes?("-b:a").should eq(preset.audio_bitrate?)
      if index = args.index("-c:v")
        args[index + 1].should eq(preset.video_encoder)
      end
      if index = args.index("-c:a")
        args[index + 1].should eq(preset.audio_encoder)
      end
      args.includes?("copy").should eq(preset.mode.stream_copy?)
    end
  end

  it "keeps shell metacharacters and spaces in a single input argument" do
    settings = FFmpegGUI::FFmpeg::Conversion.new
    settings.input = File.expand_path("a '日本語'; $(touch nope).mp4", Dir.tempdir)
    settings.output = File.expand_path("my output.mp4", Dir.tempdir)
    args = settings.args
    args[args.index!("-i") + 1].should eq(settings.input)
    args.last.should eq(settings.output)
    command = settings.command
    {% if flag?(:win32) %}
      Process.parse_arguments(command.gsub(" ^\r\n  ", " ")).should eq(["ffmpeg"] + args)
    {% else %}
      command.should contain("-progress pipe:1 \\\n  -nostats")
      Process.parse_arguments(command.gsub(" \\\n  ", " ")).should eq(["ffmpeg"] + args)
    {% end %}
    args.should contain("-n")
    args.should_not contain("-y")
  end

  it "converts an absolute out point to duration and seeks before input" do
    settings = FFmpegGUI::FFmpeg::Conversion.new
    settings.start = "00:01:02.5"
    settings.finish = "70"
    args = settings.args
    args[args.index!("-ss") + 1].should eq("62.5")
    args[args.index!("-t") + 1].should eq("7.5")
    args.index!("-ss").should be < args.index!("-i")
    settings.duration(120.0).should eq(7.5)
  end

  it "rejects nonfinite, negative, and invalid timestamps" do
    ["NaN", "Infinity", "-1", "00:60:00", "x", "1:2:3:4"].each do |value|
      expect_raises(ArgumentError) { FFmpegGUI::FFmpeg::Conversion.seconds(value) }
    end
    FFmpegGUI::FFmpeg::Conversion.seconds("").should be_nil
    settings = FFmpegGUI::FFmpeg::Conversion.new
    settings.start = "10"
    settings.finish = "9"
    expect_raises(ArgumentError) { settings.args }
  end

  it "never includes encoder or filter options in stream copy mode" do
    settings = FFmpegGUI::FFmpeg::Conversion.new
    settings.preset = FFmpegGUI::FFmpeg::MKV_COPY
    settings.width = 640
    settings.fps = 30
    settings.args.should contain("copy")
    settings.args.should_not contain("-vf")
    settings.args.should_not contain("-crf")
  end

  it "does not let the video mute checkbox suppress extracted audio" do
    settings = FFmpegGUI::FFmpeg::Conversion.new
    settings.mute = true
    [FFmpegGUI::FFmpeg::MP3, FFmpegGUI::FFmpeg::WAV_PCM].each do |preset|
      settings.preset = preset
      settings.args.should_not contain("-an")
      settings.args.should contain("0:a:0")
    end
  end

  it "builds H.265 MP4 and FLAC outputs" do
    settings = FFmpegGUI::FFmpeg::Conversion.new
    settings.preset = FFmpegGUI::FFmpeg::MP4_HEVC
    settings.args.should contain("libx265")
    settings.args.should contain("hvc1")
    settings.preset = FFmpegGUI::FFmpeg::FLAC
    settings.args.should contain("flac")
    settings.args.should_not contain("-b:a")
  end

  it "applies channel count and sample rate only when encoding audio" do
    settings = FFmpegGUI::FFmpeg::Conversion.new
    settings.audio_sample_rate = 44100
    settings.audio_channels = 1
    [FFmpegGUI::FFmpeg::MP4_H264, FFmpegGUI::FFmpeg::WEBM_VP9, FFmpegGUI::FFmpeg::MP3, FFmpegGUI::FFmpeg::WAV_PCM, FFmpegGUI::FFmpeg::MP4_HEVC, FFmpegGUI::FFmpeg::FLAC].each do |preset|
      settings.preset = preset
      args = settings.args
      args[args.index!("-ar") + 1].should eq("44100")
      args[args.index!("-ac") + 1].should eq("1")
    end
    settings.mute = true
    settings.preset = FFmpegGUI::FFmpeg::MP4_H264
    settings.args.should_not contain("-ar")
    settings.args.should_not contain("-ac")
    [FFmpegGUI::FFmpeg::GIF, FFmpegGUI::FFmpeg::MKV_COPY].each do |preset|
      settings.preset = preset
      settings.args.should_not contain("-ar")
      settings.args.should_not contain("-ac")
    end
  end

  it "crops before scaling or GIF palette generation and rejects stream copy" do
    settings = FFmpegGUI::FFmpeg::Conversion.new
    settings.crop = FFmpegGUI::FFmpeg::Crop.new(16, 18, 80, 54)
    settings.width = 128
    [FFmpegGUI::FFmpeg::MP4_H264, FFmpegGUI::FFmpeg::WEBM_VP9, FFmpegGUI::FFmpeg::MP4_HEVC].each do |preset|
      settings.preset = preset
      filter = settings.args[settings.args.index!("-vf") + 1]
      filter.should start_with("crop=80:54:16:18:exact=1,scale=")
    end
    settings.preset = FFmpegGUI::FFmpeg::GIF
    filter = settings.args[settings.args.index!("-vf") + 1]
    filter.should start_with("crop=80:54:16:18:exact=1,")
    filter.should contain("palettegen")
    settings.preset = FFmpegGUI::FFmpeg::MKV_COPY
    expect_raises(ArgumentError, I18n.t!("settings.crop_requires_reencoding")) { settings.args }
    settings.preset = FFmpegGUI::FFmpeg::MP4_H264
    settings.crop = FFmpegGUI::FFmpeg::Crop.new(-1, 0, 80, 54)
    expect_raises(ArgumentError, I18n.t!("settings.crop_invalid")) { settings.args }
  end

  it "rejects input aliases and protects existing outputs" do
    File.tempfile("ffmpeg-source", ".mp4") do |input|
      File.tempfile("ffmpeg-target", ".mp4") do |output|
        settings = FFmpegGUI::FFmpeg::Conversion.new
        settings.input = input.path
        settings.output = input.path
        settings.overwrite = true
        expect_raises(ArgumentError, I18n.t!("settings.distinct_files")) { settings.validate! }
        settings.output = output.path
        settings.overwrite = false
        expect_raises(ArgumentError, I18n.t!("settings.output_exists")) { settings.validate! }
        settings.overwrite = true
        settings.validate!
        settings.start = "30"
        expect_raises(ArgumentError, I18n.t!("settings.start_after_duration")) { settings.validate!(10.0) }
      end
    end
  end

  {% unless flag?(:win32) %}
    it "protects the input even through symlinks and hard links" do
      File.tempfile("ffmpeg-alias-source", ".mp4") do |input|
        alias_path = input.path + ".alias.mp4"
        settings = FFmpegGUI::FFmpeg::Conversion.new
        settings.input = input.path
        settings.output = alias_path
        settings.overwrite = true
        begin
          File.symlink(input.path, alias_path)
          expect_raises(ArgumentError, I18n.t!("settings.distinct_files")) { settings.validate! }
          File.delete(alias_path)
          File.link(input.path, alias_path)
          expect_raises(ArgumentError, I18n.t!("settings.distinct_files")) { settings.validate! }
        ensure
          File.delete(alias_path) if File.exists?(alias_path)
        end
      end
    end
  {% end %}
end
