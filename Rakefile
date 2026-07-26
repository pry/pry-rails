# frozen_string_literal: true

require 'rubygems'
require 'bundler/setup'
require 'bundler/gem_tasks'
require 'rake/testtask'

Rake::TestTask.new do |t|
  t.libs.push('pry-rails', 'spec')
  t.pattern = 'spec/*_spec.rb'
  t.warning = false
end

desc 'Start the Rails console'
task console: :development_env do
  require 'rails/command'
  require 'rails/commands/console/console_command'

  Rails::Console.start(Rails.application)
end

task :development_env do
  ENV['RAILS_ENV'] = 'development'
  require File.expand_path('spec/config/environment', __dir__)
  Dir.chdir(Rails.application.root)
end

task default: [:test]
