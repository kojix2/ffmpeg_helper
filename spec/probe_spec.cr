require "spec"
require "../src/ffmpeg"

describe FFmpegGUI::FFmpeg::Probe do
  it "requests format and stream metadata as JSON for one file" do
    path = File.expand_path("video with spaces.mov", Dir.tempdir)
    FFmpegGUI::FFmpeg::Probe.args(path).should eq(["-v", "error", "-show_format", "-show_streams", "-of", "json", path])
  end

  it "accepts streams with missing duration" do
    info = FFmpegGUI::FFmpeg::Probe.parse(%({"streams":[{"codec_type":"audio","codec_name":"mp3"}],"format":{}}))
    info.duration.should be_nil
    info.summary.should eq("#{I18n.t!("media.audio")}: mp3")
  end

  it "reads the first video dimensions for crop coordinates" do
    info = FFmpegGUI::FFmpeg::Probe.parse(%({"streams":[{"codec_type":"video","codec_name":"h264","width":160,"height":90},{"codec_type":"video","codec_name":"h264","width":1920,"height":1080}],"format":{}}))
    info.video_size.should eq({160, 90})
  end

  it "includes video dimensions even when the stream label is translated" do
    I18n.with_locale(:ja) do
      info = FFmpegGUI::FFmpeg::Probe.parse(%({"streams":[{"codec_type":"video","codec_name":"h264","width":160,"height":90}]}))
      info.summary.should eq("#{I18n.t!("media.video")}: h264  160 × 90")
    end
  end
end
