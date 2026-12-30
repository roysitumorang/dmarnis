class Admin::SettingsController < Admin::BaseController
  before_action :require_site_admin

  def edit; end

  def update
    # The helper `site` stays untouched on failure, so the page around the form still works.
    @settings = Site.find(site.id)
    if @settings.update(settings_params)
      redirect_to edit_admin_settings_path, notice: "Settings saved."
    else
      render :edit, status: :unprocessable_content
    end
  end

  private

  def settings_params
    params.expect(site: %i[title subtitle email lang timezone filter articles_per_page approve_comments comment_age
                           permalink_style search_path tag_path tag_layout akismet_key akismet_url])
  end
end
