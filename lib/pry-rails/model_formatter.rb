# frozen_string_literal: true

module PryRails
  # Renders a summary of a model's columns and associations (or, for
  # Mongoid, fields and relations) as colorized text, for the `show-model`
  # and `show-models` commands.
  class ModelFormatter
    # Formats an ActiveRecord model: its class name, its columns (or a
    # "Table doesn't exist" notice if the table is missing), and its
    # associations, sorted by association type and then target name.
    #
    # @param model [Class] an ActiveRecord::Base subclass
    # @return [String] the formatted, colorized summary
    def format_active_record(model)
      out = [format_model_name(model)]
      out.concat(format_active_record_columns(model))
      out.concat(format_active_record_reflections(model))
      out.join("\n")
    end

    # Formats a Mongoid model: its class name, its fields, and its
    # relations (embedded and referenced associations alike).
    #
    # @param model [Class] a class that includes Mongoid::Document
    # @return [String] the formatted, colorized summary
    def format_mongoid(model)
      out = [format_model_name(model)]
      out.concat(format_mongoid_fields(model))
      out.concat(format_mongoid_relations(model))
      out.join("\n")
    end

    private

    def format_active_record_columns(model)
      return [format_error("Table doesn't exist")] unless model.table_exists?

      model.columns.map { |column| format_column(column.name, column.type) }
    end

    def format_active_record_reflections(model)
      reflections = model.reflections.sort_by do |other_model, reflection|
        [reflection.macro.to_s, other_model.to_s]
      end

      reflections.map do |other_model, reflection|
        options = active_record_reflection_options(reflection)
        format_association(reflection.macro, other_model, options)
      end
    end

    def active_record_reflection_options(reflection)
      options = []

      options << "through #{text.blue ":#{reflection.options[:through]}"}" if reflection.options[:through].present?

      if reflection.options[:class_name].present?
        options << "class_name #{text.green ":#{reflection.options[:class_name]}"}"
      end

      if reflection.options[:foreign_key].present?
        options << "foreign_key #{text.red ":#{reflection.options[:foreign_key]}"}"
      end

      options
    end

    def format_mongoid_fields(model)
      model.fields.values.sort_by(&:name).map do |column|
        format_column(column.name, column.options[:type])
      end
    end

    def format_mongoid_relations(model)
      model.relations.map do |other_model, ref|
        options = mongoid_relation_options(ref)
        format_association(kind_of_relation(ref.relation), other_model, options)
      end
    end

    def mongoid_relation_options(ref)
      options = []
      options << 'autosave'  if ref.options[:autosave] || ref.autosave?
      options << 'autobuild' if ref.options[:autobuild] || ref.autobuilding?
      options << 'validate'  if ref.options[:validate] || ref.validate?

      options << "dependent-#{ref.options[:dependent] || ref.dependent}" if ref.options[:dependent] || ref.dependent

      options
    end

    def format_model_name(model)
      text.bright_blue model
    end

    def format_column(name, type)
      "  #{name}: #{text.green type}"
    end

    def format_association(type, other, options = [])
      options_string = options.any? ? " (#{options.join(', ')})" : ''
      "  #{type} #{text.blue ":#{other}"}#{options_string}"
    end

    def format_error(message)
      "  #{text.red message}"
    end

    # Maps a Mongoid relation's internal class to the human-readable
    # macro name (`has_many`, `belongs_to`, etc.) that its ActiveRecord
    # equivalent would use.
    def kind_of_relation(relation)
      case relation.to_s.sub(/^Mongoid::(Relations::|Association::)/, '')
      when 'Referenced::Many', 'Referenced::HasMany::Proxy'
        'has_many'
      when 'Referenced::One', 'Referenced::HasOne::Proxy'
        'has_one'
      when 'Referenced::In', 'Referenced::BelongsTo::Proxy'
        'belongs_to'
      when 'Referenced::HasAndBelongsToMany::Proxy'
        'has_and_belongs_to_many'
      when 'Embedded::Many', 'Embedded::EmbedsMany::Proxy'
        'embeds_many'
      when 'Embedded::One', 'Embedded::EmbedsOne::Proxy'
        'embeds_one'
      when 'Embedded::In', 'Embedded::EmbeddedIn::Proxy'
        'embedded_in'
      else
        '(unknown relation)'
      end
    end

    def text
      Pry::Helpers::Text
    end
  end
end
