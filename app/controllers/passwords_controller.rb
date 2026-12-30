class PasswordsController < ApplicationController
  layout "simple"
  before_action :find_user_by_token, only: %i[edit update]
  rate_limit to: 5, within: 10.minutes, only: :create,
             with: -> { redirect_to new_account_password_path, alert: "Too many requests. Try again later." }

  def new; end

  # The answer is the same whether or not the address is known.
  def create
    if (user = site.users.enabled.find_by(email: params[:email].to_s.strip.downcase))
      UserMailer.password_reset(user, site, base_url).deliver_later
    end
    redirect_to account_login_path, notice: "If that address has an account, a reset link is on its way."
  end

  def edit; end

  def update
    if params[:password].present? && @user.update(password: params[:password], password_confirmation: params[:password_confirmation].to_s)
      @user.sessions.destroy_all
      redirect_to account_login_path, notice: "Your password was changed. Log in with the new one."
    else
      flash.now[:alert] = @user.errors.full_messages.to_sentence.presence || "Enter a new password."
      render :edit, status: :unprocessable_content
    end
  end

  private

  def find_user_by_token
    @user = User.find_by_password_reset_token(params[:token].to_s)
    return if @user&.enabled? && @user.member_of?(site)

    redirect_to new_account_password_path, alert: "That reset link is invalid or has expired."
  end

  # Unknown host names fall back to the first site, so a forged Host header must
  # never end up in the emailed link.
  def base_url
    request.host == site.host ? request.base_url : "#{request.protocol}#{site.host}"
  end
end
