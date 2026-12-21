require "test_helper"

class CardTest < ActiveSupport::TestCase
  test "duplicate は保存されたコピーを返し、画像も同じ blob を使う" do
    card = cards(:one)
    card.image.attach(io: file_fixture("card.png").open, filename: "card.png", content_type: "image/png")

    copy = card.duplicate
    assert copy.persisted?
    assert_not_equal card.id, copy.id
    assert_equal card.name, copy.name
    assert_equal card.image.blob, copy.image.blob
  end

  test "duplicate は不正なカードなら保存せず errors を持つ" do
    card = cards(:one)
    card.update_column(:attack, 99)
    copy = card.duplicate
    assert_not copy.persisted?
    assert copy.errors.any?
  end
end
