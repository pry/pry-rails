# frozen_string_literal: true

require 'spec_helper'

module PryRailsSpec
  # A stand-in Rails application class, namespaced (unlike the top-level
  # TestApp used everywhere else) so PryRails::Prompt.project_name has a
  # containing module name to report. Deliberately empty: only its class
  # and module nesting matter for these specs.
  class NamespacedApp # rubocop:disable Lint/EmptyClass
  end
end

describe PryRails::Prompt do
  # Temporarily swaps out Rails.application for the duration of the block,
  # restoring the original afterward.
  def with_rails_application(app)
    original = Rails.method(:application)
    Rails.define_singleton_method(:application) { app }
    yield
  ensure
    Rails.define_singleton_method(:application, original)
  end

  after do
    Rails.env = 'test'
  end

  describe '.formatted_env' do
    it 'colorizes production in bold red' do
      Rails.env = 'production'

      _(PryRails::Prompt.formatted_env).must_equal(
        Pry::Helpers::Text.red(Pry::Helpers::Text.bold('production'))
      )
    end

    it 'colorizes development in green' do
      Rails.env = 'development'

      _(PryRails::Prompt.formatted_env).must_equal Pry::Helpers::Text.green('development')
    end

    it 'leaves other environments uncolored' do
      Rails.env = 'staging'

      _(PryRails::Prompt.formatted_env).must_equal 'staging'
    end
  end

  describe '.project_name' do
    it "returns the underscored name of the app's containing module" do
      with_rails_application(PryRailsSpec::NamespacedApp.new) do
        _(PryRails::Prompt.project_name).must_equal 'pry_rails_spec'
      end
    end
  end

  describe 'the :rails prompt' do
    it 'renders the ring size, project/env, target, and (when nested) the nest level' do
      with_rails_application(PryRailsSpec::NamespacedApp.new) do
        prompt = Pry::Prompt[:rails]
        pry = Pry.new

        top_level = prompt.prompt_procs.first.call(self, 0, pry)
        _(top_level).must_match(/^\[\d+\] \[pry_rails_spec\]\[test\] pry\(.*\)> $/)

        nested = prompt.prompt_procs.first.call(self, 2, pry)
        _(nested).must_match(/:2> $/)

        class_mode = prompt.prompt_procs.last.call(self, 0, pry)
        _(class_mode).must_match(/\* $/)
      end
    end
  end
end
