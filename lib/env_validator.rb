# frozen_string_literal: true

require_relative "env_validator/version"
require_relative "env_validator/error"
require_relative "env_validator/configuration"
require_relative "env_validator/validator"
require_relative "env_validator/types"

module EnvValidator
  class << self
    def configure(&block)
      @configuration = Configuration.new
      @configuration.instance_eval(&block)
      @configuration
    end

    def validate!
      raise Error, "No configuration defined. Call EnvValidator.configure first." unless @configuration

      validator = Validator.new(@configuration)
      validator.validate!
    end

    attr_reader :configuration

    def reset!
      @configuration = nil
    end
  end
end
