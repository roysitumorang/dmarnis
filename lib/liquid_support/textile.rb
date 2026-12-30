module LiquidSupport
  class Textile < Liquid::Block
    def render(context) = TextFilter.render(super, "textile")
  end
end
