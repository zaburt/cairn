# App version: the VERSION file, plus the git revision and commit date of the build.
# Order: APP_REVISION env (hash only), REVISION file ("hash date", written by the Docker build), then git.
revision = ENV['APP_REVISION'].presence
date = nil
revision, date = Rails.root.join('REVISION').read.split if revision.nil? && Rails.root.join('REVISION').exist?
if revision.nil? && Rails.root.join('.git').exist?
  revision = `git rev-parse --short=8 HEAD 2>/dev/null`.strip.presence
  date = `git log -1 --format=%cs 2>/dev/null`.strip.presence
end

Rails.application.config.x.version = {
  number: Rails.root.join('VERSION').read.strip,
  revision: revision,
  date: date
}
