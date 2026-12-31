class UserMailer < ApplicationMailer
  def password_reset(user, site, base_url)
    @user = user
    @site = site
    @url = "#{base_url}/account/password?#{{ token: user.password_reset_token }.to_query}"
    mail to: user.email, subject: "#{site.title}: reset your password"
  end
end
