class User < ApplicationRecord
  has_secure_password

  has_many :memberships, dependent: :destroy
  has_many :sites, through: :memberships
  has_many :sessions, dependent: :destroy
  has_many :articles, dependent: :restrict_with_error

  normalizes :login, with: ->(value) { value.strip }
  normalizes :email, with: ->(value) { value.strip.downcase }

  validates :login, length: { in: 3..40 }, format: { with: /\A[\w.\-]+\z/ }, uniqueness: { case_sensitive: false }
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, length: { maximum: 100 }, uniqueness: { case_sensitive: false }
  validates :password, length: { minimum: 8 }, allow_nil: true
  validates :filter, inclusion: { in: -> (_) { TextFilter.keys } }

  scope :enabled, -> { where(deleted_at: nil) }
  scope :for_site, ->(site) {
    where(admin: true).or(where(id: Membership.where(site_id: site.id).select(:user_id)))
  }

  # A login name works only on sites the user belongs to; global admins work everywhere.
  def self.authenticate_for(site, login, password)
    return if login.blank? || password.blank?

    enabled.for_site(site).authenticate_by(login: login.to_s.strip, password: password.to_s)
  end

  def enabled? = deleted_at.nil?

  def admin_of?(site)
    admin? || memberships.exists?(site_id: site.id, admin: true)
  end

  def member_of?(site)
    admin? || memberships.exists?(site_id: site.id)
  end

  # Accounts are shared between sites, so a site administrator may only change
  # an account that belongs to no other site and isn't a global administrator.
  def manageable_by?(actor, site)
    return true if actor.admin? || actor == self
    return false if admin?

    actor.admin_of?(site) && memberships.exists?(site_id: site.id) && !memberships.where.not(site_id: site.id).exists?
  end

  def disable!
    transaction do
      update!(deleted_at: Time.current)
      sessions.destroy_all
    end
  end

  def enable! = update!(deleted_at: nil)

  def to_liquid = UserDrop.new(self)
end
