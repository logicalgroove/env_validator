# frozen_string_literal: true

require_relative "types"
require_relative "error"

module EnvValidator
  class Validator
    def initialize(configuration)
      @config = configuration
    end

    def validate!
      errors = []

      @config.applicable_rules.each do |rule|
        validate_rule(rule)
      rescue ValidationError => e
        errors << e
      end

      raise ValidationErrors, errors unless errors.empty?

      true
    end

    private

    def validate_rule(rule)
      value = ENV[rule.name.to_s]

      # Handle missing required variables
      raise MissingVariableError.new(rule.name, rule) if rule.required? && value.nil?

      # If optional and missing, use default if available
      if value.nil? && rule.optional?
        return unless rule.has_default?

        ENV[rule.name.to_s] = rule.default.to_s
        value = rule.default.to_s

        # Optional and no default, skip validation

      end

      return if value.nil? # Should not happen but safety check

      # Validate type
      validate_type(rule, value)

      # Validate format if specified
      validate_format(rule, value) if rule.has_format?

      # Validate constraints
      validate_constraints(rule, value) if rule.has_constraints?

      # Run custom validator if specified
      validate_custom(rule, value) if rule.has_custom_validator?
    end

    def validate_type(rule, value)
      type_validator = Types.get_validator(rule.type)
      type_validator.validate(value)
    rescue ::TypeError
      raise EnvValidator::TypeError.new(rule.name, rule, rule.type, value)
    rescue ArgumentError
      raise EnvValidator::TypeError.new(rule.name, rule, rule.type, value)
    end

    def validate_format(rule, value)
      pattern = rule.format
      return if value.to_s.match?(pattern)

      raise FormatError.new(rule.name, rule, pattern)
    end

    def validate_constraints(rule, value)
      rule.constraints.each do |constraint_type, constraint_value|
        validate_constraint(rule, value, constraint_type, constraint_value)
      end
    end

    def validate_constraint(rule, value, constraint_type, constraint_value)
      case constraint_type
      when :min_length
        if value.to_s.length < constraint_value
          raise ConstraintError.new(rule.name, rule, constraint_type, constraint_value, value)
        end
      when :max_length
        if value.to_s.length > constraint_value
          raise ConstraintError.new(rule.name, rule, constraint_type, constraint_value, value)
        end
      when :min
        # Coerce value to numeric for comparison
        numeric_value = coerce_to_numeric(rule, value)
        if numeric_value < constraint_value
          raise ConstraintError.new(rule.name, rule, constraint_type, constraint_value, value)
        end
      when :max
        # Coerce value to numeric for comparison
        numeric_value = coerce_to_numeric(rule, value)
        if numeric_value > constraint_value
          raise ConstraintError.new(rule.name, rule, constraint_type, constraint_value, value)
        end
      when :in
        unless constraint_value.include?(value.to_s)
          raise ConstraintError.new(rule.name, rule, constraint_type, constraint_value, value)
        end
      end
    end

    def validate_custom(rule, value)
      result = rule.custom_validator.call(value)
      raise ValidationError.new(rule.name, rule, "Custom validation failed for #{rule.name}") unless result
    rescue StandardError => e
      raise e if e.is_a?(ValidationError)

      raise ValidationError.new(rule.name, rule, "Custom validation error: #{e.message}")
    end

    def coerce_to_numeric(rule, value)
      case rule.type
      when :integer
        Integer(value)
      when :float
        Float(value)
      else
        # For non-numeric types, try to convert anyway
        begin
          Float(value)
        rescue ArgumentError
          raise ConstraintError.new(rule.name, rule, :type, "numeric", value)
        end
      end
    end
  end
end
