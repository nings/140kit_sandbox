# AuthUser model for storing Twitter account credentials
#
# SECURITY NOTE: Consider migrating from password-based auth to OAuth tokens
# Twitter deprecated basic authentication in 2010. This model should be updated
# to use OAuth access tokens and secrets instead of passwords.
#
# TODO: Migrate to OAuth-based authentication
class AuthUser
  include DataMapper::Resource
  require 'bcrypt'

  property :id, Serial
  property :screen_name, String, :unique_index => [:unique_auth_user]

  # DEPRECATED: Store OAuth tokens instead of passwords
  # Password is now encrypted using BCrypt
  property :password_hash, String, :length => 255
  property :instance_id, String, :length => 40

  # OAuth properties (recommended approach)
  property :oauth_token, String, :length => 255
  property :oauth_token_secret, String, :length => 255

  # Virtual password attribute for backward compatibility
  # This encrypts the password before storing
  def password=(new_password)
    return if new_password.nil? || new_password.empty?
    @password = new_password
    self.password_hash = BCrypt::Password.create(new_password)
  end

  def password
    @password ||= BCrypt::Password.new(password_hash) if password_hash
  rescue BCrypt::Errors::InvalidHash
    # Handle legacy plain-text passwords (migration path)
    warn "[SECURITY] Found plain-text password for #{screen_name}. Please re-save to encrypt."
    nil
  end

  # Authenticate method for verifying passwords
  def authenticate(test_password)
    return false if password_hash.nil?
    BCrypt::Password.new(password_hash) == test_password
  rescue BCrypt::Errors::InvalidHash
    # Fallback for legacy plain-text comparison (should be removed after migration)
    warn "[SECURITY] Using insecure password comparison for #{screen_name}"
    false
  end
end