# Security Improvements and Best Practices

This document outlines the security improvements made to 140kit and best practices for deployment.

## Recent Security Improvements

### 1. Password Encryption (CRITICAL)
- **Change**: AuthUser model now uses BCrypt to encrypt passwords
- **Migration**: Existing plain-text passwords need to be re-encrypted
- **Location**: `code/models/auth_user.rb`
- **Action Required**: Users should re-save their passwords after upgrading

### 2. Command Injection Prevention (CRITICAL)
- **Change**: Replaced unsafe backtick and shell command execution with `Open3.capture3`
- **Location**: `code/utils/sh.rb`
- **Deprecated Methods**: `bt()` and `sh()` now show warnings
- **Recommended**: Use `safe_exec()` for all new code

### 3. Access Control (HIGH)
- **Change**: Added authentication requirements to controllers
- **Location**: `rails/app/controllers/datasets_controller.rb`
- **Effect**: Users can only see their own datasets (admins see all)

### 4. Dependency Updates (HIGH)
- **Change**: Updated gems to more secure versions
- **Files**: `code/Gemfile`, `rails/Gemfile`
- **Key Updates**:
  - EventMachine: beta.4 → stable 1.2
  - RSpec: 1.3.1 → 3.12
  - Rails: 3.2.1 → 3.2.22 (latest 3.x patch)
  - Added bcrypt for password hashing
  - Changed to HTTPS gem source

### 5. Improved Error Handling
- **Change**: Proper logging instead of manual file writes
- **Location**: `code/api_methods/filter.rb`
- **Effect**: Better error tracking and debugging

## Known Security Issues (TODO)

### 1. Twitter API Authentication (CRITICAL)
**Problem**: Twitter deprecated Basic Authentication in 2010. This code still uses username/password auth which NO LONGER WORKS.

**Solution Required**:
- Migrate to OAuth 2.0
- Use access tokens and secrets instead of passwords
- Update `AuthUser` model to store OAuth credentials
- Update TweetStream configuration

### 2. Rails Version (CRITICAL)
**Problem**: Rails 3.2.x has multiple known security vulnerabilities and is no longer supported.

**Solution Required**:
- Upgrade to Rails 7.x
- Update all Rails-specific code
- Test thoroughly

### 3. SQL Injection Risk (MEDIUM)
**Location**: Some DataMapper queries may be vulnerable
**Solution Required**: Audit all database queries and use parameterized queries

## Security Best Practices for Deployment

### 1. Database Configuration
```bash
# Never commit database.yml
cp code/config/database.yml.example code/config/database.yml
cp rails/config/database.yml.example rails/config/database.yml
# Edit with your real credentials
```

### 2. Environment Variables
Use environment variables for sensitive data:
```bash
export DB_PASSWORD="your_secure_password"
export TWITTER_API_KEY="your_api_key"
export SECRET_KEY_BASE="generate_with_rake_secret"
```

### 3. File Permissions
```bash
chmod 600 code/config/database.yml
chmod 600 rails/config/database.yml
chmod 700 code/log
```

### 4. Firewall Configuration
- Only expose necessary ports (e.g., 3000 for Rails)
- Use SSL/TLS for all connections
- Consider using a reverse proxy (nginx)

### 5. Regular Updates
```bash
bundle update  # Update gems regularly
# Monitor security advisories
```

## Reporting Security Issues

If you discover a security vulnerability, please:
1. Do NOT open a public issue
2. Contact the maintainers privately
3. Provide detailed information about the vulnerability

## Migration Guide

### Migrating Existing Passwords
Run this migration after upgrading:

```ruby
# In Rails console or migration
AuthUser.all.each do |user|
  if user.password_hash.nil? && user.password
    # Re-save to encrypt
    user.save
  end
end
```

### Updating Code to Use Safe Methods
Replace:
```ruby
# OLD (unsafe)
Sh::bt("rm #{file}")
```

With:
```ruby
# NEW (safe)
Sh::rm(file)  # Uses FileUtils
# OR
Sh::safe_exec("rm", file)  # For other commands
```

## Checklist Before Production Deployment

- [ ] Updated all dependencies (`bundle update`)
- [ ] Created proper database.yml files (not from git)
- [ ] Set strong database passwords
- [ ] Migrated to OAuth for Twitter (Basic Auth doesn't work!)
- [ ] Set up proper logging
- [ ] Configure firewall
- [ ] Enable SSL/TLS
- [ ] Set up backups
- [ ] Review and test all access controls
- [ ] Change all default credentials
- [ ] Set secure file permissions

## Additional Resources

- [OWASP Top 10](https://owasp.org/www-project-top-ten/)
- [Rails Security Guide](https://guides.rubyonrails.org/security.html)
- [Twitter API v2 Documentation](https://developer.twitter.com/en/docs/twitter-api)
