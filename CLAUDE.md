# 140kit Codebase Guide for AI Assistants

## Project Overview

**140kit** is a Twitter data collection and analysis platform named after Twitter's original 140-character limit. The system provides end-to-end capabilities for streaming, storing, and analyzing Twitter data through a distributed worker architecture.

**Primary Use Cases:**
- Real-time Twitter data collection via Streaming API
- Large-scale tweet storage and management
- Automated analytics and visualizations
- Researcher collaboration on Twitter datasets

**Key Characteristics:**
- Distributed multi-process architecture
- Resilient flat-file storage before database import
- Modular analytics framework
- Web-based dataset management interface

---

## Architecture Overview

### System Components

The codebase consists of two main components that share a MySQL database:

1. **`/code`** - Backend data collection and analysis ("slave processes")
2. **`/rails`** - Rails 3.2 web frontend for management and visualization

### Data Flow Pipeline

```
Twitter Streaming API
    ↓
Filter Process (Streamer)
    ↓ (writes TSV files)
Local Temp Storage
    ↓ (rsync)
Storage Machine
    ↓ (bulk import)
Importer Process
    ↓ (MySQL LOAD DATA INFILE)
MySQL Database
    ↓ (analytics)
Worker Process
    ↓ (results)
Database + File Output
```

### Process Architecture

Three independent background processes coordinate through database locking:

1. **Filter (Streamer)** - `code/api_methods/filter.rb`
   - Connects to Twitter Streaming API
   - Writes tweets to TSV files
   - Manages multiple concurrent datasets
   - Status: `nil → tsv_storing → tsv_stored`

2. **Importer** - `code/workers/importer.rb`
   - Bulk imports TSV files to MySQL
   - Can also archive (reverse process)
   - Status: `needs_import → imported`

3. **Worker** - `code/workers/worker.rb`
   - Runs analytics on imported data
   - Manages curation lifecycle
   - Status: `imported → needs_drop → dropped → hidden`

---

## Directory Structure

### Backend (`/code`)

```
code/
├── api_methods/              # Twitter API streaming clients
│   └── filter.rb            # Main streaming process (track/follow/locations)
├── workers/                  # Background job processors
│   ├── worker.rb            # Analytics worker
│   └── importer.rb          # TSV → MySQL importer
├── analyzer/                 # Analytics framework
│   ├── analysis.rb          # Core analysis loader/router
│   ├── tools/               # 12+ individual analytics
│   │   ├── basic_histogram.rb
│   │   ├── compact_language_detection.rb
│   │   ├── conversational_network_graph.rb
│   │   ├── fast_semantic_analyzer.rb
│   │   ├── geo_map.rb
│   │   ├── word_frequency.rb
│   │   └── ...
│   ├── library_functions/   # Shared analytics utilities
│   └── resources/           # Language/gender data files
├── models/                   # DataMapper ORM models (32 models)
│   ├── tweet.rb
│   ├── user.rb
│   ├── dataset.rb
│   ├── curation.rb
│   ├── analysis_metadata.rb
│   ├── instance.rb
│   ├── lock.rb
│   └── ...
├── extensions/               # Ruby/DataMapper core extensions
├── utils/                    # Helper utilities
├── lib/                      # Custom libraries (TweetStream fork)
├── config/                   # Configuration files
│   └── database.yml         # MySQL config (gitignored)
├── spec/                     # RSpec test suite
├── tasks/                    # Rake tasks
├── environment.rb            # Bootstrap script (loads all models)
├── model.rb                  # DataMapper configuration
├── Gemfile                   # Ruby dependencies
└── Rakefile                  # Rake tasks
```

### Frontend (`/rails`)

```
rails/
├── app/
│   ├── controllers/          # 15+ RESTful controllers
│   │   ├── datasets_controller.rb
│   │   ├── curations_controller.rb
│   │   ├── researchers_controller.rb
│   │   ├── analysis_metadata_controller.rb
│   │   ├── analytical_offerings_controller.rb
│   │   └── ...
│   ├── models/               # ActiveRecord models (mirror code/models)
│   ├── views/                # ERB/Slim templates
│   ├── helpers/              # View helpers
│   └── assets/               # CSS/JavaScript
├── config/
│   ├── routes.rb             # RESTful routes + OAuth callbacks
│   ├── database.yml          # MySQL config (must match code/)
│   ├── environments/         # Environment configs
│   └── initializers/
│       ├── secret_token.rb   # Session secret (gitignored)
│       └── omniauth.rb       # Twitter OAuth (gitignored)
├── db/
│   ├── migrate/              # Database migrations
│   └── schema.rb             # Current schema
├── test/                     # Test suite
├── public/                   # Static assets
└── Gemfile                   # Rails dependencies
```

