class Admin::ThemeFilesController < Admin::BaseController
  before_action :require_site_admin
  before_action :find_theme
  rescue_from Theme::Error, with: -> (error) { redirect_to admin_theme_files_path(@theme), alert: error.message }

  def index; end

  def create
    if (upload = params[:upload]).respond_to?(:original_filename)
      name = File.basename(upload.original_filename)
      raise Theme::Error, "The file is larger than 5 MB" if upload.size > 5.megabytes

      @theme.write(name, upload.read)
      site.touch
      redirect_to admin_theme_files_path(@theme), notice: "#{name} was uploaded."
    else
      name = params[:filename].to_s
      raise Theme::Error, "#{name} already exists" if @theme.find(name)
      raise Theme::Error, "New files must end in .liquid, .css or .js" unless editable?(name)

      @theme.write(name, "")
      redirect_to edit_admin_theme_file_path(@theme, name)
    end
  end

  def edit = @content = find_file.read

  def update
    find_file
    @theme.write(params[:id], params[:content].to_s.gsub("\r\n", "\n"))
    site.touch
    redirect_to edit_admin_theme_file_path(@theme, params[:id]), notice: "#{params[:id]} was saved."
  rescue Theme::Error => e
    flash.now[:alert] = "Not saved. #{e.message}"
    @content = params[:content]
    render :edit, status: :unprocessable_content
  end

  def destroy
    @theme.delete(params[:id])
    site.touch
    redirect_to admin_theme_files_path(@theme), notice: "#{params[:id]} was deleted.", status: :see_other
  end

  private

  def find_theme = @theme = site.find_theme(params[:theme_id]) || raise(ActiveRecord::RecordNotFound)
  def editable?(name) = Theme::TEXT.include?(File.extname(name))

  def find_file
    @file = @theme.find(params[:id]) if editable?(params[:id])
    @file || raise(ActiveRecord::RecordNotFound)
  end
end
