# frozen_string_literal: true

module EnvValidator
  class Error < StandardError; end

  class ValidationError < Error
    attr_reader :variable_name, :rule

    def initialize(variable_name, rule, message)
      @variable_name = variable_name
      @rule = rule
      super(message)
    end
  end

  class MissingVariableError < ValidationError
    def initialize(variable_name, rule)
      message = build_missing_message(variable_name, rule)
      super(variable_name, rule, message)
    end

    private

    def build_missing_message(variable_name, rule)
      message = "#{variable_name} is required but not set."

      message += " #{rule.description}" if rule.description

      if (similar = find_similar_env_vars(variable_name))
        message += " Did you mean #{similar}?"
      end

      message
    end

    def find_similar_env_vars(variable_name)
      env_vars = ENV.keys
      name_str = variable_name.to_s

      env_vars.find do |var|
        # Simple similarity check - same length and mostly same characters
        var.length == name_str.length &&
          (0...var.length).count { |i| var[i] == name_str[i] } >= (name_str.length * 0.7).to_i
      end
    end
  end

  class TypeError < ValidationError
    def initialize(variable_name, rule, expected_type, actual_value)
      message = "#{variable_name} must be #{expected_type_description(expected_type)}, got: #{actual_value.inspect}"
      super(variable_name, rule, message)
    end

    private

    def expected_type_description(type)
      case type
      when :string then "a string"
      when :integer then "an integer"
      when :boolean then "a boolean (true/false)"
      when :url then "a valid URL"
      when :email then "a valid email address"
      when :json then "valid JSON"
      else type.to_s
      end
    end
  end

  class FormatError < ValidationError
    def initialize(variable_name, rule, pattern)
      message = "#{variable_name} format is invalid. Expected format: #{pattern}"
      super(variable_name, rule, message)
    end
  end

  class ConstraintError < ValidationError
    def initialize(variable_name, rule, constraint_type, constraint_value, actual_value)
      message = build_constraint_message(variable_name, constraint_type, constraint_value, actual_value)
      super(variable_name, rule, message)
    end

    private

    def build_constraint_message(variable_name, constraint_type, constraint_value, actual_value)
      case constraint_type
      when :min_length
        "#{variable_name} must be at least #{constraint_value} characters long, got #{actual_value.length}"
      when :max_length
        "#{variable_name} must be at most #{constraint_value} characters long, got #{actual_value.length}"
      when :min
        "#{variable_name} must be at least #{constraint_value}, got #{actual_value}"
      when :max
        "#{variable_name} must be at most #{constraint_value}, got #{actual_value}"
      when :in
        "#{variable_name} must be one of #{constraint_value.inspect}, got #{actual_value.inspect}"
      else
        "#{variable_name} failed constraint #{constraint_type}: #{constraint_value}"
      end
    end
  end

  class ValidationErrors < Error
    attr_reader :errors

    def initialize(errors)
      @errors = errors
      super(build_message)
    end

    private

    def build_message
      "Environment validation failed:\n" +
        errors.map { |e| "  - #{e.message}" }.join("\n")
    end
  end
end
