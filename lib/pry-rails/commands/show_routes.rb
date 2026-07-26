# frozen_string_literal: true

module PryRails
  # `show-routes` pry command: prints the application's routes in match
  # order, formatted the same way `rails routes` does, optionally
  # filtered with one or more `-G`/`--grep` patterns.
  class ShowRoutes < Pry::ClassCommand
    match 'show-routes'
    group 'Rails'
    description 'Show all routes in match order.'
    banner <<-BANNER
    Usage: show-routes [-G]
    show-routes displays the current Rails app's routes.
    BANNER

    def options(opt)
      opt.on :G, 'grep', 'Filter output by regular expression',
             argument: true,
             as: Array
    end

    def process
      Rails.application.reload_routes!
      all_routes = Rails.application.routes.routes

      output.puts grep_routes(format_routes(all_routes)).join("\n")
    end

    # Takes an array of lines. Returns a list filtered by the conditions in
    # `opts[:G]`.
    def grep_routes(formatted)
      return formatted unless opts[:G]

      grep_opts = opts[:G]

      grep_opts.reduce(formatted) do |lines, pattern|
        lines.grep(Regexp.new(pattern))
      end
    end

    def format_routes(all_routes)
      require 'action_dispatch/routing/inspector'

      ActionDispatch::Routing::RoutesInspector
        .new(all_routes)
        .format(ActionDispatch::Routing::ConsoleFormatter::Sheet.new)
        .split("\n")
    end

    PryRails::Commands.add_command(self)
  end
end
