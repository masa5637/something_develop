require "test_helper"

class ImageModeratorTest < ActiveSupport::TestCase
  include ModerationHelper

  PNG = File.binread(Rails.root.join("test/fixtures/files/card.png"))

  test "キーがない（無効）ときは API を呼ばずに skipped" do
    client = FakeModerationClient.rejecting
    ImageModerator.client = client
    result = ImageModerator.check(PNG, "image/png")
    assert_equal :skipped, result.status
    assert_empty client.requests
  ensure
    ImageModerator.client = nil
  end

  test "不適切と判定されたら rejected" do
    with_moderation(FakeModerationClient.rejecting) do |client|
      result = ImageModerator.check(PNG, "image/png")
      assert result.rejected?
      assert_equal "sexual", result.category

      req = client.requests.first
      assert_equal "claude-opus-5-6", req[:model]
      image = req[:messages].first[:content].first
      assert_equal "image/png", image.dig(:source, :media_type)
      assert_equal Base64.strict_encode64(PNG), image.dig(:source, :data)
      assert_equal "json_schema", req.dig(:output_config, :format, :type)
    end
  end

  test "問題なければ ok" do
    with_moderation(FakeModerationClient.approving) do
      assert_equal :ok, ImageModerator.check(PNG, "image/png").status
    end
  end

  test "判定を断られたら rejected" do
    with_moderation(FakeModerationClient.new(stop_reason: :refusal)) do
      assert ImageModerator.check(PNG, "image/png").rejected?
    end
  end

  test "API の障害では skipped" do
    error = Anthropic::Errors::APIConnectionError.new(url: URI("https://api.anthropic.com/v1/messages"))
    with_moderation(FakeModerationClient.new(error: error)) do
      assert_equal :skipped, ImageModerator.check(PNG, "image/png").status
    end
  end

  test "Claude が読めない形式（HEIC）は送らずに skipped" do
    with_moderation(FakeModerationClient.rejecting) do |client|
      assert_equal :skipped, ImageModerator.check(PNG, "image/heic").status
      assert_empty client.requests
    end
  end

  test "結果は毎回ログに残る（判定しなかったときも）" do
    log = capture_log { ImageModerator.check(PNG, "image/png") }
    assert_match(/\[ImageModerator\] status=skipped .*reason="disabled"/, log)

    with_moderation(FakeModerationClient.rejecting) do
      log = capture_log { ImageModerator.check(PNG, "image/png") }
      assert_match(/status=rejected category="sexual"/, log)
      assert_includes log, "bytes=#{PNG.bytesize}"
    end
  end

  private

  def capture_log
    io = StringIO.new
    original = Rails.logger
    Rails.logger = ActiveSupport::Logger.new(io)
    yield
    io.string
  ensure
    Rails.logger = original
  end
end
