class Admin::CommentsController < Admin::BaseController
  before_action :find_article, only: %i[index create edit update]
  before_action :find_comment, only: %i[approve unapprove destroy]

  def index
    @filter = params[:filter].presence_in(%w[approved unapproved all]) || (@article ? "all" : "unapproved")
    scope = (@article || site).comments
    scope = scope.public_send(@filter) unless @filter == "all"
    @comments = paginate(scope.newest_first.includes(:article, :user))
    @comment = Comment.new
  end

  def create
    @comment = @article.comments.new(body: params.expect(comment: [ :body ])[:body], user: current_user, author: current_user.login,
                                     author_email: current_user.email, author_ip: request.remote_ip, approved: true)
    if @comment.save
      redirect_to admin_article_comments_path(@article), notice: "Your reply was posted."
    else
      redirect_to admin_article_comments_path(@article), alert: sentence_for(@comment)
    end
  end

  def edit = @comment = @article.comments.find(params[:id])

  def update
    @comment = @article.comments.find(params[:id])
    if @comment.update(params.expect(comment: %i[author author_email author_url body]))
      redirect_to admin_article_comments_path(@article), notice: "The comment was updated."
    else
      render :edit, status: :unprocessable_content
    end
  end

  def approve
    CommentModerator.new(site).approve(@comment)
    back "The comment is now public."
  end

  def unapprove
    CommentModerator.new(site).unapprove(@comment)
    back "The comment is hidden."
  end

  def destroy
    @comment.destroy!
    back "The comment was deleted."
  end

  def purge
    comments = site.comments.where(id: Array(params[:ids])).to_a
    Comment.transaction { comments.each(&:destroy!) }
    back "#{helpers.pluralize(comments.size, 'comment')} deleted."
  end

  private

  def find_article = @article = (site.articles.find(params[:article_id]) if params[:article_id])
  def find_comment = @comment = site.comments.find(params[:id])
  def back(notice) = redirect_back_or_to(admin_comments_path, notice:, status: :see_other)
end
