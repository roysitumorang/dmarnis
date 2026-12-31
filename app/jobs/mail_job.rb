require "net/smtp"

# Tries for about six minutes when the mail server can't be reached. Reset links
# are made when the mail is sent, so a late one still works for its full time.
class MailJob < ActionMailer::MailDeliveryJob
  retry_on SocketError, SystemCallError, Timeout::Error, OpenSSL::SSL::SSLError, Net::SMTPServerBusy, wait: :polynomially_longer, attempts: 5
end
