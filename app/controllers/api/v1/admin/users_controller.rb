class Api::V1::Admin::UsersController < Api::V1::Admin::BaseController
  before_action :require_site_admin, except: %i[show update]
  before_action :find_user, only: %i[show update destroy enable toggle_admin]
  before_action :require_manageable, only: %i[show update destroy enable]
  before_action :forbid_self, only: %i[destroy toggle_admin]

  def index = render(json: site.users.order(Arel.sql("deleted_at IS NOT NULL, login")).map { |user| present.user(user) })
  def show = render(json: present.user(@user))

  def create
    user = User.new(user_params)
    saved = User.transaction { user.save && site.memberships.create!(user:) }
    saved ? render(json: present.user(user), status: :created) : render_invalid(user)
  end

  def update
    attributes = user_params
    attributes = attributes.except(:password, :password_confirmation) if attributes[:password].blank?
    return render_invalid(@user) unless @user.update(attributes)

    # A new password logs out every other device.
    @user.sessions.where.not(id: Current.session.id).destroy_all if attributes.key?(:password)
    render json: present.user(@user)
  end

  # Accounts are disabled rather than deleted, because articles still need an author.
  def destroy
    return render_error("A global administrator can't be disabled.", :forbidden) if @user.admin?

    @user.disable!
    head :no_content
  end

  def enable
    @user.enable!
    head :no_content
  end

  def toggle_admin
    membership = site.memberships.find_by!(user: @user)
    membership.update!(admin: !membership.admin?)
    render json: present.user(@user)
  end

  private

  def find_user = @user = site.users.find(params[:id])

  def require_manageable
    render_error "You can't change that account.", :forbidden unless @user.manageable_by?(current_user, site)
  end

  def forbid_self
    render_error "You can't do that to your own account.", :forbidden if @user == current_user
  end

  def user_params = params.expect(user: %i[login email filter password password_confirmation])
end
