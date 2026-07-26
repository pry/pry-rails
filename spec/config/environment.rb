# frozen_string_literal: true

# The host environment may already export RAILS_ENV=production (e.g. when
# this repo is checked out inside a deployment container); pin it to `test`
# so the app boots with test-appropriate settings and doesn't demand a real
# `secret_key_base`.
ENV['RAILS_ENV'] = 'test'

require 'rails'
require 'rails/all'
require 'active_support/core_ext'

require 'pry-rails'

# Mongoid is an optional runtime dependency of pry-rails (it's only used if
# the host app has it loaded), but it's a real test dependency here so the
# Mongoid-specific formatting code gets exercised. It only needs to be
# `require`d, not configured with a live client -- these specs only
# introspect model metadata (fields/relations), never perform I/O.
require 'mongoid'

# Initialize our test app

class TestApp < Rails::Application
  config.active_support.deprecation = :log
  config.eager_load = false

  config.secret_key_base = 'a' * 100

  config.root = File.expand_path('..', __dir__)
end

TestApp.initialize!

# Create in-memory database

ActiveRecord::Migration.verbose = false

ActiveRecord::Schema.define do
  create_table :pokemons do |t|
    t.string :name
    t.binary :caught
    t.string :species
    t.string :abilities
  end

  create_table :hackers do |t|
    t.integer :social_ability
  end

  create_table :beers do |t|
    t.string :name
    t.string :type
    t.integer :rating
    t.integer :ibu
    t.integer :abv
  end
end

# Define models

class Beer < ActiveRecord::Base
  belongs_to :hacker
end

class Hacker < ActiveRecord::Base
  has_many :pokemons
  has_many :beers
end

class Pokemon < ActiveRecord::Base
  belongs_to :hacker
  has_many :beers, through: :hacker
end

if defined?(Mongoid)
  class Artist
    include Mongoid::Document

    field :name, type: String
    embeds_one :beer
    embeds_many :instruments
  end

  class Instrument
    include Mongoid::Document

    field :name, type: String
    embedded_in :artist
  end
end