---

## Technology Stack

### Ruby & Frameworks
- **Ruby**: 1.9+ (specific version not pinned)
- **Rails**: 3.2.1 (frontend only)
- **ORM**:
  - DataMapper 1.2.0 (`code/`) with dm-mysql-adapter
  - ActiveRecord (`rails/`)
  - **IMPORTANT**: Both use the same MySQL database

### Database
- **MySQL** (required, not optional)
- **Character Set**: UTF8 (critical for international tweets)
- **Shared Database**: Same credentials in both `code/config/database.yml` and `rails/config/database.yml`

### Key Dependencies (`code/`)

**Streaming & APIs:**
```ruby
tweetstream 1.1.2           # Twitter Streaming API client
twitter                     # Twitter REST API
oauth                       # OAuth authentication
eventmachine 1.0.0.beta.4   # Async I/O event loop
em-http-request             # Non-blocking HTTP client
```

**Data Processing:**
```ruby
json                        # JSON parsing
yajl-ruby                   # Fast JSON parsing
mysql2                      # MySQL driver
unicode                     # Unicode normalization
geokit                      # Geolocation calculations
```

**Analytics:**
```ruby
cld                         # Compact Language Detection
josephwilk-rsemantic        # LSI semantic analysis
stemmer                     # Word stemming
tf_idf                      # Fast TF-IDF implementation
ngram                       # N-gram generation
```

### Key Dependencies (`rails/`)

```ruby
rails ~> 3.2.1
mysql2                      # MySQL adapter
omniauth-twitter            # OAuth authentication
will_paginate ~> 3.0.pre2   # Pagination
less-rails-bootstrap        # Twitter Bootstrap UI
slim                        # Template engine
```

### Testing
- **RSpec** 1.3.1 (backend)
- **mocha** - Mocking/stubbing
- **dm-sweatshop** - Fixture replacement
- **rcov** - Code coverage

---

## Development Setup

### Initial Setup

```bash
# 1. Install Ruby dependencies
cd code
bundle install

cd ../rails
bundle install

# 2. Create database configuration (must be identical in both)
cd code
cp config/database.yml.example config/database.yml
# Edit with MySQL credentials

cd ../rails
cp config/database.yml.example config/database.yml
# Edit with SAME MySQL credentials

# CRITICAL: Ensure UTF8 encoding in MySQL
# my.cnf should include:
# [mysqld]
# character-set-server=utf8
# collation-server=utf8_general_ci

# 3. Setup database (from code/ directory)
cd code
rake db:migrate  # Default env is production
rake db:seed

# 4. Create Rails secret token
cd ../rails
cp config/initializers/secret_token.rb.example config/initializers/secret_token.rb
cp config/initializers/omniauth.rb.example config/initializers/omniauth.rb
# Edit omniauth.rb with Twitter API credentials
```

### Starting the System

```bash
# Terminal 1: Rails web server
cd rails
rails s
# Visit http://127.0.0.1:3000
# Sign in with Twitter (first researcher becomes admin)

# Terminal 2: Streamer (choose one method)
cd code/api_methods
ruby filter.rb track      # Track keywords/hashtags
ruby filter.rb locations  # Track geographic bounding boxes
ruby filter.rb follow     # Track specific users

# Optional: Custom temp storage
ruby filter.rb track d /custom/path

# Terminal 3: Importer
cd code/workers
ruby importer.rb

# Terminal 4: Analytics worker
cd code/workers
ruby worker.rb
```

### Creating Your First Dataset

1. Start Rails server and authenticate via Twitter
2. Navigate to "Create Dataset" in web interface
3. Choose collection method:
   - **Track**: Keywords, hashtags, phrases (comma-separated)
   - **Follow**: User IDs (comma-separated)
   - **Locations**: Bounding boxes (lon1,lat1,lon2,lat2)
