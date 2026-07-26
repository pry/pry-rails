# frozen_string_literal: true

module PryRails
  # `show-models` pry command: eager-loads the app and prints every
  # ActiveRecord and Mongoid model it can find, optionally filtered (and
  # highlighted) with `-G`/`--grep`.
  class ShowModels < Pry::ClassCommand
    match 'show-models'
    group 'Rails'
    description 'Show all models.'

    def options(opt)
      opt.banner unindent <<-USAGE
      Usage: show-models

      show-models displays the current Rails app's models.
      USAGE

      opt.on :G, 'grep', 'Filter output by regular expression', argument: true
    end

    def process
      Rails.application.eager_load!

      @formatter = PryRails::ModelFormatter.new

      display_activerecord_models
      display_mongoid_models
    end

    def display_activerecord_models
      return unless defined?(ActiveRecord::Base)

      models = ActiveRecord::Base.descendants

      models.sort_by(&:to_s).each do |model|
        print_unless_filtered @formatter.format_active_record(model)
      end
    end

    def display_mongoid_models
      return unless defined?(Mongoid::Document)

      models = []

      ObjectSpace.each_object do |o|
        is_model = false

        begin
          # ActiveSupport's various deprecation proxies (DeprecationProxy,
          # DeprecatedConstantProxy, ...) undefine virtually all of their
          # instance methods -- including #is_a?/#instance_of?/#class --
          # so that calling *anything* on them emits a warning and
          # delegates to the wrapped object. `Class === o` inspects `o`'s
          # real runtime class without calling a method on `o` itself, so
          # merely checking whether it's a Class doesn't itself trigger
          # that warning (and correctly answers "no" for every one of
          # those proxies, since none of them really are one). BasicObject
          # instances (and other "weird" objects ObjectSpace happens to
          # turn up) don't support #ancestors either, so the whole check
          # is wrapped.
          is_model = Class === o && o.ancestors.include?(Mongoid::Document)
        rescue StandardError
          # If it's a weird object, it's not what we want anyway.
        end

        models << o if is_model
      end

      models.sort_by(&:to_s).each do |model|
        print_unless_filtered @formatter.format_mongoid(model)
      end
    end

    def print_unless_filtered(str)
      if opts.present?(:G)
        return unless str =~ grep_regex

        str = colorize_matches(str) # :(
      end
      output.puts str
    end

    def colorize_matches(string)
      if Pry.color
        string.to_s.gsub(grep_regex) { |s| "\e[7m#{s}\e[27m" }
      else
        string
      end
    end

    def grep_regex
      @grep_regex ||= Regexp.new(opts[:G], Regexp::IGNORECASE)
    end
  end
end

PryRails::Commands.add_command PryRails::ShowModels
