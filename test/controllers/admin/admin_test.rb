require "test_helper"

# 管理画面（/admin）
class AdminTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @admin = create_user("boss")
    @admin.update!(admin: true)
    @alice = create_user("alice")
    @bob = create_user("bob")
    @alice_deck = create_battle_deck(@alice)
    @bob_deck = create_battle_deck(@bob)
    @cpu = create_cpu_setup
  end

  PAGES = %w[/admin /admin/users /admin/cards /admin/games].freeze

  test "ログインしていなければログイン画面へ" do
    PAGES.each do |path|
      get path
      assert_redirected_to new_user_session_url, path
    end
  end

  # 404 の応答ではセッションが保存されないので、リクエストごとにログインし直す
  test "管理者でなければ 404（管理画面があることも見せない）" do
    PAGES.each do |path|
      sign_in @alice
      get path
      assert_response :not_found, path
    end
    sign_in @alice
    get "/admin/users/#{@bob.id}"
    assert_response :not_found
    sign_in @alice
    delete "/admin/users/#{@bob.id}"
    assert_response :not_found
    assert User.exists?(@bob.id)
    sign_in @alice
    patch "/admin/users/#{@alice.id}/toggle_admin"
    assert_response :not_found
    assert_not @alice.reload.admin?
  end

  test "管理者は全ページを見られ、ヘッダーに「管理」が出る" do
    sign_in @admin
    Game.start_for(user: @alice, deck: @alice_deck, difficulty: "easy")
    Game.random_match!(user: @bob, deck: @bob_deck)
    PAGES.each do |path|
      get path
      assert_response :success, path
    end
    get "/admin/users/#{@alice.id}"
    assert_response :success
    assert_select ".app-nav__link", text: "管理"

    sign_in @alice
    get root_path
    assert_select ".app-nav__link", text: "管理", count: 0
  end

  test "利用状況の数字（CPU は数えない）" do
    sign_in @admin
    get "/admin"
    stats = controller.instance_variable_get(:@stats)
    assert_equal User.where.not(email: User::CPU_EMAIL).count, stats[:users]
    assert_not_equal User.count, stats[:users]

    Game.random_match!(user: @alice, deck: @alice_deck)
    get "/admin"
    assert_equal 1, controller.instance_variable_get(:@stats)[:matchmaking]
  end

  test "ユーザーの検索" do
    sign_in @admin
    get "/admin/users", params: { q: "ALI" }
    assert_select ".admin-table tbody tr", 1
    assert_select ".admin-table", /alice@example.com/
  end

  test "ユーザーを削除すると、カード・デッキ・対戦も消える" do
    game = Game.create_room!(user: @alice, deck: @alice_deck)
    game.join!(guest: @bob, deck: @bob_deck)
    sign_in @admin
    delete "/admin/users/#{@alice.id}"
    assert_redirected_to admin_users_url
    assert_equal "alice@example.com を削除しました", flash[:notice]
    assert_not User.exists?(@alice.id)
    assert_not Game.exists?(game.id)
    assert_equal 0, Card.where(user_id: @alice.id).count
  end

  test "自分と CPU は削除できない" do
    sign_in @admin
    delete "/admin/users/#{@admin.id}"
    assert_equal "自分のアカウントは管理画面から削除できません", flash[:alert]
    delete "/admin/users/#{@cpu.id}"
    assert_equal "CPU のアカウントは削除できません（CPU 対戦が使えなくなるため）", flash[:alert]
    assert User.exists?(@admin.id)
    assert User.exists?(@cpu.id)
  end

  test "管理者の切り替え（自分は外せない）" do
    sign_in @admin
    patch "/admin/users/#{@alice.id}/toggle_admin"
    assert @alice.reload.admin?
    assert_equal "alice@example.com を管理者にしました", flash[:notice]
    patch "/admin/users/#{@alice.id}/toggle_admin"
    assert_not @alice.reload.admin?

    patch "/admin/users/#{@admin.id}/toggle_admin"
    assert @admin.reload.admin?
    assert_equal "自分を管理者から外すことはできません", flash[:alert]
  end

  test "カードを削除するとデッキからも外れる" do
    card = @alice_deck.cards.first
    sign_in @admin
    delete "/admin/cards/#{card.id}", headers: { "Referer" => admin_cards_url(q: "x") }
    assert_redirected_to admin_cards_url(q: "x")
    assert_equal "「#{card.name}」を削除しました", flash[:notice]
    assert_not Card.exists?(card.id)
    assert_not @alice_deck.reload.cards.include?(card)
  end

  test "対戦中に使われているカードと CPU のカードは削除できない" do
    game = Game.start_for(user: @alice, deck: @alice_deck, difficulty: "easy")
    used = Card.find(game.state["player_hand"].first)
    sign_in @admin
    delete "/admin/cards/#{used.id}"
    assert_match "対戦中のゲームで使われているため", flash[:alert]
    assert Card.exists?(used.id)

    delete "/admin/cards/#{@cpu.cards.first.id}"
    assert_match "CPU のカードは削除できません", flash[:alert]
  end

  test "カードの検索と絞り込み" do
    sign_in @admin
    get "/admin/cards", params: { q: "alice", type: "spell" }
    assert_select ".admin-card", 5
  end

  test "対戦中・待機中の対戦は終了（削除）でき、終了した対戦は消せない" do
    playing = Game.start_for(user: @alice, deck: @alice_deck, difficulty: "easy")
    waiting = Game.create_room!(user: @bob, deck: @bob_deck)
    finished = Game.start_for(user: @bob, deck: @bob_deck, difficulty: "easy")
    finished.update!(status: "finished")

    sign_in @admin
    delete "/admin/games/#{playing.id}"
    assert_equal "対戦 ##{playing.id} を終了しました", flash[:notice]
    assert_not Game.exists?(playing.id)

    delete "/admin/games/#{waiting.id}", params: { status: "waiting" }
    assert_redirected_to admin_games_url(status: "waiting")
    assert_not Game.exists?(waiting.id)

    delete "/admin/games/#{finished.id}"
    assert_equal "終了した対戦は削除できません（戦績が変わるため）", flash[:alert]
    assert Game.exists?(finished.id)
  end

  test "対戦の絞り込み" do
    Game.start_for(user: @alice, deck: @alice_deck, difficulty: "easy")
    Game.create_room!(user: @bob, deck: @bob_deck)
    sign_in @admin
    get "/admin/games", params: { status: "waiting" }
    assert_select ".admin-table tbody tr", Game.where(status: "waiting").count
    get "/admin/games", params: { mode: "cpu" }
    assert_select ".admin-table tbody tr", Game.where(mode: "cpu").count
    assert_operator Game.where(mode: "cpu").count, :<, Game.count
  end
end
