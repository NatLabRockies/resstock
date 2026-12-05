# frozen_string_literal: true

# Collection of helper methods related to XML validation.
module XMLValidator
  # Gets an OpenStudio::XMLValidator object for the supplied XSD schema or Schematron path.
  #
  # @param schema_or_schematron_path [String] Path to the XSD schema or Schematron file
  # @return [OpenStudio::XMLValidator] OpenStudio XMLValidator object
  def self.get_xml_validator(schema_or_schematron_path)
    # Validators are expensive to create (they parse the schema/schematron), so reuse them
    @validators ||= {}
    @validators[schema_or_schematron_path] ||= OpenStudio::XMLValidator.new(schema_or_schematron_path)
    return @validators[schema_or_schematron_path]
  end

  # Validates an HPXML file against a XSD schema file.
  #
  # @param hpxml_path [String] Path to the HPXML file
  # @param validator [OpenStudio::XMLValidator] OpenStudio XMLValidator object
  # @return [Array<Array<String>, Array<String>>] list of error messages, list of warning messages
  def self.validate_against_schema(hpxml_path, validator)
    errors, warnings = [], []
    validator.validate(hpxml_path)
    validator.errors.each do |e|
      next unless e.logMessage.count(':') >= 2

      # Clean up message
      msg_txt = e.logMessage.split(':')[2..-1].join(':').strip
      msg_txt = msg_txt.gsub("{#{HPXML::NameSpace}}", '').gsub("\n", '')
      errors.append(msg_txt)
    end
    warnings += validator.warnings.map { |w| w.logMessage }
    return errors, warnings
  end

  # Validates an HPXML file against a Schematron file.
  #
  # @param hpxml_path [String] Path to the HPXML file
  # @param validator [OpenStudio::XMLValidator] OpenStudio XMLValidator object
  # @param hpxml_element [Oga::XML::Element] Root XML element of the HPXML document
  # @return [Array<Array<String>, Array<String>>] list of error messages, list of warning messages
  def self.validate_against_schematron(hpxml_path, validator, hpxml_element)
    errors, warnings = [], []
    validator.validate(hpxml_path)
    if validator.fullValidationReport.is_initialized
      report_doc = Oga.parse_xml(validator.fullValidationReport.get)

      # Parse validation report for user-friendly errors/warnings
      current_context = nil
      current_context_idx = 0
      context_counts = Hash.new(0)
      XMLHelper.get_elements(report_doc, '//svrl:schematron-output/svrl:*').each do |n|
        if n.name == 'active-pattern'
          # Each pattern traverses the document independently
          context_counts.clear
        elsif n.name == 'fired-rule'
          # Keep track of current context and the index of the matched element within that context
          current_context = XMLHelper.get_attribute_value(n, 'context')
          current_context_idx = context_counts[current_context]
          context_counts[current_context] += 1
        elsif n.name == 'failed-assert' || n.name == 'successful-report'
          # Error
          msg_txt = XMLHelper.get_value(n, 'svrl:text', :string)

          # Try to retrieve SystemIdentifier
          context_element = hpxml_element.xpath(current_context.gsub('h:', ''))[current_context_idx]
          if context_element.nil?
            fail "Could not find element at xpath '#{current_context}' with index #{current_context_idx}."
          end

          element_id = get_element_id(context_element)
          if element_id.nil?
            # Keep checking parent elements
            context_element.each_ancestor do |parent_element|
              element_id = get_element_id(parent_element)
              break unless element_id.nil?
            end
          end
          element_id_string = ", id: \"#{element_id}\"" unless element_id.nil?

          full_msg = "#{msg_txt} [context: #{current_context.gsub('h:', '')}#{element_id_string}]"
          if n.name == 'failed-assert'
            errors.append(full_msg)
          elsif n.name == 'successful-report'
            warnings.append(full_msg)
          end
        end
      end
    end
    return errors, warnings
  end

  # Gets the ID of the specified HPXML element
  #
  # @param element [Oga::XML::Element] XML element of interest
  # @return [String] ID of the HPXML element
  def self.get_element_id(element)
    if element.name.to_s == 'Building'
      return XMLHelper.get_attribute_value(XMLHelper.get_element(element, 'BuildingID'), 'id')
    else
      return XMLHelper.get_attribute_value(XMLHelper.get_element(element, 'SystemIdentifier'), 'id')
    end
  end

  # Merges the single-rule patterns of a Schematron file into fewer patterns to speed up validation.
  # Every pattern causes a separate traversal of the HPXML document, so rules whose contexts can never
  # match the same element (i.e., different final element names) are grouped into the same pattern.
  # Rules whose contexts may overlap are kept in separate patterns so that every rule still fires.
  #
  # @param schematron_path [String] Path to the source Schematron file (each pattern must have exactly one rule)
  # @param merged_path [String] Path to write the merged Schematron file
  # @return [nil]
  def self.merge_schematron_patterns(schematron_path, merged_path)
    source_contents = File.binread(schematron_path)
    line_ending = source_contents.include?("\r\n") ? "\r\n" : "\n"
    doc = Oga.parse_xml(source_contents)
    schema = doc.xpath('/sch:schema').first
    ns_elements = schema.xpath('sch:ns').map { |e| e.to_xml }

    groups = {} # Rules grouped by the name of the element they match
    unmergeable = [] # Rules whose contexts cannot be reliably reduced to a single element name
    schema.xpath('sch:pattern').each do |pattern|
      rules = pattern.xpath('sch:rule')
      fail 'Expected exactly one rule per pattern.' if rules.size != 1

      rule = rules[0]
      stripped = rule.get('context').dup
      stripped = stripped.gsub(/\[[^\[\]]*\]/, '') while stripped.include?('[')
      if stripped.match?(/\A(\/h:[A-Za-z0-9_]+)+\z/)
        element_name = stripped.split('/')[-1]
        groups[element_name] = [] if groups[element_name].nil?
        groups[element_name] << rule
      else
        unmergeable << rule
      end
    end

    # The Nth pattern comprises the Nth rule of every element name
    patterns = []
    (0...groups.values.map { |v| v.size }.max).each do |i|
      patterns << groups.values.select { |v| v.size > i }.map { |v| v[i] }
    end
    unmergeable.each { |rule| patterns << [rule] }

    lines = ['<?xml version="1.0" encoding="UTF-8"?>',
             "<!-- AUTO-GENERATED from #{File.basename(schematron_path)} by 'openstudio tasks.rb update_measures'; do not edit. -->",
             "<sch:schema xmlns:sch='http://purl.oclc.org/dsdl/schematron'>"]
    lines += ns_elements.map { |e| "  #{e}" }
    patterns.each_with_index do |rules, i|
      lines << '  <sch:pattern>'
      lines << "    <sch:title>[Merged #{i + 1}]</sch:title>"
      rules.each { |rule| lines << "    #{rule.to_xml}" }
      lines << '  </sch:pattern>'
    end
    lines << '</sch:schema>'
    # Use the same line endings as the source file
    File.binwrite(merged_path, (lines.join("\n") + "\n").gsub("\r\n", "\n").gsub("\n", line_ending))
  end
end
