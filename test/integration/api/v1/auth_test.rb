require "test_helper"

class Api::V1::AuthTest < ActionDispatch::IntegrationTest
  test "sign_up でユーザーとトークンが作られる" do
    assert_difference -> { User.count } => 1, -> { ApiToken.count } => 1 do
      post "/api/v1/auth/sign_up", params: { email: "new@example.com", password: "secret123",
                                             password_confirmation: "secret123", username: "新人", device_name: "iPhone" }, as: :json
    end
    assert_response :created
    assert_equal "Bearer", json["token_type"]
    assert json["token"].present?
    assert_equal "new@example.com", json.dig("user", "email")
    assert_equal "iPhone", ApiToken.last.name
    assert_not_equal json["token"], ApiToken.last.token_digest

    get "/api/v1/me", headers: { "Authorization" => "Bearer #{json['token']}" }
    assert_response :ok
  end

  test "sign_up のバリデーションエラーは 422" do
    post "/api/v1/auth/sign_up", params: { email: "bad", password: "123" }, as: :json
    assert_error 422, "validation_failed"
    assert json.dig("error", "details", "fields").key?("email")
    assert json.dig("error", "details", "fields").key?("password")
  end

  test "sign_in 成功" do
    post "/api/v1/auth/sign_in", params: { email: "one@example.com", password: "password" }, as: :json
    assert_response :ok
    assert_equal users(:one).id, json.dig("user", "id")
  end

  test "sign_in のパスワード違いと存在しないメールは同じ 401" do
    post "/api/v1/auth/sign_in", params: { email: "one@example.com", password: "wrong" }, as: :json
    assert_error :unauthorized, "invalid_credentials"
    message = json.dig("error", "message")

    post "/api/v1/auth/sign_in", params: { email: "nobody@example.com", password: "wrong" }, as: :json
    assert_error :unauthorized, "invalid_credentials"
    assert_equal message, json.dig("error", "message")
    assert_equal "Bearer", response.headers["WWW-Authenticate"]
  end

  test "CPU ユーザーではログインできない" do
    User.create!(email: User::CPU_EMAIL, password: "cpupassword", username: "CPU")
    post "/api/v1/auth/sign_in", params: { email: User::CPU_EMAIL, password: "cpupassword" }, as: :json
    assert_error :unauthorized, "invalid_credentials"
  end

  test "トークンなし・不正・期限切れは 401" do
    get "/api/v1/me"
    assert_error :unauthorized, "unauthorized"
    assert_equal "Bearer", response.headers["WWW-Authenticate"]

    get "/api/v1/me", headers: { "Authorization" => "Bearer nope" }
    assert_error :unauthorized, "unauthorized"

    token, raw = ApiToken.issue!(user: users(:one))
    token.update!(expires_at: 1.minute.ago)
    get "/api/v1/me", headers: auth_headers(users(:one), token: raw)
    assert_error :unauthorized, "unauthorized"
  end

  test "sign_out したトークンだけが使えなくなる" do
    _, raw1 = ApiToken.issue!(user: users(:one))
    _, raw2 = ApiToken.issue!(user: users(:one))

    delete "/api/v1/auth/sign_out", headers: auth_headers(users(:one), token: raw1)
    assert_response :no_content

    get "/api/v1/me", headers: auth_headers(users(:one), token: raw1)
    assert_response :unauthorized
    get "/api/v1/me", headers: auth_headers(users(:one), token: raw2)
    assert_response :ok
  end

  test "me" do
    get "/api/v1/me", headers: auth_headers(users(:one))
    assert_response :ok
    assert_equal %w[created_at email id username], json["user"].keys.sort
  end

  test "退会でユーザー・カード・デッキ・関係するゲーム・トークンが消える" do
    host = create_user("host")
    guest = create_user("guest")
    other = create_user("other")
    host_deck = create_battle_deck(host)
    guest_deck = create_battle_deck(guest)
    game = Game.create_room!(user: host, deck: host_deck)
    game.join!(guest: guest, deck: guest_deck)
    other_game = Game.create_room!(user: other, deck: create_battle_deck(other))
    headers = auth_headers(guest)

    delete "/api/v1/me", params: { password: "password" }, headers: headers, as: :json
    assert_response :no_content

    assert_not User.exists?(guest.id)
    assert_equal 0, Card.where(user_id: guest.id).count
    assert_equal 0, Deck.where(user_id: guest.id).count
    assert_equal 0, ApiToken.where(user_id: guest.id).count
    assert_not Game.exists?(game.id)
    assert Game.exists?(other_game.id)
    assert User.exists?(host.id)

    get "/api/v1/me", headers: headers
    assert_response :unauthorized
  end

  test "パスワード違いの退会は 401 で何も消えない" do
    delete "/api/v1/me", params: { password: "wrong" }, headers: auth_headers(users(:one)), as: :json
    assert_error :unauthorized, "invalid_credentials"
    assert User.exists?(users(:one).id)
  end

  test "ApiToken は最終利用日時を1分以上空いた時だけ更新する" do
    token, raw = ApiToken.issue!(user: users(:one))
    get "/api/v1/me", headers: auth_headers(users(:one), token: raw)
    first = token.reload.last_used_at
    assert first.present?

    get "/api/v1/me", headers: auth_headers(users(:one), token: raw)
    assert_equal first, token.reload.last_used_at
  end
end
