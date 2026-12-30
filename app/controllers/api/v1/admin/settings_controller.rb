class Api::V1::Admin::SettingsController < Api::V1::Admin::BaseController
  before_action :require_site_admin

  def show = render(json: present.settings(site))

  def update
    saved = site.update(params.expect(site: AdminPresenter::SITE_FIELDS))
    saved ? render(json: present.settings(site)) : render_invalid(site)
  end
end
