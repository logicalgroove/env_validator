#!/usr/bin/env ruby
# frozen_string_literal: true

# Example demonstrating basic EnvValidator usage
require_relative "../lib/env_validator"

# Set up some test environment variables
ENV["DATABASE_URL"] = "https://db.example.com/mydb"
ENV["SECRET_KEY"] = "super_secret_key_with_32_chars!!"
ENV["DEBUG"] = "true"
ENV["PORT"] = "3000"

puts "=== EnvValidator Basic Usage Example ==="

begin
  EnvValidator.configure do
    # Required variables
    required :DATABASE_URL, type: :url, description: "Primary database connection URL"
    required :SECRET_KEY, type: :string, min_length: 32, description: "Application secret key"

    # Optional variables with defaults
    optional :PORT, type: :integer, default: 5000, min: 1000, max: 9999
    optional :DEBUG, type: :boolean, default: false
    optional :LOG_LEVEL, type: :string, default: "info", in: %w[debug info warn error]

    # Format validation
    required :API_KEY, type: :string, format: /^ak_[a-zA-Z0-9]{16}$/, description: "API key with specific format"
  end

  puts "\nConfiguration created successfully!"
  puts "Now validating environment variables..."

  EnvValidator.validate!
  puts "✅ All environment variables are valid!"
rescue EnvValidator::ValidationErrors => e
  puts "❌ Validation failed with the following errors:"
  puts e.message
rescue EnvValidator::Error => e
  puts "❌ Configuration error: #{e.message}"
end

puts "\n=== Demonstrating Error Messages ==="

# Clear API_KEY to show error message
ENV.delete("API_KEY")

begin
  EnvValidator.validate!
rescue EnvValidator::ValidationErrors => e
  puts "Expected error for missing API_KEY:"
  puts e.message
end

puts "\n=== Demonstrating Type Validation Error ==="

# Set invalid port to show type error
ENV["PORT"] = "not_a_number"
EnvValidator.reset!

begin
  EnvValidator.configure do
    required :PORT, type: :integer
  end

  EnvValidator.validate!
rescue EnvValidator::ValidationErrors => e
  puts "Expected error for invalid port type:"
  puts e.message
end
