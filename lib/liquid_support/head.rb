module LiquidSupport
  # {% head %} ... {{ head.feed }} ... {% endhead %}
  class Head < Liquid::Block
    def render(context)
      body = context.stack do
        context["head"] = { "feed" => %(<link rel="alternate" type="application/atom+xml" href="/feed/atom.xml">) }
        super
      end
      "<head>#{body}</head>"
    end
  end
end