4. Start appropriate filter process (above)
5. Monitor progress in web interface

---

## Data Model

### Core Models

#### Dataset Management

**Curation** (`curation.rb`)
- Container for one or more datasets
- Fields: `name`, `researcher_id`, `status`, `single_dataset`
- Aggregates: `tweets_count`, `users_count`, `entities_count`
- Status lifecycle: `tsv_storing → tsv_stored → needs_import → imported → needs_drop → dropped → hidden`

**Dataset** (`dataset.rb`)
- Individual data collection job
- Types: `track`, `follow`, `locations`, `import`, `audience_profile`
- Fields: `scrape_type`, `params`, `auth_user_id`, `status`
- Belongs to Curation (many-to-many via `datasets_curations`)

#### Twitter Data

**Tweet** (`tweet.rb`)
- Fields: `twitter_id`, `text`, `user_id`, `created_at`, `retweet_count`, `in_reply_to_screen_name`, etc.
- Indexed on `twitter_id`, `dataset_id`, `user_id`

**User** (`user.rb`)
- Fields: `twitter_id`, `screen_name`, `followers_count`, `friends_count`, `description`, etc.
- 35+ properties from Twitter user object

**Entity** (`entity.rb`)
- Extracted entities from tweets
- Types: hashtags, mentions, URLs
- Fields: `twitter_id`, `name`, `value`, `dataset_id`

**Geo/Coordinate/Location** (`geo.rb`, `coordinate.rb`, `location.rb`)
- Geographic data from tweets
- Supports point coordinates and named locations

#### Analytics

**AnalysisMetadata** (`analysis_metadata.rb`)
- Tracks analytics jobs
- Fields: `function`, `curation_id`, `finished`, `ready`, `variables`
- Links to AnalyticalOffering

**AnalyticalOffering** (`analytical_offering.rb`)
- Defines available analytics
- Fields: `function`, `title`, `description`, `language`, `enabled`, `access_level`
- Has many variables and requirements

**Graph/Edge** (`graph.rb`, `edge.rb`)
- Network analysis results
- Stores node/edge data for visualizations

#### System Models

**Instance** (`instance.rb`)
- Tracks running processes
- Fields: `instance_id`, `hostname`, `pid`, `instance_type`, `killed`
- Automatic cleanup of orphaned processes

**Lock** (`lock.rb`)
- Distributed locking system
- Fields: `classname`, `with_id`, `instance_id`
- Prevents race conditions in multi-process environment

**AuthUser** (`auth_user.rb`)
- Twitter credentials for streaming
- Fields: `user_name`, `password`, `screen_name`
- Locked by filter processes during streaming

**Researcher** (`researcher.rb`)
- User accounts
- Fields: `user_name`, `email`, `tweet_limit`, `admin`
- OAuth authentication via Twitter

---

## Key Workflows

### 1. Data Collection Workflow

```ruby
# Filter Process (api_methods/filter.rb)
1. Lock available AuthUser (Twitter credentials)
2. Query for unlocked datasets matching stream type
3. Claim datasets (create lock)
4. Connect to Twitter Streaming API via TweetStream
5. Batch tweets (default: 100 per batch)
6. Write to TSV files in temp directory
   Format: {dataset_id}_{timestamp}.tsv
7. Periodically rsync to storage machine
8. Update dataset status and counts
9. Release locks on exit/error
```

**TSV File Format:**
- Tab-delimited values
- One tweet per line
- Raw JSON stored in fields
- Compressed to ZIP before transfer

### 2. Import Workflow

```ruby
# Importer Process (workers/importer.rb)
1. Find curation with status 'needs_import'
2. Claim lock on curation
3. Download TSV files from storage
4. Decompress archives
5. Use MySQL LOAD DATA INFILE for bulk import
   - Imports: Tweet, User, Entity, Geo, Coordinate, etc.
6. Update counts (tweets_count, users_count)
7. Set status to 'imported'
8. Optionally delete TSV files
9. Release lock
```

### 3. Analytics Workflow

