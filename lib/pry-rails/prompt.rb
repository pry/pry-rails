# frozen_string_literal: true

# The gem's top-level namespace; see `lib/pry-rails.rb` for the entry point.
module PryRails
  # Provides the `:rails` custom Pry prompt (see the `change-prompt`
  # command), which shows the current Rails environment (colorized red
  # in production, green in development) and the app's folder name, e.g.
  # `[1] [myapp][development] pry(main)>`.
  class Prompt
    class << self
      # @return [String] the current Rails environment, colorized
      def formatted_env
        if Rails.env.production?
          bold_env = Pry::Helpers::Text.bold(Rails.env)
          Pry::Helpers::Text.red(bold_env)
        elsif Rails.env.development?
          Pry::Helpers::Text.green(Rails.env)
        else
          Rails.env
        end
      end

      # @return [String] the underscored name of the Rails application's
      #   containing module (i.e. the app's directory/project name)
      def project_name
        Rails.application.class.module_parent_name.underscore
      end
    end
  end

  desc = "Includes the current Rails environment and project folder name.\n" \
         '[1] [project_name][Rails.env] pry(main)>'

  # Pry::Prompt.add has been available since the pry >= 0.13.0 this gem
  # already requires.
  Pry::Prompt.add 'rails', desc, %w[> *] do |target_self, nest_level, pry, sep|
    "[#{pry.input_ring.size}] " \
      "[#{Prompt.project_name}][#{Prompt.formatted_env}] " \
      "#{pry.config.prompt_name}(#{Pry.view_clip(target_self)})" \
      "#{":#{nest_level}" unless nest_level.zero?}#{sep} "
  end
end
