# Cairn

Cairn tracks hikers, the events they join and how often they show up. It is built for
hiking and outdoor clubs.

## The name

A cairn is a stack of stones that hikers build to mark a trail. The word comes from
Scottish Gaelic *càrn*, "heap of stones". On open mountain terrain, where the path is
hard to see, cairns show the way. Each hiker who passes may add a stone, so the pile
also records everyone who has been there. The app does the same for a club: it marks
the trail with events, and keeps a record of who joined them.

## Setup

```
cp config/puma.rb.sample config/puma.rb   # local, git-ignored; tune PUMA_* variables
bundle install
bin/rails db:prepare
bin/dev
```

Styles are SCSS (`app/assets/stylesheets`, built by dartsass; `bin/dev` runs the watcher, or `bin/rails dartsass:build`)
and views are Haml.

Development uses the `cairn` database and tests use `cairn_test`.
Set `CAIRN_STORAGE_PATH` to move uploaded files out of `storage/`.

## Docker

```
cp .env.sample .env             # set SECRET_KEY_BASE (openssl rand -hex 64)
docker compose up -d --build    # app on http://localhost:3000, PostgreSQL 18
docker compose run --rm app bin/rails cairn:create_root USERNAME=you NAME="Your Name" PASSWORD=temporary123
docker compose run --rm app bin/rails db:seed:event_types
```

The database is created and migrated on start. Uploads live in the `app_storage` volume.
Set `CAIRN_FORCE_SSL=true` in `.env` when running behind an HTTPS reverse proxy.

## Seeds

```
bin/rails db:seed               # onur and doruk, each as root, .manager, .member, .guest (password "password", development only)
bin/rails db:seed:event_types   # Day trip, Outside Ankara, Talk (production-safe)
bin/rails db:seed:sample        # fake events, labels, members and participations
```

Each file in `db/seeds/` also gets a `db:seed:<name>` task. Seeds are idempotent.

Avatars are resized with libvips when it is installed (the Docker image uses it), otherwise ImageMagick (`magick`/`convert`).
Force one with `CAIRN_IMAGE_PROCESSOR=vips` or `mini_magick`.

## Tests

```
bin/rails test
```

## License

GPL-2.0-only, see `LICENSE`.


## Copyright

2026, Onur Küçük ```<onur(a)delipenguen.net>```


