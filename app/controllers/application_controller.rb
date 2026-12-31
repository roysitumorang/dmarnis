class ApplicationController < ActionController::API
  include ActionController::Cookies
  include SiteContext

  # Another website can make a browser send its cookies here, but it can't add a
  # custom header without CORS permission, which this API never gives.
  CLIENT_HEADER = "X-Dmarnis-Client"

  before_action :require_client_header, unless: -> { request.get? || request.head? }

  rescue_from ActiveRecord::RecordNotFound, with: -> { render_error "Not found", :not_found }
  rescue_from ActiveRecord::RecordInvalid, with: ->(error) { render_invalid error.record }
  rescue_from ActiveRecord::NotNullViolation, with: -> { render_error "A required value is missing.", :unprocessable_content }
  rescue_from ActionController::ParameterMissing, with: ->(error) { render_error error.message, :bad_request }

  private

  def from_client? = request.headers[CLIENT_HEADER].present?

  def require_client_header
    render_error "The #{CLIENT_HEADER} header is missing", :forbidden unless from_client?
  end

  def render_error(message, status, **details) = render(json: { error: message, **details }, status:)

  def render_invalid(record)
    render_error record.errors.full_messages.to_sentence, :unprocessable_content, fields: record.errors.to_hash
  end

  def current_user = Current.user

  def sign_in(user, remember:)
    record = user.sessions.create!(ip_address: request.remote_ip, user_agent: request.user_agent.to_s.first(255))
    Current.session = record
    cookies.signed[:session_id] = { value: record.id, httponly: true, same_site: :lax, secure: request.ssl?,
                                    expires: (Session::LIFETIME.from_now if remember) }
  end

  def resume_session
    Current.session ||= begin
      record = Session.active.includes(:user).find_by(id: cookies.signed[:session_id]) if cookies.signed[:session_id]
      record if record&.user&.enabled? && record.user.member_of?(site)
    end
  end
end
