class Admin::SectionsController < Admin::BaseController
  before_action :require_site_admin
  before_action :find_section, only: %i[edit update destroy order_articles]

  def index
    @sections = site.sections
    @section = Section.new(articles_per_page: site.articles_per_page)
    @counts = AssignedSection.joins(:article).merge(Article.kept).where(section_id: @sections.map(&:id)).group(:section_id).count
  end

  def create
    @section = site.sections.new(section_params)
    if @section.save
      redirect_to admin_sections_path, notice: "Section \"#{@section.name}\" was created."
    else
      redirect_to admin_sections_path, alert: sentence_for(@section)
    end
  end

  def edit; end

  def update
    if @section.update(section_params)
      redirect_to admin_sections_path, notice: "Section \"#{@section.name}\" was updated."
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    if @section.destroy
      redirect_to admin_sections_path, notice: "The section was deleted. Its articles are still there.", status: :see_other
    else
      redirect_to admin_sections_path, alert: sentence_for(@section), status: :see_other
    end
  end

  def order
    site.reorder_sections!(Array(params[:ids]))
    head :no_content
  end

  def order_articles
    @section.reorder_articles!(Array(params[:ids]))
    head :no_content
  end

  private

  def find_section = @section = site.sections.find(params[:id])

  def section_params
    params.expect(section: %i[name path paged articles_per_page layout template archive_path archive_template])
  end
end
