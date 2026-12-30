require "net/http"

class Akismet
  class Error < StandardError; end

  def initialize(site)
    @site = site
  end

  def spam?(comment)
    case (body = post("comment-check", comment))
    when "true" then true
    when "false" then false
    else raise Error, "Unexpected Akismet reply: #{body.to_s.truncate(100)}"
    end
  end

  def submit_spam(comment) = post("submit-spam", comment)
  def submit_ham(comment) = post("submit-ham", comment)

  private

  def post(action, comment)
    uri = URI("https://rest.akismet.com/1.1/#{action}")
    request = Net::HTTP::Post.new(uri)
    request.set_form_data(params(comment).compact)
    response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 3, read_timeout: 5) { |http| http.request(request) }
    raise Error, "Akismet answered #{response.code}" unless response.is_a?(Net::HTTPSuccess)

    response.body.to_s.strip
  rescue SocketError, SystemCallError, Timeout::Error, OpenSSL::SSL::SSLError => e
    raise Error, e.message
  end

  def params(comment)
    {
      api_key: @site.akismet_key, blog: @site.akismet_url, comment_type: "comment",
      user_ip: comment.author_ip.to_s, user_agent: comment.user_agent, referrer: comment.referrer,
      permalink: "https://#{@site.host}#{@site.article_path(comment.article)}",
      comment_author: comment.author, comment_author_email: comment.author_email,
      comment_author_url: comment.author_url, comment_content: comment.body
    }
  end
end
