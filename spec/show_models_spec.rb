# frozen_string_literal: true

require 'spec_helper'

describe 'show-models' do
  it 'should print a list of models' do
    output = mock_pry('show-models', 'exit-all')

    beer_model = <<MODEL
Beer
  id: integer
  name: string
  type: string
  rating: integer
  ibu: integer
  abv: integer
  belongs_to :hacker
MODEL

    hacker_model = <<MODEL
Hacker
  id: integer
  social_ability: integer
  has_many :beers
  has_many :pokemons
MODEL

    pokemon_model = <<MODEL
Pokemon
  id: integer
  name: string
  caught: binary
  species: string
  abilities: string
  belongs_to :hacker
  has_many :beers (through :hacker)
MODEL

    if defined?(Mongoid)
      output.gsub!(/^ *_type: String\n/, '') # mongoid 3.0 and 3.1 differ on this
      output.gsub!('Moped::BSON', 'BSON')    # mongoid 3 and 4 differ on this

      mongoid_models = <<MODELS
Artist
  _id: BSON::ObjectId
  name: String
  embeds_one :beer (validate)
  embeds_many :instruments (validate)
Instrument
  _id: BSON::ObjectId
  name: String
  embedded_in :artist
MODELS

      _(output).must_include mongoid_models
    end

    # `require "rails/all"` (as a real app's config/application.rb would)
    # pulls in ActionText/ActiveStorage/ActionMailbox, which register their
    # own ActiveRecord models. Rather than pinning the exact set of
    # framework-internal models here (which varies across Rails versions),
    # just assert that our own app's models show up, correctly formatted
    # and alphabetically ordered among whatever else is present.
    _(output).must_include beer_model
    _(output).must_include hacker_model
    _(output).must_include pokemon_model

    _(output.index(beer_model)).must_be :<, output.index(hacker_model)
    _(output.index(hacker_model)).must_be :<, output.index(pokemon_model)
  end

  it 'should highlight the given phrase with --grep' do
    Pry.color = true

    output = mock_pry('show-models --grep rating', 'exit-all')

    _(output).must_include 'Beer'
    _(output).must_include "\e[7mrating\e[27m"
    _(output).wont_include 'Pokemon'

    _(output).wont_include 'Artist' if defined?(Mongoid)
  ensure
    Pry.color = false
  end

  if defined?(Mongoid)
    it 'should also filter for mongoid' do
      output = mock_pry('show-models --grep beer', 'exit-all')
      _(output).must_include 'Artist'
    end
  end
end
