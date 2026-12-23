# キーがないとカード画像の AI 判定は行われない（画像はそのまま保存される）。
# 気づけるように、起動時にログへ警告を出す。
Rails.application.config.after_initialize do
  next if Rails.env.test? || ImageModerator.enabled?

  Rails.logger.warn(
    "[ImageModerator] ANTHROPIC_API_KEY が設定されていないため、カード画像の AI 判定は行われません。" \
    "docs/image-moderation.md を参照してください"
  )
end
