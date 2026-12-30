class ThemeFilesController < ApplicationController
  # Themes are public assets that other sites may legitimately hotlink.
  skip_forgery_protection

  def show
    file = site.theme.find(params[:filename])
    type = Theme::CONTENT_TYPES[file&.extname&.downcase]
    return head(:not_found) unless type && file.dirname.basename.to_s == params[:directory]

    response.headers["Content-Security-Policy"] = "script-src 'none'" if type == "image/svg+xml"
    send_data file.binread, type:, disposition: :inline if stale?(etag: [ file.mtime.to_f, file.size ], last_modified: file.mtime, public: true)
  end
end
