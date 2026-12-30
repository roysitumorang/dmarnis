# Dmarnis

A multi-site publishing system: a rewrite of [Mephisto](https://github.com/mephistorb/mephisto) on Rails 8.1 and PostgreSQL.

## Run it

Needs Ruby 3.3 or newer (`.ruby-version` pins 4.1.0), PostgreSQL 18 or newer, and libvips for thumbnails.

```sh
bundle install
bin/rails db:prepare       # also creates the first site and prints the admin password
bin/rails server
```

Open http://localhost:3000, or `/admin` to write. If the database is already prepared, `bin/rails dmarnis:setup` does the first-site step. It reads `SITE_HOST`, `SITE_TITLE`, `ADMIN_LOGIN`, `ADMIN_EMAIL` and `ADMIN_PASSWORD`.

Run the tests with `bin/rails test`.

## How it fits together

| Part | Where |
| --- | --- |
| What a public URL means | `app/services/dispatcher.rb`, `permalink.rb` |
| Themes on disk, zip import and export | `app/services/theme.rb` |
| What templates can see | `app/drops`, `lib/liquid_support` |
| Textile, Markdown, HTML and code blocks | `app/services/text_filter.rb` |
| Public pages and their cache | `app/controllers/public_controller.rb` |
| Admin | `app/controllers/admin` |

- **Sites** are chosen by host name. An unknown host shows the first site.
- **Themes** live in `storage/themes/site-ID`. After editing files there by hand, run `Site.find(ID).touch` to refresh cached pages.
- **Pages** are cached in memory per process. Any content change moves a site to new cache keys, so nothing has to be expired.
- **Trash** is emptied after 30 days, when someone opens the admin overview or by `bin/rails dmarnis:purge`.
- **Search tags** (canonical link, description, Open Graph) are added to every theme's `<head>` unless the theme writes its own.
- **Pictures** uploaded under Assets get WebP copies in up to four widths when an article using them is saved. Run `bin/rails dmarnis:rerender` once for older articles.
- **Moved articles** get an automatic redirect from their old address.
- **Ids** are UUID v7, made by PostgreSQL's `uuidv7()`. They sort by creation time.
- **Permalink dates** are in UTC, so changing a site's time zone doesn't break links.

## Production settings

| Variable | Meaning |
| --- | --- |
| `DATABASE_URL`, `SECRET_KEY_BASE` | Required |
| `THEMES_ROOT`, `UPLOADS_ROOT` | Put these on storage that survives a deploy |
| `MAIL_FROM`, `SMTP_ADDRESS`, `SMTP_PORT`, `SMTP_USERNAME`, `SMTP_PASSWORD` | Password reset mail |
| `PAGE_CACHE_MB` | Page cache per process, 32 by default |
| `DISABLE_SSL` | Set only when no TLS proxy is in front |

Comment and login rate limits also use the in-process cache, so each Puma worker counts separately. Use a shared `cache_store` if you run several.

## Differences from Mephisto

- Articles and comments have their own tables. There is no importer for an old Mephisto database.
- Passwords use bcrypt, so old SHA-1 passwords don't carry over.
- Old themes mostly work. `{% for %}` has no `sort_by`; use Liquid's `sort` filter. Themes in ERB or other template languages aren't supported.
- Redirects are managed in the admin instead of a config file.
- The plugin system, the Flickr macro and the cached-pages screen are gone.
- Search uses PostgreSQL full-text search.

## Licence

MIT. See [LICENSE](LICENSE), which includes Mephisto's notice.
