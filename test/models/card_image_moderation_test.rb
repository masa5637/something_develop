require "test_helper"

class CardImageModerationTest < ActiveSupport::TestCase
  include ModerationHelper
  include ActionDispatch::TestProcess::FixtureFile

  def new_card
    users(:one).cards.new(name: "絵付き", card_type: "monster", tier: 100, attack: 60, defense: 40,
                          image: fixture_file_upload("card.png", "image/png"))
  end

  test "不適切な画像だと保存できない" do
    with_moderation(FakeModerationClient.rejecting) do
      card = new_card
      assert_not card.save
      assert_includes card.errors.full_messages.first, "不適切な内容"
    end
  end

  test "問題ない画像なら保存できる" do
    with_moderation(FakeModerationClient.approving) do
      assert new_card.save
    end
  end

  test "画像を変えない更新では判定しない" do
    card = cards(:one)
    with_moderation(FakeModerationClient.rejecting) do |client|
      assert card.update(name: "改名")
      assert_empty client.requests
    end
  end

  test "コピー（既存の画像）では判定しない" do
    card = cards(:one)
    card.image.attach(fixture_file_upload("card.png", "image/png"))
    with_moderation(FakeModerationClient.rejecting) do |client|
      assert card.duplicate.persisted?
      assert_empty client.requests
    end
  end
end
