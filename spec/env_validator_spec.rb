# frozen_string_literal: true

RSpec.describe EnvValidator do
  before(:each) do
    # Reset configuration before each test
    EnvValidator.reset!

    # Clean up environment variables that might interfere with tests
    test_vars = %w[TEST_VAR TEST_STRING TEST_INT TEST_BOOL TEST_URL TEST_EMAIL TEST_JSON]
    test_vars.each { |var| ENV.delete(var) }
  end

  it "has a version number" do
    expect(EnvValidator::VERSION).not_to be nil
  end

  describe ".configure" do
    it "creates a configuration with required variables" do
      config = EnvValidator.configure do
        required :TEST_VAR, type: :string
      end

      expect(config).to be_a(EnvValidator::Configuration)
      expect(config.rules).to have_key(:TEST_VAR)
    end

    it "creates a configuration with optional variables" do
      config = EnvValidator.configure do
        optional :TEST_VAR, type: :string, default: "default_value"
      end

      expect(config.rules[:TEST_VAR]).to be_optional
      expect(config.rules[:TEST_VAR].default).to eq("default_value")
    end
  end

  describe ".validate!" do
    it "raises error when no configuration is defined" do
      expect { EnvValidator.validate! }.to raise_error(
        EnvValidator::Error,
        "No configuration defined. Call EnvValidator.configure first."
      )
    end

    context "with required variables" do
      it "passes when all required variables are present" do
        ENV["TEST_VAR"] = "test_value"

        EnvValidator.configure do
          required :TEST_VAR, type: :string
        end

        expect { EnvValidator.validate! }.not_to raise_error
      end

      it "raises ValidationErrors when required variable is missing" do
        ENV.delete("TEST_VAR")

        EnvValidator.configure do
          required :TEST_VAR, type: :string
        end

        expect { EnvValidator.validate! }.to raise_error(
          EnvValidator::ValidationErrors,
          /TEST_VAR is required but not set/
        )
      end

      it "raises ValidationErrors with multiple missing variables" do
        ENV.delete("TEST_VAR1")
        ENV.delete("TEST_VAR2")

        EnvValidator.configure do
          required :TEST_VAR1, type: :string
          required :TEST_VAR2, type: :string
        end

        expect { EnvValidator.validate! }.to raise_error(
          EnvValidator::ValidationErrors
        ) do |error|
          expect(error.errors.length).to eq(2)
          expect(error.message).to include("TEST_VAR1")
          expect(error.message).to include("TEST_VAR2")
        end
      end
    end

    context "with type validation" do
      it "validates string type" do
        ENV["TEST_STRING"] = "hello world"

        EnvValidator.configure do
          required :TEST_STRING, type: :string
        end

        expect { EnvValidator.validate! }.not_to raise_error
      end

      it "validates integer type" do
        ENV["TEST_INT"] = "42"

        EnvValidator.configure do
          required :TEST_INT, type: :integer
        end

        expect { EnvValidator.validate! }.not_to raise_error
      end

      it "raises TypeError for invalid integer" do
        ENV["TEST_INT"] = "not_a_number"

        EnvValidator.configure do
          required :TEST_INT, type: :integer
        end

        expect { EnvValidator.validate! }.to raise_error(
          EnvValidator::ValidationErrors,
          /TEST_INT must be an integer/
        )
      end

      it "validates boolean type with truthy values" do
        %w[true 1 yes y on].each do |value|
          ENV["TEST_BOOL"] = value

          EnvValidator.configure do
            required :TEST_BOOL, type: :boolean
          end

          expect { EnvValidator.validate! }.not_to raise_error
          EnvValidator.reset!
        end
      end

      it "validates boolean type with falsy values" do
        %w[false 0 no n off].each do |value|
          ENV["TEST_BOOL"] = value

          EnvValidator.configure do
            required :TEST_BOOL, type: :boolean
          end

          expect { EnvValidator.validate! }.not_to raise_error
          EnvValidator.reset!
        end
      end

      it "raises TypeError for invalid boolean" do
        ENV["TEST_BOOL"] = "invalid_bool"

        EnvValidator.configure do
          required :TEST_BOOL, type: :boolean
        end

        expect { EnvValidator.validate! }.to raise_error(
          EnvValidator::ValidationErrors,
          /TEST_BOOL must be a boolean/
        )
      end

      it "validates URL type" do
        ENV["TEST_URL"] = "https://example.com/path"

        EnvValidator.configure do
          required :TEST_URL, type: :url
        end

        expect { EnvValidator.validate! }.not_to raise_error
      end

      it "raises TypeError for invalid URL" do
        ENV["TEST_URL"] = "not_a_valid_url"

        EnvValidator.configure do
          required :TEST_URL, type: :url
        end

        expect { EnvValidator.validate! }.to raise_error(
          EnvValidator::ValidationErrors,
          /TEST_URL must be a valid URL/
        )
      end
    end

    context "with optional variables and defaults" do
      it "uses default value when optional variable is missing" do
        ENV.delete("TEST_VAR")

        EnvValidator.configure do
          optional :TEST_VAR, type: :string, default: "default_value"
        end

        expect { EnvValidator.validate! }.not_to raise_error
        expect(ENV["TEST_VAR"]).to eq("default_value")
      end

      it "uses provided value over default" do
        ENV["TEST_VAR"] = "provided_value"

        EnvValidator.configure do
          optional :TEST_VAR, type: :string, default: "default_value"
        end

        expect { EnvValidator.validate! }.not_to raise_error
        expect(ENV["TEST_VAR"]).to eq("provided_value")
      end
    end

    context "with format validation" do
      it "validates format with regex" do
        ENV["TEST_VAR"] = "sk_test_123456"

        EnvValidator.configure do
          required :TEST_VAR, type: :string, format: /^sk_[a-zA-Z0-9_]+$/
        end

        expect { EnvValidator.validate! }.not_to raise_error
      end

      it "raises FormatError for invalid format" do
        ENV["TEST_VAR"] = "invalid_format"

        EnvValidator.configure do
          required :TEST_VAR, type: :string, format: /^sk_[a-zA-Z0-9_]+$/
        end

        expect { EnvValidator.validate! }.to raise_error(
          EnvValidator::ValidationErrors,
          /TEST_VAR format is invalid/
        )
      end
    end

    context "with constraints" do
      it "validates string length constraints" do
        ENV["TEST_VAR"] = "12345"

        EnvValidator.configure do
          required :TEST_VAR, type: :string, min_length: 3, max_length: 10
        end

        expect { EnvValidator.validate! }.not_to raise_error
      end

      it "raises ConstraintError for min_length violation" do
        ENV["TEST_VAR"] = "ab"

        EnvValidator.configure do
          required :TEST_VAR, type: :string, min_length: 5
        end

        expect { EnvValidator.validate! }.to raise_error(
          EnvValidator::ValidationErrors,
          /TEST_VAR must be at least 5 characters long/
        )
      end

      it "validates integer range constraints" do
        ENV["TEST_INT"] = "50"

        EnvValidator.configure do
          required :TEST_INT, type: :integer, min: 10, max: 100
        end

        expect { EnvValidator.validate! }.not_to raise_error
      end

      it "validates inclusion constraints" do
        ENV["TEST_VAR"] = "production"

        EnvValidator.configure do
          required :TEST_VAR, type: :string, in: %w[development test production]
        end

        expect { EnvValidator.validate! }.not_to raise_error
      end
    end

    context "with custom validators" do
      it "passes custom validation" do
        ENV["TEST_VAR"] = "custom_valid_value"

        EnvValidator.configure do
          required :TEST_VAR, type: :string do |value|
            value.start_with?("custom_")
          end
        end

        expect { EnvValidator.validate! }.not_to raise_error
      end

      it "fails custom validation" do
        ENV["TEST_VAR"] = "invalid_value"

        EnvValidator.configure do
          required :TEST_VAR, type: :string do |value|
            value.start_with?("custom_")
          end
        end

        expect { EnvValidator.validate! }.to raise_error(
          EnvValidator::ValidationErrors,
          /Custom validation failed/
        )
      end
    end
  end
end
