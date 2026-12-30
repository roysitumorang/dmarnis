class Api::V1::SessionsController < ApplicationController
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { render_error "Too many attempts. Try again in a few minutes.", :too_many_requests }

  def show
    resume_session ? render_session : render_error("You're not logged in.", :unauthorized)
  end

  def create
    user = User.authenticate_for(site, params[:login].to_s, params[:password].to_s)
    return render_error("That login and password don't match.", :unprocessable_content) unless user

    sign_in(user, remember: params[:remember] == true)
    render_session status: :created
  end

  def destroy
    resume_session&.destroy
    cookies.delete(:session_id)
    head :no_content
  end

  private

  def render_session(status: :ok)
    render json: { user: { id: current_user.id, login: current_user.login, filter: current_user.filter },
                   site: { title: site.title, timezone: site.timezone },
                   site_admin: current_user.admin_of?(site), global_admin: current_user.admin? }, status:
  end
end
