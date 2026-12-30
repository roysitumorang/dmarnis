class UserMailer < ApplicationMailer
  def password_reset(user, site, base_url)
    @user = user
    @site = site
    @url = "#{base_url}#{Rails.application.routes.url_helpers.edit_account_password_path(token: user.password_reset_token)}"
    mail to: user.email, subject: "#{site.title}: reset your password"
  end
end
