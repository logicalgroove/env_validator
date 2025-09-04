# frozen_string_literal: true

require "uri"
require "json"
require "base64"

module EnvValidator
  module Types
    class Base
      def validate(value)
        raise NotImplementedError, "Subclasses must implement #validate"
      end

      def coerce(value)
        value # Default: no coercion
      end
    end

    class String < Base
      def validate(value)
        return true if value.is_a?(::String)

        raise TypeError, "Expected string, got #{value.class}"
      end
    end

    class Integer < Base
      def validate(value)
        # Try to convert to integer
        Integer(value)
        true
      rescue ArgumentError
        raise TypeError, "Expected integer, got #{value.inspect}"
      end

      def coerce(value)
        Integer(value)
      end
    end

    class Float < Base
      def validate(value)
        # Try to convert to float
        Float(value)
        true
      rescue ArgumentError
        raise TypeError, "Expected float, got #{value.inspect}"
      end

      def coerce(value)
        Float(value)
      end
    end

    class Boolean < Base
      TRUTHY_VALUES = %w[true 1 yes y on].freeze
      FALSY_VALUES = %w[false 0 no n off].freeze
      VALID_VALUES = (TRUTHY_VALUES + FALSY_VALUES).freeze

      def validate(value)
        normalized = value.to_s.downcase.strip
        return true if VALID_VALUES.include?(normalized)

        raise TypeError, "Expected boolean (#{VALID_VALUES.join(", ")}), got #{value.inspect}"
      end

      def coerce(value)
        normalized = value.to_s.downcase.strip
        TRUTHY_VALUES.include?(normalized)
      end
    end

    class URL < Base
      def validate(value)
        uri = URI.parse(value.to_s)

        # Must have a scheme and host for a valid URL
        raise TypeError, "Expected valid URL with scheme and host, got #{value.inspect}" unless uri.scheme && uri.host

        # Must be HTTP or HTTPS
        unless %w[http https].include?(uri.scheme.downcase)
          raise TypeError, "Expected HTTP or HTTPS URL, got #{value.inspect}"
        end

        true
      rescue URI::InvalidURIError
        raise TypeError, "Expected valid URL, got #{value.inspect}"
      end

      def coerce(value)
        URI.parse(value.to_s)
      end
    end

    class Email < Base
      # Basic email regex - not RFC compliant but good enough for most cases
      EMAIL_REGEX = /\A[^@\s]+@[^@\s]+\.[^@\s]+\z/

      def validate(value)
        raise TypeError, "Expected valid email address, got #{value.inspect}" unless value.to_s.match?(EMAIL_REGEX)

        true
      end
    end

    class Json < Base
      def validate(value)
        JSON.parse(value.to_s)
        true
      rescue JSON::ParserError
        raise TypeError, "Expected valid JSON, got #{value.inspect}"
      end

      def coerce(value)
        JSON.parse(value.to_s)
      end
    end

    class Base64 < Base
      def validate(value)
        # Check if it's valid base64
        ::Base64.strict_decode64(value.to_s)
        true
      rescue ArgumentError
        raise TypeError, "Expected valid Base64 string, got #{value.inspect}"
      end

      def coerce(value)
        ::Base64.strict_decode64(value.to_s)
      end
    end

    class FilePath < Base
      def validate(value)
        path = value.to_s
        unless File.exist?(path) && File.file?(path)
          raise TypeError, "Expected existing file path, got #{value.inspect}"
        end

        true
      end
    end

    class DirPath < Base
      def validate(value)
        path = value.to_s
        unless File.exist?(path) && File.directory?(path)
          raise TypeError, "Expected existing directory path, got #{value.inspect}"
        end

        true
      end
    end

    # Registry for type lookup
    TYPE_REGISTRY = {
      string: String,
      integer: Integer,
      float: Float,
      boolean: Boolean,
      url: URL,
      email: Email,
      json: Json,
      base64: Base64,
      file_path: FilePath,
      dir_path: DirPath
    }.freeze

    def self.get_validator(type)
      validator_class = TYPE_REGISTRY[type.to_sym]
      raise ArgumentError, "Unknown type: #{type}" unless validator_class

      validator_class.new
    end
  end
end
