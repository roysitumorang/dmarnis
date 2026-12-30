class Api::V1::Admin::EventsController < Api::V1::Admin::BaseController
  def destroy
    site.events.find(params[:id]).destroy!
    head :no_content
  end
end
