# syntax=docker/dockerfile:1

ARG RUBY_VERSION=4.0.10

FROM ruby:${RUBY_VERSION}-alpine AS base

ENV LANG=C.UTF-8 \
    RAILS_ENV=production \
    BUNDLE_DEPLOYMENT=1 \
    BUNDLE_PATH=/usr/local/bundle \
    BUNDLE_WITHOUT=development:test

# postgresql18-client: libpq for the pg gem and psql, vips: avatar variants,
# file and shared-mime-info: Active Storage content types, bash: bin/docker-entrypoint
RUN apk upgrade --no-cache && apk add --no-cache \
      postgresql18-client \
      vips \
      file \
      shared-mime-info \
      jemalloc \
      tzdata \
      bash \
      vim

WORKDIR /app

FROM base AS build

RUN apk add --no-cache \
      build-base \
      git \
      yaml-dev \
      postgresql18-dev

COPY Gemfile Gemfile.lock ./
RUN bundle install --jobs "$(nproc)" && \
    rm -rf /usr/local/bundle/cache/*.gem && \
    find /usr/local/bundle/ruby/*/gems -name "*.c" -delete && \
    find /usr/local/bundle/ruby/*/gems -name "*.o" -delete

COPY . .

# .git is part of the build context only to record the revision; it is not kept in the image.
RUN if [ ! -s REVISION ] && [ -d .git ]; then echo "$(git rev-parse --short=8 HEAD) $(git log -1 --format=%cs)" > REVISION || true; fi; rm -rf .git

# These files are git-ignored, so a fresh checkout only has the samples.
RUN cp -n config/database.yml.example config/database.yml && \
    cp -n config/storage.yml.sample config/storage.yml && \
    cp -n config/cable.yml.sample config/cable.yml && \
    cp -n config/puma.rb.sample config/puma.rb

RUN SECRET_KEY_BASE_DUMMY=1 ./bin/rails assets:precompile

FROM base AS final

RUN addgroup -S -g 1000 rails && \
    adduser -S -u 1000 -G rails -h /home/rails rails

COPY --from=build /usr/local/bundle /usr/local/bundle
COPY --from=build --chown=rails:rails /app /app

RUN mkdir -p log tmp storage && chown -R rails:rails log tmp storage

ARG APP_REVISION=""
ENV APP_REVISION=$APP_REVISION

USER rails

EXPOSE 3000

HEALTHCHECK --interval=30s --timeout=5s --start-period=40s --retries=3 \
  CMD wget -q -O /dev/null http://127.0.0.1:3000/up || exit 1

ENTRYPOINT ["bin/docker-entrypoint"]

CMD ["bin/rails", "server", "-b", "0.0.0.0"]
