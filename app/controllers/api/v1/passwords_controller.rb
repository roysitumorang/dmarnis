class Api::V1::PasswordsController < ApplicationController
  rate_limit to: 5, within: 10.minutes, only: :create, with: -> { render_error "Too many requests. Try again later.", :too_many_requests }

  # The answer is the same whether or not the address is known.
  def create
    user = site.users.enabled.find_by(email: params[:email].to_s.strip.downcase)
    UserMailer.password_reset(user, site, canonical_base_url).deliver_later if user
    head :accepted
  end

  def update
    user = User.find_by_password_reset_token(params[:token].to_s)
    return render_error("That reset link is invalid or has expired.", :not_found) unless user&.enabled? && user.member_of?(site)
    return render_error("Enter a new password.", :unprocessable_content) if params[:password].blank?

    passwords = { password: params[:password].to_s, password_confirmation: params[:password_confirmation].to_s }
    return render_invalid(user) unless Audit.as(user) { user.update(passwords) }

    user.sessions.destroy_all
    head :no_content
  end
end
