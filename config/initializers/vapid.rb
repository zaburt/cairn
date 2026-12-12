# Web Push (VAPID) settings come from the environment (the cairn-secrets Secret in each namespace).
# Without keys push is simply disabled, e.g. in development and tests.
Rails.application.config.x.vapid = {
  public_key: ENV['VAPID_PUBLIC_KEY'].presence,
  private_key: ENV['VAPID_PRIVATE_KEY'].presence,
  subject: ENV.fetch('VAPID_SUBJECT', 'https://baba.ozguryazilim.com.tr')
}
