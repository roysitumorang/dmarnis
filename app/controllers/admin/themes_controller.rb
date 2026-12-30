class Admin::ThemesController < Admin::BaseController
  before_action :require_site_admin
  before_action :find_theme, only: %i[export preview activate destroy]
  rescue_from Theme::Error, with: -> (error) { redirect_to admin_themes_path, alert: error.message }

  def index
    @themes = site.themes
    @current = site.theme
  end

  def create
    upload = params[:theme]
    return redirect_to(admin_themes_path, alert: "Choose a zip file.") unless upload.respond_to?(:original_filename)
    return redirect_to(admin_themes_path, alert: "The zip is larger than 30 MB.") if upload.size > Theme::MAX_BYTES

    theme = Theme.import(upload.tempfile, root: site.themes_path, name: upload.original_filename)
    redirect_to admin_themes_path, notice: "\"#{theme.title}\" was imported. Activate it when you're ready."
  end

  def export = send_data(@theme.to_zip, filename: "#{@theme.name}.zip", type: "application/zip")

  def preview
    @theme.preview ? send_file(@theme.preview, type: "image/png", disposition: :inline) : head(:not_found)
  end

  def activate
    site.activate_theme!(@theme)
    redirect_to admin_themes_path, notice: "\"#{@theme.title}\" is now the site's theme."
  end

  def destroy
    return redirect_to(admin_themes_path, alert: "The current theme can't be deleted.") if @theme == site.theme

    @theme.path.rmtree
    redirect_to admin_themes_path, notice: "The theme was deleted.", status: :see_other
  end

  private

  def find_theme = @theme = site.find_theme(params[:id]) || raise(ActiveRecord::RecordNotFound)
end