```ruby
# Worker Process (workers/worker.rb)
1. Find AnalysisMetadata with ready=true, finished=false
2. Claim lock
3. Load appropriate analyzer based on language
4. Execute analysis function with variables
5. Store results to database/files
6. Mark as finished
7. Release lock

# Additionally manages curation lifecycle
8. Archive old data (status: needs_drop → dropped)
9. Clean orphaned instances
```

### 4. Distributed Locking Pattern

```ruby
# Used throughout system to prevent race conditions
def lock_object(obj)
  Lock.create(
    classname: obj.class.to_s,
    with_id: obj.id,
    instance_id: INSTANCE_ID
  )
  sleep 3  # Allow other processes to compete

  # Verify we won (alphabetically last instance_id)
  lock = Lock.last(classname: obj.class.to_s, with_id: obj.id)
  if lock.instance_id == INSTANCE_ID
    return obj  # We won the lock
  else
    return false  # Another process won
  end
end
```

---

## Development Conventions

### 1. Status Flow

Curations follow strict status progression:

```
nil → tsv_storing → tsv_stored → needs_import → imported →
needs_drop → dropped → hidden
```

**Never skip statuses** - each worker depends on specific statuses.

### 2. Instance Identification

```ruby
# Defined in environment.rb
INSTANCE_ID = Digest::SHA1.hexdigest("#{Socket.gethostname}#{Process.pid}")
```

- Unique per process
- Used for locking and tracking
- Automatically cleaned up on exit

### 3. Timezone

```ruby
ENV['TZ'] = "UTC"
```

**All timestamps are UTC** - never use local time.

### 4. Database Configuration

```yaml
# MUST be identical in code/config/database.yml and rails/config/database.yml
production:
  adapter: mysql
  encoding: utf8  # CRITICAL
  database: kit140_production
  username: root
  password: yourpassword
  host: localhost
```

### 5. File Paths

```ruby
# Temp files
/tmp_files/{instance_id}/scratch_processes/{dataset_id}/

# Default storage
code/raw_catalog/          # Streamed TSV files
code/rendered_output/      # Analysis results
```

### 6. Model Extensions

Custom DataMapper extensions in `code/model.rb`:

```ruby
# Lock any object (Dataset, Curation, etc.)
obj.lock

# Unlock
obj.unlock

# Check if locked
obj.locked?

# Get lock owner
obj.locked_by_instance_id
```

### 7. Safe Exit Handling

```ruby
# Always register cleanup handlers
trap("INT") { safe_exit }
trap("TERM") { safe_exit }

def safe_exit
  # Unlock resources
  @dataset.unlock if @dataset
  @auth_user.unlock if @auth_user
  # Kill instance record
  @instance.update(killed: true)
  exit
end
```

---

## Common Development Tasks

### Adding a New Analytics Tool

1. **Create new file** in `code/analyzer/tools/`

```ruby
# code/analyzer/tools/my_new_analysis.rb
class MyNewAnalysis
  def initialize(curation, analysis_metadata)
    @curation = curation
    @analysis = analysis_metadata
    @variables = JSON.parse(@analysis.variables)
  end

  def run
    # Access tweets
    tweets = Tweet.all(dataset_id: @curation.datasets.map(&:id))

    # Perform analysis
    results = analyze(tweets)

    # Store results
    store_results(results)

    # Mark complete
    @analysis.update(finished: true)
  end

  private

  def analyze(tweets)
    # Your analysis logic
  end

  def store_results(results)
    # Save to database or file
  end
end
```

2. **Register in database**

```ruby
# Add via rails console or migration
AnalyticalOffering.create(
  function: "my_new_analysis",
  title: "My New Analysis",
  description: "What this analysis does",
  language: "ruby",
  enabled: true,
  access_level: "public"  # or "researcher", "admin"
)
```

3. **Add dependencies** if needed

```ruby
# code/analyzer/dependencies.rb
DEPENDENCIES = {
  # ...
  "my_new_analysis" => ["my_gem", "another_gem"]
}
```

### Querying Data

