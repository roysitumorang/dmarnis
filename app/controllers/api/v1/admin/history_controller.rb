class Api::V1::Admin::HistoryController < Api::V1::Admin::BaseController
  before_action :require_site_admin

  def index
    history = History.new(site, everything: current_user.admin?)
    filters = params.permit(:table, :row_id, :user_id, :before).to_h.symbolize_keys
    # "action" is what Rails calls the controller's own action.
    render json: history.page(**filters, action: params[:kind])
  end
end
