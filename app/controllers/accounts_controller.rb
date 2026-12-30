class AccountsController < ApplicationController
  layout "simple"
  rate_limit to: 10, within: 3.minutes, only: :create,
             with: -> { redirect_to account_login_path, alert: "Too many attempts. Try again in a few minutes." }

  def new
    redirect_to admin_root_path if resume_session
  end

  def create
    if (user = User.authenticate_for(site, params[:login], params[:password]))
      return_to = session[:return_to]
      sign_in(user)
      redirect_to return_to || admin_root_path
    else
      flash.now[:alert] = "That login and password don't match."
      render :new, status: :unprocessable_content
    end
  end

  def destroy
    resume_session
    sign_out
    redirect_to account_login_path, notice: "You're logged out."
  end
end
