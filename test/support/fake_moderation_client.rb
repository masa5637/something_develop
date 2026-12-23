# Claude API を呼ばずに ImageModerator を試すための偽クライアント
class FakeModerationClient
  Block = Struct.new(:type, :text)
  Message = Struct.new(:stop_reason, :content)

  attr_reader :requests

  def initialize(stop_reason: :end_turn, json: nil, error: nil)
    @stop_reason = stop_reason
    @json = json
    @error = error
    @requests = []
  end

  def messages = self

  def create(**params)
    @requests << params
    raise @error if @error

    Message.new(@stop_reason, [Block.new(:text, @json.to_json)])
  end

  def self.rejecting = new(json: { appropriate: false, category: "sexual", reason: "性的な描写" })
  def self.approving = new(json: { appropriate: true, category: "none", reason: "問題なし" })
end

module ModerationHelper
  def with_moderation(client)
    ImageModerator.enabled = true
    ImageModerator.client = client
    yield client
  ensure
    ImageModerator.enabled = nil
    ImageModerator.client = nil
  end
end
