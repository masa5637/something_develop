require "test_helper"

class UserTest < ActiveSupport::TestCase
  test "destroy_account! はホスト・ゲストのゲームとトークンも消す" do
    host = create_user("host")
    guest = create_user("guest")
    game = Game.create_room!(user: host, deck: create_battle_deck(host))
    game.join!(guest: guest, deck: create_battle_deck(guest))
    ApiToken.issue!(user: guest)

    guest.destroy_account!

    assert_not User.exists?(guest.id)
    assert_not Game.exists?(game.id)
    assert_equal 0, ApiToken.where(user_id: guest.id).count
  end
end
