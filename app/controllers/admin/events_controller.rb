class Admin::EventsController < Admin::BaseController
  def destroy
    site.events.find(params[:id]).destroy!
    redirect_to admin_root_path, status: :see_other
  end
end
