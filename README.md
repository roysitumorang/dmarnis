# Dmarnis

A multi-site publishing system as a JSON API: a rewrite of [Mephisto](https://github.com/mephistorb/mephisto) on Rails 8.1 and PostgreSQL.

It has no pages of its own. [dmarnis-client](https://github.com/roysitumorang/dmarnis-client) draws the public site and the admin.

## Run it

Needs Ruby 3.3 or newer (`.ruby-version` pins 4.1.0), PostgreSQL 18 or newer, and libvips for pictures.

```sh
bundle install
bin/rails db:prepare       # also creates the first site and prints the admin password
bin/rails server
```

Then start the client and open the address it prints. If the database is already prepared, `bin/rails dmarnis:setup` does the first-site step. It reads `SITE_HOST`, `SITE_TITLE`, `ADMIN_LOGIN`, `ADMIN_EMAIL` and `ADMIN_PASSWORD`.

Run the tests with `bin/rails test`.

## The API

Everything is under `/api/v1`. Errors look like `{"error": "...", "fields": {"title": ["can't be blank"]}}`.

| Request | What it does |
| --- | --- |
| `GET /page?path=/any/address` | What a public address shows: its `type`, `meta` tags, the `site`, and the content. Unknown addresses are 404 with `type: "error"`; moved ones have `type: "redirect"` |
| `POST /comments` | `{article_id, comment: {author, author_email, author_url, body}, preview}` |
| `GET`, `POST`, `DELETE /session` | Who is logged in, log in, log out |
| `POST`, `PATCH /password` | Ask for a reset link, use it |
| `/admin/...` | Articles, versions, autosaves, trash, comments, sections, assets, users, sites, redirects, settings. See `config/routes.rb` |

- Logging in sets an HttpOnly cookie. Every request that changes something must send `X-Dmarnis-Client: 1` (any value). Other websites can't send that header, which is what stops them acting for a logged-in user.
- The site is chosen by host name. The client passes the visitor's host in `X-Forwarded-Host` and address in `X-Forwarded-For`.
- Feeds, `sitemap.xml`, `robots.txt` and uploaded files (`/rails/active_storage`) keep their own addresses.

## Good to know

- **Don't expose the API directly.** Only the client, or a proxy you run, should reach it, because it trusts `X-Forwarded-Host`.
- **Pages** are cached in memory per process. Any content change moves a site to new cache keys, so nothing has to be expired.
- **Permalink dates** are in UTC, so changing a site's time zone doesn't break links.
- **Trash** is emptied after 30 days, when someone opens the admin overview or by `bin/rails dmarnis:purge`.
- **Pictures** uploaded under Assets get WebP copies in up to four widths when an article using them is saved. `bin/rails dmarnis:rerender` does it for older articles.
- **Moved articles** get an automatic redirect from their old address.
- **Ids** are UUID v7, made by PostgreSQL's `uuidv7()`. They sort by creation time.

## Production settings

| Variable | Meaning |
| --- | --- |
| `DATABASE_URL`, `SECRET_KEY_BASE` | Required |
| `UPLOADS_ROOT` | Put this on storage that survives a deploy |
| `MAIL_FROM`, `SMTP_ADDRESS`, `SMTP_PORT`, `SMTP_USERNAME`, `SMTP_PASSWORD` | Password reset mail |
| `PAGE_CACHE_MB` | Page cache per process, 32 by default |
| `DISABLE_SSL` | Set only when visitors don't use HTTPS |

Rate limits also use the in-process cache, so each Puma worker counts separately. Use a shared `cache_store` if you run several.

## Licence

MIT. See [LICENSE](LICENSE), which includes Mephisto's notice.
