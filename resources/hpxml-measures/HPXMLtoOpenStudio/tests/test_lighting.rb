# frozen_string_literal: true

require_relative '../resources/minitest_helper'
require 'openstudio'
require 'fileutils'
require_relative '../measure.rb'
require_relative '../resources/util.rb'
require_relative 'util.rb'

class HPXMLtoOpenStudioLightingTest < Minitest::Test
  def setup
    @root_path = File.absolute_path(File.join(File.dirname(__FILE__), '..', '..'))
    @sample_files_path = File.join(@root_path, 'workflow', 'sample_files')
    @tmp_hpxml_path = File.join(File.dirname(__FILE__), 'tmp.xml')
    @schema_validator = XMLValidator.get_xml_validator(File.join(File.dirname(__FILE__), '..', 'resources', 'hpxml_schema', 'HPXML.xsd'))
    @schematron_validator = XMLValidator.get_xml_validator(File.join(File.dirname(__FILE__), '..', 'resources', 'hpxml_schematron', 'EPvalidator.sch'))
  end

  def teardown
    cleanup_output_files([@tmp_hpxml_path])
  end

  def get_kwh_per_year(model, name, schedules_file = nil)
    sch_file_col_name_map = {
      Constants::ObjectTypeLightingInterior => :LightingInterior,
      Constants::ObjectTypeLightingExterior => :LightingExterior,
      Constants::ObjectTypeLightingExteriorHoliday => :LightingExteriorHoliday,
    }

    kwh_yr = 0.0
    model.getLightss.each do |ltg|
      next unless ltg.name.to_s.start_with?(name)

      if ltg.schedule.get.to_ScheduleFile.is_initialized
        hrs = schedules_file.annual_equivalent_full_load_hrs(col_name: SchedulesFile::Columns[sch_file_col_name_map[name]].name, schedules: schedules_file.tmp_schedules)
      else
        hrs = Schedule.annual_equivalent_full_load_hrs(model.yearDescription.get.assumedYear, ltg.schedule.get)
      end
      kwh_yr += UnitConversions.convert(hrs * ltg.lightingLevel.get * ltg.multiplier * ltg.space.get.multiplier, 'Wh', 'kWh')
    end
    model.getElectricEquipments.each do |ee|
      next unless ee.name.to_s.include?(name)

      if ee.schedule.get.to_ScheduleFile.is_initialized
        hrs = schedules_file.annual_equivalent_full_load_hrs(col_name: SchedulesFile::Columns[sch_file_col_name_map[name]].name, schedules: schedules_file.tmp_schedules)
      else
        hrs = Schedule.annual_equivalent_full_load_hrs(model.yearDescription.get.assumedYear, ee.schedule.get)
      end
      kwh_yr += UnitConversions.convert(hrs * ee.designLevel.get * ee.multiplier * ee.space.get.multiplier, 'Wh', 'kWh')
    end
    return kwh_yr
  end

  def test_lighting
    hpxml_names = ['base.xml',
                   'base-schedules-detailed-occupancy-stochastic.xml'] # Test w/ detailed schedules

    hpxml_names.each do |hpxml_name|
      args_hash = {}
      args_hash['hpxml_path'] = File.absolute_path(File.join(@sample_files_path, hpxml_name))
      model, _hpxml, hpxml_bldg = _test_measure(args_hash)

      if not hpxml_bldg.header.schedules_filepaths.empty?
        schedules_file = SchedulesFile.new(runner: nil,
                                           schedules_paths: hpxml_bldg.header.schedules_filepaths,
                                           year: model.yearDescription.get.assumedYear,
                                           output_path: nil)
      end

      # Check lighting
      assert_in_delta(1322, get_kwh_per_year(model, Constants::ObjectTypeLightingInterior, schedules_file).round, 1.0)
      assert_in_delta(98, get_kwh_per_year(model, Constants::ObjectTypeLightingExterior, schedules_file), 1.0)
    end
  end

  def test_lighting_garage
    args_hash = {}
    args_hash['hpxml_path'] = File.absolute_path(File.join(@sample_files_path, 'base-enclosure-2stories-garage.xml'))
    model, _hpxml, _hpxml_bldg = _test_measure(args_hash)

    # Check lighting
    assert_in_delta(1544, get_kwh_per_year(model, Constants::ObjectTypeLightingInterior), 1.0)
    assert_in_delta(42, get_kwh_per_year(model, Constants::ObjectTypeLightingGarage), 1.0)
    assert_in_delta(109, get_kwh_per_year(model, Constants::ObjectTypeLightingExterior), 1.0)
  end

  def test_exterior_holiday_lighting
    ['base.xml',
     'base-misc-defaults.xml',
     'base-lighting-holiday.xml',
     'base-lighting-holiday-detailed-schedules.xml'].each do |hpxml_name|
      args_hash = {}
      args_hash['hpxml_path'] = File.absolute_path(File.join(@sample_files_path, hpxml_name))
      model, _hpxml, hpxml_bldg = _test_measure(args_hash)

      if not hpxml_bldg.header.schedules_filepaths.empty?
        schedules_file = SchedulesFile.new(runner: nil,
                                           schedules_paths: hpxml_bldg.header.schedules_filepaths,
                                           year: model.yearDescription.get.assumedYear,
                                           output_path: nil)
      end

      if hpxml_name == 'base-lighting-holiday.xml'
        # Check exterior holiday lighting (1.1 kWh/day for Nov 24 - Jan 6, i.e., 44 days)
        assert_in_delta(1.1 * 44, get_kwh_per_year(model, Constants::ObjectTypeLightingExteriorHoliday), 1.0)
      elsif hpxml_name == 'base-lighting-holiday-detailed-schedules.xml'
        # Check exterior holiday lighting (1.1 kWh/day for the 40 days the schedule file is non-zero)
        assert_in_delta(1.1 * 40, get_kwh_per_year(model, Constants::ObjectTypeLightingExteriorHoliday, schedules_file), 1.0)
      else
        assert_equal(false, hpxml_bldg.lighting.holiday_exists)
      end
    end

    # Check holiday monthly multipliers, which only apply during the holiday period
    { '1, 2, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1' => 1.1 * 44, # Feb is outside the holiday period
      '1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 2' => 1.1 * (7 + 31 * 2 + 6) }.each do |monthly_mults, expected_kwh|
      args_hash = {}
      args_hash['hpxml_path'] = @tmp_hpxml_path
      hpxml, hpxml_bldg = _create_hpxml('base-lighting-holiday.xml')
      hpxml_bldg.lighting.holiday_monthly_multipliers = monthly_mults
      XMLHelper.write_file(hpxml.to_doc, @tmp_hpxml_path)
      model, _hpxml, _hpxml_bldg = _test_measure(args_hash)
      assert_in_delta(expected_kwh, get_kwh_per_year(model, Constants::ObjectTypeLightingExteriorHoliday), 1.0)
    end
  end

  def test_exterior_holiday_lighting_vacancy
    # Vacancy from Dec 1 - Jan 31
    { 'base-lighting-holiday.xml' => 7, # Nov 24 - Nov 30
      'base-lighting-holiday-detailed-schedules.xml' => 3 }.each do |hpxml_name, num_holiday_days|
      args_hash = {}
      args_hash['hpxml_path'] = @tmp_hpxml_path
      hpxml, _hpxml_bldg = _create_hpxml(hpxml_name)
      hpxml.header.unavailable_periods.add(column_name: 'Vacancy',
                                           begin_month: 12,
                                           begin_day: 1,
                                           end_month: 1,
                                           end_day: 31,
                                           natvent_availability: HPXML::ScheduleUnavailable)
      XMLHelper.write_file(hpxml.to_doc, @tmp_hpxml_path)
      model, hpxml, hpxml_bldg = _test_measure(args_hash)

      if not hpxml_bldg.header.schedules_filepaths.empty?
        schedules_file = SchedulesFile.new(runner: nil,
                                           schedules_paths: hpxml_bldg.header.schedules_filepaths,
                                           year: model.yearDescription.get.assumedYear,
                                           unavailable_periods: hpxml.header.unavailable_periods,
                                           output_path: nil)
      end

      # Check exterior holiday lighting (1.1 kWh/day for the holiday days outside the vacancy)
      assert_in_delta(1.1 * num_holiday_days, get_kwh_per_year(model, Constants::ObjectTypeLightingExteriorHoliday, schedules_file), 0.1)
    end
  end

  def test_lighting_kwh_per_year
    args_hash = {}
    args_hash['hpxml_path'] = File.absolute_path(File.join(@sample_files_path, 'base-lighting-kwh-per-year.xml'))
    model, _hpxml, hpxml_bldg = _test_measure(args_hash)

    # Check lighting
    int_kwh_yr = hpxml_bldg.lighting_groups.find { |lg| lg.location == HPXML::LocationInterior }.kwh_per_year
    int_kwh_yr *= hpxml_bldg.lighting.interior_usage_multiplier unless hpxml_bldg.lighting.interior_usage_multiplier.nil?
    assert_in_delta(int_kwh_yr, get_kwh_per_year(model, Constants::ObjectTypeLightingInterior).round, 1.0)

    ext_kwh_yr = hpxml_bldg.lighting_groups.find { |lg| lg.location == HPXML::LocationExterior }.kwh_per_year
    ext_kwh_yr *= hpxml_bldg.lighting.exterior_usage_multiplier unless hpxml_bldg.lighting.exterior_usage_multiplier.nil?
    assert_in_delta(ext_kwh_yr, get_kwh_per_year(model, Constants::ObjectTypeLightingExterior), 1.0)
  end

  def test_lighting_none
    args_hash = {}
    args_hash['hpxml_path'] = File.absolute_path(File.join(@sample_files_path, 'base-lighting-none.xml'))
    model, _hpxml, _hpxml_bldg = _test_measure(args_hash)

    # Check lighting
    assert_equal(0.0, get_kwh_per_year(model, Constants::ObjectTypeLightingInterior))
    assert_equal(0.0, get_kwh_per_year(model, Constants::ObjectTypeLightingGarage))
    assert_equal(0.0, get_kwh_per_year(model, Constants::ObjectTypeLightingExterior))
  end

  def test_ceiling_fan
    # Efficiency
    args_hash = {}
    args_hash['hpxml_path'] = File.absolute_path(File.join(@sample_files_path, 'base-lighting-ceiling-fans.xml'))
    model, _hpxml, _hpxml_bldg = _test_measure(args_hash)

    assert_in_delta(154, get_kwh_per_year(model, Constants::ObjectTypeCeilingFan), 1.0)

    # Schedule file w/o ceiling_fan column
    args_hash = {}
    args_hash['hpxml_path'] = File.absolute_path(File.join(@sample_files_path, 'base-lighting-ceiling-fans-detailed-schedules.xml'))
    model, _hpxml, _hpxml_bldg = _test_measure(args_hash)

    assert_in_delta(154, get_kwh_per_year(model, Constants::ObjectTypeCeilingFan), 1.0)

    # Label energy use
    args_hash = {}
    args_hash['hpxml_path'] = File.absolute_path(File.join(@sample_files_path, 'base-lighting-ceiling-fans-label-energy-use.xml'))
    model, _hpxml, _hpxml_bldg = _test_measure(args_hash)

    assert_in_delta(200, get_kwh_per_year(model, Constants::ObjectTypeCeilingFan), 1.0)
  end

  def test_operational_0_occupants
    args_hash = {}
    args_hash['hpxml_path'] = @tmp_hpxml_path
    hpxml, hpxml_bldg = _create_hpxml('base-residents-0.xml')
    hpxml_bldg.ceiling_fans.add(id: "CeilingFan#{hpxml_bldg.ceiling_fans.size + 1}")
    hpxml_bldg.lighting.holiday_exists = true
    XMLHelper.write_file(hpxml.to_doc, @tmp_hpxml_path)
    model, _hpxml, _hpxml_bldg = _test_measure(args_hash)

    # Check lighting
    assert_equal(0.0, get_kwh_per_year(model, Constants::ObjectTypeLightingInterior))
    assert_equal(0.0, get_kwh_per_year(model, Constants::ObjectTypeLightingGarage))
    assert_equal(0.0, get_kwh_per_year(model, Constants::ObjectTypeLightingExterior))
    assert_equal(0.0, get_kwh_per_year(model, Constants::ObjectTypeLightingExteriorHoliday))

    # Check ceiling fan
    assert_equal(0.0, get_kwh_per_year(model, Constants::ObjectTypeCeilingFan))
  end

  def test_operational_0_occupants_kwh_per_year
    # Test that any provided kWh/yr values are not overridden
    args_hash = {}
    args_hash['hpxml_path'] = @tmp_hpxml_path
    hpxml, hpxml_bldg = _create_hpxml('base-enclosure-garage.xml')
    hpxml_bldg.building_occupancy.number_of_residents = 0
    hpxml_bldg.lighting_groups.clear
    [HPXML::LocationInterior, HPXML::LocationExterior, HPXML::LocationGarage].each do |location|
      hpxml_bldg.lighting_groups.add(id: "LightingGroup#{hpxml_bldg.lighting_groups.size + 1}",
                                     location: location,
                                     kwh_per_year: 100)
    end
    hpxml_bldg.lighting.holiday_exists = true
    hpxml_bldg.lighting.holiday_kwh_per_day = 1.1
    XMLHelper.write_file(hpxml.to_doc, @tmp_hpxml_path)
    model, _hpxml, _hpxml_bldg = _test_measure(args_hash)

    # Check lighting
    assert_in_delta(100, get_kwh_per_year(model, Constants::ObjectTypeLightingInterior), 1.0)
    assert_in_delta(100, get_kwh_per_year(model, Constants::ObjectTypeLightingExterior), 1.0)
    assert_in_delta(100, get_kwh_per_year(model, Constants::ObjectTypeLightingGarage), 1.0)
    assert_in_delta(1.1 * 44, get_kwh_per_year(model, Constants::ObjectTypeLightingExteriorHoliday), 1.0) # 1.1 kWh/day for Nov 24 - Jan 6
  end

  def _test_measure(args_hash)
    # create an instance of the measure
    measure = HPXMLToOpenStudio.new

    runner = OpenStudio::Measure::OSRunner.new(OpenStudio::WorkflowJSON.new)
    model = OpenStudio::Model::Model.new

    # get arguments
    args_hash['output_dir'] = File.dirname(__FILE__)
    arguments = measure.arguments(model)
    argument_map = OpenStudio::Measure.convertOSArgumentVectorToMap(arguments)

    # populate argument with specified hash value if specified
    arguments.each do |arg|
      temp_arg_var = arg.clone
      if args_hash.has_key?(arg.name)
        assert(temp_arg_var.setValue(args_hash[arg.name]))
      end
      argument_map[arg.name] = temp_arg_var
    end

    # run the measure
    measure.run(model, runner, argument_map)
    result = runner.result

    # show the output
    result.showOutput() unless result.value.valueName == 'Success'

    # assert that it ran correctly
    assert_equal('Success', result.value.valueName)

    hpxml_defaults_path = File.join(File.dirname(__FILE__), 'in.xml')
    hpxml = HPXML.new(hpxml_path: hpxml_defaults_path, schema_validator: @schema_validator, schematron_validator: @schematron_validator)
    if not hpxml.errors.empty?
      puts 'ERRORS:'
      hpxml.errors.each do |error|
        puts error
      end
      flunk "Validation error(s) in #{hpxml_defaults_path}."
    end

    File.delete(hpxml_defaults_path)

    return model, hpxml, hpxml.buildings[0]
  end

  def _create_hpxml(hpxml_name)
    hpxml = HPXML.new(hpxml_path: File.join(@sample_files_path, hpxml_name))
    return hpxml, hpxml.buildings[0]
  end
end
