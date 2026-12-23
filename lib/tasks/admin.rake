# 管理者の設定（最初の1人はこのコマンドで。2人目からは管理画面でも変えられる）
#   bin/rails "admin:grant[you@example.com]"
#   bin/rails "admin:revoke[you@example.com]"
#   bin/rails admin:list
namespace :admin do
  desc "メールアドレスの人を管理者にする"
  task :grant, [:email] => :environment do |_t, args|
    user = User.find_by(email: args[:email].to_s.strip.downcase)
    abort "ユーザーが見つかりません: #{args[:email]}" if user.nil?

    user.update!(admin: true)
    puts "#{user.email} を管理者にしました"
  end

  desc "メールアドレスの人を管理者から外す"
  task :revoke, [:email] => :environment do |_t, args|
    user = User.find_by(email: args[:email].to_s.strip.downcase)
    abort "ユーザーが見つかりません: #{args[:email]}" if user.nil?

    user.update!(admin: false)
    puts "#{user.email} を管理者から外しました"
  end

  desc "管理者の一覧"
  task list: :environment do
    admins = User.where(admin: true).order(:id)
    puts admins.any? ? admins.map { |u| "#{u.id}\t#{u.email}\t#{u.username}" } : "管理者はいません"
  end
end
