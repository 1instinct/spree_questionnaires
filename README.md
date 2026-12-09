# spree_questionnaires

Spree 4.x extension: admins create short questionnaires; a client fetches the next pending question and submits an answer. Each chosen option writes server-owned tags on the subject, usable in `Spree::Audience` rules (`tags`). Builds on `spree_experiments` (subject identity, tags, audiences).

## Public API

Same headers as `spree_experiments`: `X-Experiments-Anon-Id` (required, 1 to 64 of letters, digits, `-`, `_`), optional bearer token.

- `GET /api/v2/questionnaires/pending?surface=app|site&platform=&app_version=&locale=` returns one question (`id`, `prompt`, `kind`, `options[{key,label}]`, `reward`) or `204`. Tags are never returned.
- `POST /api/v2/questionnaires/answers` with `{question_id, option_keys[]}` returns `200 {ok, reward}`, `409` if already answered, `422` for invalid keys.

Answers are once-only. Tags come only from option configuration, never from the request.

## Reward

JSON stored on the questionnaire: `{ "kind": "confetti"|"none", "title", "message", "haptic": bool, "duration_ms": <=5000 }`. The server validates and returns it; clients render it.

## Install

```ruby
gem 'spree_experiments', github: '1instinct/spree_experiments'
gem 'spree_questionnaires', github: '1instinct/spree_questionnaires'
```

```
bundle exec rake railties:install:migrations FROM=spree_experiments,spree_questionnaires
bundle exec rake db:migrate
```

## Development

```
bundle install
bundle exec rake test_app
bundle exec rspec
```

Note: on a cold `spec/dummy/tmp/cache` the first admin view render can fail once with a SassC "Incompatible units" error (same as `spree_experiments`); re-run and it passes.
