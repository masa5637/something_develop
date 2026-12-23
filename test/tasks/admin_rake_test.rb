require "test_helper"
require "rake"

# bin/rails "admin:grant[メール]" / "admin:revoke[メール]"
class AdminRakeTest < ActiveSupport::TestCase
  setup do
    Rails.application.load_tasks unless Rake::Task.task_defined?("admin:grant")
    @user = create_user("alice")
  end

  def run_task(name, *args)
    task = Rake::Task[name]
    task.reenable
    capture_io { task.invoke(*args) }
  end

  test "grant と revoke（メールの大文字・空白は無視）" do
    run_task("admin:grant", " Alice@Example.com ")
    assert @user.reload.admin?
    run_task("admin:revoke", "alice@example.com")
    assert_not @user.reload.admin?
  end
end
