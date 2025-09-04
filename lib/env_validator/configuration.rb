# frozen_string_literal: true

module EnvValidator
  class Rule
    attr_reader :name, :type, :required, :default, :format, :description, :constraints, :custom_validator

    def initialize(name, required: true, type: :string, default: nil, format: nil,
                   description: nil, custom_validator: nil, **constraints)
      @name = name.to_sym
      @required = required
      @type = type
      @default = default
      @format = format
      @description = description
      @constraints = constraints
      @custom_validator = custom_validator
    end

    def required?
      @required
    end

    def optional?
      !@required
    end

    def has_default?
      !@default.nil?
    end

    def has_format?
      !@format.nil?
    end

    def has_constraints?
      !@constraints.empty?
    end

    def has_custom_validator?
      !@custom_validator.nil?
    end
  end

  class Configuration
    attr_reader :rules, :environments, :groups, :current_env

    def initialize
      @rules = {}
      @environments = {}
      @groups = {}
      @current_env = detect_environment
    end

    def required(name, **options, &block)
      custom_validator = block_given? ? block : nil
      @rules[name.to_sym] = Rule.new(name, required: true, custom_validator: custom_validator, **options)
    end

    def optional(name, **options, &block)
      custom_validator = block_given? ? block : nil
      @rules[name.to_sym] = Rule.new(name, required: false, custom_validator: custom_validator, **options)
    end

    def environment(env_name, &block)
      @environments[env_name.to_sym] = block
    end

    def group(group_name, &block)
      @groups[group_name.to_sym] = block
    end

    def applicable_rules
      rules = @rules.values.dup

      # Apply environment-specific rules if they exist
      if @environments[@current_env]
        env_config = Configuration.new
        env_config.instance_eval(&@environments[@current_env])
        rules.concat(env_config.rules.values)
      end

      rules
    end

    def clear!
      @rules.clear
      @environments.clear
      @groups.clear
    end

    private

    def detect_environment
      # Check for Rails environment first
      return ENV["RAILS_ENV"].to_sym if ENV["RAILS_ENV"]

      # Check for Rack environment
      return ENV["RACK_ENV"].to_sym if ENV["RACK_ENV"]

      # Check for general environment
      return ENV["ENV"].to_sym if ENV["ENV"]

      # Default to development
      :development
    end
  end
end
