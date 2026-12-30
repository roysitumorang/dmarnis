class Api::V1::Admin::CommentsController < Api::V1::Admin::BaseController
  before_action :find_comment, only: %i[show update approve unapprove destroy]

  def index
    scope = params[:article_id].present? ? site.articles.find(params[:article_id]).comments : site.comments
    scope = scope.approved if params[:filter] == "approved"
    scope = scope.unapproved if params[:filter] == "unapproved"
    render json: present.page(paginate(scope.newest_first.includes(:article))) { |comment| present.comment(comment) }
  end

  def show = render(json: present.comment(@comment))

  # A reply from the admin, credited to the person logged in.
  def create
    article = site.articles.find(params[:article_id])
    comment = article.comments.new(body: params.expect(comment: [ :body ])[:body], user: current_user, author: current_user.login,
                                   author_email: current_user.email, author_ip: request.remote_ip, approved: true)
    comment.save ? render(json: present.comment(comment), status: :created) : render_invalid(comment)
  end

  def update
    saved = @comment.update(params.expect(comment: %i[author author_email author_url body]))
    saved ? render(json: present.comment(@comment)) : render_invalid(@comment)
  end

  def approve
    CommentModerator.new(site).approve(@comment)
    head :no_content
  end

  def unapprove
    CommentModerator.new(site).unapprove(@comment)
    head :no_content
  end

  def destroy
    @comment.destroy!
    head :no_content
  end

  def purge
    comments = site.comments.where(id: Array(params[:ids])).to_a
    Comment.transaction { comments.each(&:destroy!) }
    render json: { deleted: comments.size }
  end

  private

  def find_comment = @comment = site.comments.find(params[:id])
end