```ruby
# Load environment
require './environment'

# Find datasets
curation = Curation.first(name: "My Dataset")
datasets = curation.datasets

# Get tweets
tweets = Tweet.all(dataset_id: datasets.map(&:id), limit: 100)

# Get users
users = User.all(dataset_id: datasets.map(&:id))

# Filter tweets
recent_tweets = Tweet.all(
  dataset_id: datasets.map(&:id),
  :created_at.gt => Time.now - 3600  # Last hour
)

# Aggregate
hashtags = Entity.all(
  dataset_id: datasets.map(&:id),
  name: "hashtag"
).group_by(&:value)
```

### Running Rake Tasks

```bash
cd code

# Database
rake db:migrate              # Run migrations
rake db:seed                 # Seed initial data
rake db:drop                 # Drop database

# Curations
rake curation:new            # Interactive curation creation

# Testing
rake spec                    # Run specs
```

### Debugging

```ruby
# Add to any file
require 'ruby-debug'
debugger  # Execution will pause here

# In Rails
logger.info "Debug message: #{variable.inspect}"

# In code/
puts "Debug: #{variable.inspect}"
```

---

## Important Considerations

### 1. Character Encoding

**CRITICAL**: MySQL must be configured for UTF8 to handle international tweets.

```sql
-- Verify encoding
SHOW VARIABLES LIKE 'character_set%';

-- Should show utf8 for all relevant variables
```

Failure to configure UTF8 will cause import errors and data corruption.

### 2. Twitter API Rate Limits

- Streaming API: Limited by connection count
- REST API: 150-350 requests/hour per auth user
- Use multiple AuthUsers for higher throughput
- Monitor rate limit errors in logs

### 3. Disk Space Management

TSV files accumulate quickly:
- Monitor `raw_catalog/` directory
- Implement archival strategy
- Consider automated cleanup after import
- Use `needs_drop` status to purge old data

### 4. Process Monitoring

Workers may crash or hang:
- Check `instances` table for orphaned processes
- Worker automatically cleans up dead instances
- Monitor system logs for errors
- Use process managers (monit, systemd) in production

### 5. Locking Gotchas

```ruby
# WRONG: Lock without verification
Lock.create(classname: "Dataset", with_id: 1, instance_id: INSTANCE_ID)
dataset = Dataset.get(1)
# Another process may have won the lock!

# CORRECT: Use lock/unlock methods
dataset = Dataset.get(1)
if dataset.lock
  # We have the lock
  do_work(dataset)
  dataset.unlock
else
  # Another process has it
end
```

### 6. Multi-Machine Deployment

- Configure `machines` table with storage hosts
- Ensure SSH keys for passwordless rsync
- Use absolute paths in machine configurations
- Test network connectivity before deploying

### 7. Memory Management

Large datasets can exhaust memory:
- Process in batches
- Use `LIMIT` and `OFFSET` in queries
- Stream file reads instead of loading entire files
- Monitor worker memory usage

---

## Testing Guidelines

### Running Tests

```bash
cd code
rake spec                    # All specs
rake spec SPEC=spec/unit/dataset_spec.rb  # Single file
```

### Test Structure

```ruby
# spec/unit/my_model_spec.rb
require File.dirname(__FILE__) + '/../spec_helper'

describe MyModel do
  before(:each) do
    # Setup
    @instance = MyModel.create(name: "test")
  end

  after(:each) do
    # Cleanup
    MyModel.all.destroy
  end

  it "should do something" do
    @instance.should_not be_nil
    @instance.name.should == "test"
  end
end
```

### Fixtures

```ruby
# Use dm-sweatshop for fixtures
# spec/fixtures/models.rb
Dataset.fixture(:track) do
  {
    scrape_type: "track",
    params: "ruby,rails",
    status: "tsv_storing"
  }
end

# In specs
dataset = Dataset.gen(:track)
```

---

## Troubleshooting

### Common Issues

**1. "Can't connect to MySQL"**
- Check database.yml configuration
- Verify MySQL is running: `mysqladmin ping`
- Test credentials: `mysql -u username -p`

**2. "Encoding errors during import"**
- Verify MySQL charset: `SHOW VARIABLES LIKE 'character_set%';`
- Check my.cnf for UTF8 configuration
- Recreate database with UTF8

**3. "Filter not collecting tweets"**
- Verify AuthUser credentials are valid
- Check Twitter API status
- Monitor for rate limit errors
- Ensure datasets are unlocked

