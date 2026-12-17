class User < ApplicationRecord
  has_secure_password

  ROLES = %w[admin].freeze

  before_validation :set_default_role, on: :create
  before_save :downcase_email

  validates :name, presence: true
  validates :email, presence: true,
                    uniqueness: { case_sensitive: false },
                    format: { with: URI::MailTo::EMAIL_REGEXP, message: "debe tener un formato válido" }
  validates :role, inclusion: { in: ROLES }
  validates :password, length: { minimum: 6 }, if: -> { new_record? || !password.nil? }

  private

  def set_default_role
    self.role ||= "admin"
  end

  def downcase_email
    self.email = email.to_s.strip.downcase
  end
end