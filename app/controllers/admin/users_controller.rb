class Admin::UsersController < Admin::BaseController
  before_action :require_site_admin, except: %i[edit update]
  before_action :find_user, only: %i[edit update destroy enable toggle_admin]
  before_action :require_manageable, only: %i[edit update destroy enable]
  before_action :forbid_self, only: %i[destroy toggle_admin]

  def index
    @users = site.users.order(Arel.sql("deleted_at IS NOT NULL, login"))
    @site_admin_ids = site.memberships.where(admin: true).pluck(:user_id)
  end

  def new = @user = User.new(filter: site.filter)

  def create
    @user = User.new(user_params)
    if User.transaction { @user.save && site.memberships.create!(user: @user) }
      redirect_to admin_users_path, notice: "#{@user.login} can now log in."
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit; end

  def update
    attributes = user_params
    attributes = attributes.except(:password, :password_confirmation) if attributes[:password].blank?
    if @user.update(attributes)
      # A new password logs out every other device.
      @user.sessions.where.not(id: Current.session.id).destroy_all if attributes.key?(:password)
      redirect_to edit_admin_user_path(@user), notice: "Profile updated."
    else
      render :edit, status: :unprocessable_content
    end
  end

  # Accounts are disabled rather than deleted, because articles still need an author.
  def destroy
    return redirect_to(admin_users_path, alert: "A global administrator can't be disabled.") if @user.admin?

    @user.disable!
    redirect_to admin_users_path, notice: "#{@user.login} can no longer log in.", status: :see_other
  end

  def enable
    @user.enable!
    redirect_to admin_users_path, notice: "#{@user.login} can log in again."
  end

  def toggle_admin
    membership = site.memberships.find_by!(user: @user)
    membership.update!(admin: !membership.admin?)
    redirect_to admin_users_path, notice: "#{@user.login} is #{membership.admin? ? 'now' : 'no longer'} an administrator of this site."
  end

  private

  def find_user = @user = site.users.find(params[:id])

  def require_manageable
    deny("You can't change that account.") unless @user.manageable_by?(current_user, site)
  end

  def forbid_self
    redirect_to admin_users_path, alert: "You can't do that to your own account." if @user == current_user
  end

  def user_params = params.expect(user: %i[login email filter password password_confirmation])
end
