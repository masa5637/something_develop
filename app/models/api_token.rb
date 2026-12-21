# iOS アプリなど API クライアント用のトークン。
# DB には SHA-256 のハッシュだけを保存し、生のトークンは発行時に一度だけ返す。
class ApiToken < ApplicationRecord
  TTL = 90.days
  TOUCH_INTERVAL = 1.minute

  belongs_to :user

  scope :active, -> { where("expires_at > ?", Time.current) }

  # 戻り値: [ApiToken, 生のトークン]
  def self.issue!(user:, name: nil)
    raw_token = SecureRandom.base58(32)
    record = create!(
      user: user,
      name: name.presence,
      token_digest: digest(raw_token),
      expires_at: TTL.from_now
    )
    [record, raw_token]
  end

  # 有効期限内のトークンだけを返す（見つからなければ nil）
  def self.authenticate(raw_token)
    return nil if raw_token.blank?

    active.find_by(token_digest: digest(raw_token))
  end

  def self.digest(raw_token)
    Digest::SHA256.hexdigest(raw_token.to_s)
  end

  # 毎リクエストの書き込みを避けるため、前回から1分以上経った時だけ更新する
  def touch_last_used!
    return if last_used_at.present? && last_used_at > TOUCH_INTERVAL.ago

    update_column(:last_used_at, Time.current)
  end
end
