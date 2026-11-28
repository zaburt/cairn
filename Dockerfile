# syntax=docker/dockerfile:1

ARG RUBY_VERSION=4.0.10

FROM ruby:${RUBY_VERSION}-slim AS base

ENV LANG=C.UTF-8 \
    RAILS_ENV=production \
    BUNDLE_DEPLOYMENT=1 \
    BUNDLE_PATH=/usr/local/bundle \
    BUNDLE_WITHOUT=development:test

# libpq5: pg gem, imagemagick: avatar variants, shared-mime-info: Marcel content types
RUN apt-get update -qq && apt-get install -y --no-install-recommends \
      libpq5 \
      imagemagick \
      shared-mime-info \
      libjemalloc2 \
      curl \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

FROM base AS build

RUN apt-get update -qq && apt-get install -y --no-install-recommends \
      build-essential \
      git \
      pkg-config \
      libpq-dev \
      libyaml-dev \
    && rm -rf /var/lib/apt/lists/*

COPY Gemfile Gemfile.lock ./
RUN bundle install --jobs "$(nproc)" && \
    rm -rf /usr/local/bundle/cache/*.gem && \
    find /usr/local/bundle/ruby/*/gems -name "*.c" -delete && \
    find /usr/local/bundle/ruby/*/gems -name "*.o" -delete

COPY . .

# These files are git-ignored, so a fresh checkout only has the samples.
RUN cp -n config/database.yml.example config/database.yml && \
    cp -n config/storage.yml.sample config/storage.yml && \
    cp -n config/cable.yml.sample config/cable.yml && \
    cp -n config/puma.rb.sample config/puma.rb

RUN SECRET_KEY_BASE_DUMMY=1 ./bin/rails assets:precompile

FROM base AS final

RUN groupadd --system --gid 1000 rails && \
    useradd --system --uid 1000 --gid rails --create-home rails

COPY --from=build /usr/local/bundle /usr/local/bundle
COPY --from=build --chown=rails:rails /app /app

RUN mkdir -p log tmp storage && chown -R rails:rails log tmp storage

USER rails

EXPOSE 3000

ENTRYPOINT ["bin/docker-entrypoint"]

CMD ["bin/rails", "server", "-b", "0.0.0.0"]
