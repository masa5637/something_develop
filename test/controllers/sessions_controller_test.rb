require "test_helper"

# ログイン画面（Devise の users/sessions#new）
# ※ /login（SessionsController#new）にはビューがないため、実際に使われている Devise の画面を確認する
class SessionsControllerTest < ActionDispatch::IntegrationTest
  test "should get new" do
    get new_user_session_url
    assert_response :success
  end
end
