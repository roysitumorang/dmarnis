module LiquidSupport
  # {% commentform %} ... {{ form.name }} ... {% endcommentform %}
  class CommentForm < Liquid::Block
    def render(context)
      article = context["article"]
      return "" unless article&.accept_comments
      return %(<p id="comment-message">#{context['message']}</p>) if context["message"].present?

      submitted = (context["submitted"] || {}).transform_values { |value| ERB::Util.html_escape(value).to_str }
      errors = Array(context["errors"])
      list = errors.any? ? %(<ul id="comment-errors"><li>#{errors.join('</li><li>')}</li></ul>) : ""
      body = context.stack do
        context["submitted"] = submitted
        context["form"] = fields(submitted)
        super
      end
      %(<form id="comment-form" method="post" action="#{article.url}/comments#comment-form">#{list}#{body}</form>)
    end

    private

    def fields(submitted)
      {
        "body" => %(<textarea id="comment_body" name="comment[body]" rows="8" required>#{submitted['body']}</textarea>),
        "name" => input("author", "text", submitted, 'autocomplete="name" required'),
        "email" => input("author_email", "email", submitted, 'autocomplete="email"'),
        "url" => input("author_url", "text", submitted, 'autocomplete="url"'),
        "preview" => %(<button type="submit" name="comment[preview]" value="1">Preview</button>),
        "submit" => %(<button type="submit">Post comment</button>)
      }
    end

    def input(name, type, submitted, extra)
      %(<input type="#{type}" id="comment_#{name}" name="comment[#{name}]" value="#{submitted[name]}" #{extra}>)
    end
  end
end
