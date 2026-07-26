# frozen_string_literal: true

require 'spec_helper'

describe PryRails::ModelFormatter do
  let(:formatter) { PryRails::ModelFormatter.new }

  describe 'active record reflection formatting' do
    it 'includes an explicit foreign_key when the association declares one' do
      reflection = Struct.new(:options).new({ foreign_key: 'custom_id' })

      options = formatter.send(:active_record_reflection_options, reflection)

      _(options.join).must_include 'foreign_key'
      _(options.join).must_include 'custom_id'
    end
  end

  describe 'mongoid relation option formatting' do
    it 'includes autosave/autobuild/dependent when the relation predicates say so' do
      ref = Struct.new(:options) do
        def autosave? = true
        def autobuilding? = true
        def validate? = false
        def dependent = :destroy
      end.new({})

      options = formatter.send(:mongoid_relation_options, ref)

      _(options).must_include 'autosave'
      _(options).must_include 'autobuild'
      _(options).must_include 'dependent-destroy'
      _(options).wont_include 'validate'
    end
  end

  describe 'mongoid relation type mapping' do
    {
      'Mongoid::Association::Referenced::Many' => 'has_many',
      'Mongoid::Association::Referenced::HasMany::Proxy' => 'has_many',
      'Mongoid::Association::Referenced::One' => 'has_one',
      'Mongoid::Association::Referenced::HasOne::Proxy' => 'has_one',
      'Mongoid::Association::Referenced::In' => 'belongs_to',
      'Mongoid::Association::Referenced::BelongsTo::Proxy' => 'belongs_to',
      'Mongoid::Association::Referenced::HasAndBelongsToMany::Proxy' => 'has_and_belongs_to_many',
      'Mongoid::Association::Embedded::Many' => 'embeds_many',
      'Mongoid::Association::Embedded::EmbedsMany::Proxy' => 'embeds_many',
      'Mongoid::Association::Embedded::One' => 'embeds_one',
      'Mongoid::Association::Embedded::EmbedsOne::Proxy' => 'embeds_one',
      'Mongoid::Association::Embedded::In' => 'embedded_in',
      'Mongoid::Association::Embedded::EmbeddedIn::Proxy' => 'embedded_in',
      'SomeGem::Weird::Relation' => '(unknown relation)'
    }.each do |relation_name, expected_macro|
      it "maps #{relation_name} to #{expected_macro}" do
        _(formatter.send(:kind_of_relation, relation_name)).must_equal expected_macro
      end
    end
  end
end