**4. "Worker not processing analytics"**
- Check AnalysisMetadata has `ready=true, finished=false`
- Verify analytical_offerings enabled
- Check logs for errors
- Ensure dependencies installed

**5. "Orphaned locks preventing work"**
- Manually clear: `Lock.all.destroy`
- Worker automatically cleans old instances
- Check for crashed processes

**6. "TSV files not importing"**
- Verify file permissions
- Check storage machine connectivity
- Ensure LOAD DATA INFILE privilege
- Check MySQL secure_file_priv setting

---

## Architecture Decisions & Rationale

### Why Flat Files Before Database?

1. **Resilience**: Network/DB failures don't lose streamed data
2. **Replay**: Can reimport with different parsers
3. **Performance**: Bulk import much faster than row-by-row
4. **Debugging**: Raw data available for inspection
5. **Archival**: Original data preserved

### Why DataMapper in code/ and ActiveRecord in rails/?

**Historical reasons** - backend predates Rails frontend. Kept separate for:
1. Different performance characteristics
2. Backend needs raw SQL for bulk operations
3. Frontend needs Rails conventions
4. Shared database maintains consistency

### Why Distributed Locking Instead of Queue?

1. **Simplicity**: No additional infrastructure (Redis, RabbitMQ)
2. **Visibility**: Lock state visible in database
3. **Resilience**: Survives process crashes
4. **Debugging**: Easy to inspect/clear locks
5. **MySQL**: Already required dependency

### Why Multiple Processes Instead of Threads?

1. **Isolation**: Crashes don't affect other workers
2. **Scalability**: Distribute across machines
3. **Ruby GIL**: True parallelism on multi-core
4. **Monitoring**: Separate PIDs for process managers
5. **Flexibility**: Mix Ruby versions/dependencies

---

## Quick Reference

### File Locations

```
Configuration:
  code/config/database.yml
  rails/config/database.yml
  rails/config/initializers/omniauth.rb
  rails/config/initializers/secret_token.rb

Entry Points:
  code/api_methods/filter.rb       # Streamer
  code/workers/importer.rb          # Importer
  code/workers/worker.rb            # Analytics worker
  rails/script/rails                # Rails console/server

Models:
  code/models/                      # DataMapper models
  rails/app/models/                 # ActiveRecord models (mirror)

Analytics:
  code/analyzer/tools/              # Analytics implementations

Tests:
  code/spec/                        # RSpec tests

Bootstrap:
  code/environment.rb               # Loads all code/ dependencies
```

### Common Commands

```bash
# Development
cd code && bundle install
cd rails && bundle install
cd code && rake db:migrate
cd rails && rails s

# Streaming
cd code/api_methods && ruby filter.rb track
cd code/api_methods && ruby filter.rb follow
cd code/api_methods && ruby filter.rb locations

# Workers
cd code/workers && ruby importer.rb
cd code/workers && ruby worker.rb

# Testing
cd code && rake spec

# Console
cd code && irb -r ./environment.rb
cd rails && rails console

# Database
cd code && rake db:migrate
cd code && rake db:seed
```

### Key Environment Variables

```ruby
INSTANCE_ID           # SHA1(hostname + pid)
ENV['TZ'] = "UTC"    # All times in UTC
```

### Important Tables

```
datasets              # Collection jobs
curations             # Dataset containers
datasets_curations    # Join table
tweets                # Tweet data
users                 # User profiles
entities              # Hashtags, mentions, URLs
analysis_metadata     # Analytics jobs
analytical_offerings  # Available analytics
instances             # Running processes
locks                 # Distributed locks
auth_users            # Twitter credentials
researchers           # User accounts
```

---

## Resources

### External Documentation

- **Twitter Streaming API**: https://dev.twitter.com/streaming/overview
- **Twitter API Objects**: https://dev.twitter.com/docs/platform-objects/tweets
- **DataMapper**: http://datamapper.org/docs/
- **Rails 3.2 Guides**: http://guides.rubyonrails.org/v3.2/

### Internal Documentation

- `README` - Setup instructions
- `code/README.rdoc` - Backend overview
- `rails/README.rdoc` - Rails boilerplate
- Model comments - Individual model documentation

---

## Contributing Guidelines

### Code Style

