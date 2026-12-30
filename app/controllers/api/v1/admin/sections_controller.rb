class Api::V1::Admin::SectionsController < Api::V1::Admin::BaseController
  before_action :require_site_admin
  before_action :find_section, only: %i[show update destroy article_order]

  def index
    counts = AssignedSection.joins(:article).merge(Article.kept).where(section_id: site.sections.map(&:id)).group(:section_id).count
    render json: site.sections.map { |section| present.section(section, articles_count: counts.fetch(section.id, 0)) }
  end

  def show
    articles = @section.paged? ? @section.articles.order("assigned_sections.position", :id) : []
    render json: present.section(@section).merge(articles: articles.map { |article| { id: article.id, title: article.title, status: article.status } })
  end

  def create
    section = site.sections.new(section_params)
    section.save ? render(json: present.section(section), status: :created) : render_invalid(section)
  end

  def update
    @section.update(section_params) ? render(json: present.section(@section)) : render_invalid(@section)
  end

  def destroy
    @section.destroy ? head(:no_content) : render_invalid(@section)
  end

  def order
    site.reorder_sections!(Array(params[:ids]))
    head :no_content
  end

  def article_order
    @section.reorder_articles!(Array(params[:ids]))
    head :no_content
  end

  private

  def find_section = @section = site.sections.find(params[:id])
  def section_params = params.expect(section: %i[name path paged articles_per_page archive_path])
end