1. **Indentation**: 2 spaces (Ruby convention)
2. **Line length**: ~80 characters (flexible)
3. **Method names**: snake_case
4. **Class names**: CamelCase
5. **Constants**: SCREAMING_SNAKE_CASE

### Before Committing

1. Run tests: `cd code && rake spec`
2. Check for syntax errors
3. Verify database migrations work
4. Test workers don't crash
5. Update documentation if needed

### Model Changes

If modifying models:

1. Update both `code/models/` AND `rails/app/models/`
2. Create migration in `rails/db/migrate/`
3. Test migration: `rake db:migrate && rake db:rollback && rake db:migrate`
4. Update specs

### Adding Dependencies

```ruby
# code/Gemfile
gem 'new-gem', '~> 1.0'

# Then
cd code && bundle install

# If for analytics only
# code/analyzer/dependencies.rb
DEPENDENCIES = {
  "my_analysis" => ["new-gem"]
}
```

### Worker Changes

Changes to workers require special care:

1. **Test locking behavior** - ensure no race conditions
2. **Test crash recovery** - kill process mid-work
3. **Test memory usage** - large datasets
4. **Add logging** - debug production issues
5. **Safe exit handlers** - unlock resources

---

## Security Considerations

### Sensitive Files (Gitignored)

```
*.yml                              # Database credentials
*/config/initializers/secret_token.rb
*/config/initializers/omniauth.rb
```

### Production Deployment

1. **Secure auth_users table** - contains Twitter credentials
2. **Rotate secret_token.rb** - unique per environment
3. **Limit MySQL user privileges** - only what's needed
4. **Firewall Rails port** - not public-facing
5. **Monitor logs** - detect abuse/errors
6. **Rate limit API endpoints** - prevent DoS

### Twitter API Keys

- Never commit to repository
- Store in `config/initializers/omniauth.rb`
- Use environment-specific keys
- Rotate if compromised

---

## Performance Optimization

### Database Indexes

Critical indexes already in place:

```ruby
# tweets: twitter_id, dataset_id, user_id, created_at
# users: twitter_id, screen_name
# entities: dataset_id, name, value
```

Add indexes for custom queries:

```ruby
# In migration
add_index :tweets, [:dataset_id, :created_at]
add_index :entities, [:dataset_id, :name, :value]
```

### Query Optimization

```ruby
# BAD: N+1 queries
curations.each do |curation|
  curation.datasets.each { |d| puts d.tweets_count }
end

# GOOD: Eager loading
curations = Curation.all
datasets = Dataset.all(curation_id: curations.map(&:id))
```

### Bulk Operations

```ruby
# BAD: Individual creates
tweets.each { |t| Tweet.create(t) }

# GOOD: Bulk import
Tweet.import(tweets)  # Custom bulk_insert method

# BEST: MySQL LOAD DATA INFILE (importer.rb)
```

### Worker Tuning

```ruby
# Adjust in settings table
Setting.set("sleep_constant", 5)        # Worker sleep between jobs
Setting.set("batch_size", 200)          # Tweets per batch
Setting.set("max_track_ids", 5)         # Datasets per stream
Setting.set("check_for_new_datasets_interval", 30)  # Seconds
```

---

## Deployment Checklist

### Pre-Deployment

- [ ] MySQL UTF8 configured
- [ ] Database credentials set (identical in code/ and rails/)
- [ ] Twitter OAuth keys configured
- [ ] Secret token generated
- [ ] Dependencies installed (`bundle install`)
- [ ] Database migrated (`rake db:migrate`)
- [ ] Database seeded (`rake db:seed`)
- [ ] Storage directories exist and writable
- [ ] SSH keys configured (multi-machine)
- [ ] Firewall rules configured

### Post-Deployment

- [ ] Create first researcher account
- [ ] Add Twitter auth_users
- [ ] Create test dataset
- [ ] Start filter process
- [ ] Start importer process
- [ ] Start worker process
- [ ] Verify data collection
- [ ] Verify data import
- [ ] Verify analytics run
- [ ] Configure process monitors
- [ ] Setup log rotation
- [ ] Configure backups

---

This guide should provide comprehensive context for AI assistants working with the 140kit codebase. Update this document as the system evolves.

**Last Updated**: 2025-11-19
**Version**: 1.0
