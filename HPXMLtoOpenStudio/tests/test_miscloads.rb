# frozen_string_literal: true

require_relative '../resources/minitest_helper'
require 'openstudio'
require 'fileutils'
require_relative '../measure.rb'
require_relative '../resources/util.rb'
require_relative 'util.rb'

class HPXMLtoOpenStudioMiscLoadsTest < Minitest::Test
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

  def get_kwh_therm_per_year(model, name, schedules_file = nil)
    sch_file_col_name_map = {
      Constants::ObjectTypeMiscPlugLoads => :PlugLoadsOther,
      Constants::ObjectTypeMiscTelevision => :PlugLoadsTV,
      Constants::ObjectTypeMiscElectricVehicleCharging => :PlugLoadsVehicle,
      Constants::ObjectTypeMiscWellPump => :PlugLoadsWellPump,
      Constants::ObjectTypeMiscPoolPump => :PoolPump,
      Constants::ObjectTypeMiscPoolHeater => :PoolHeater,
      Constants::ObjectTypeMiscPermanentSpaPump => :PermanentSpaPump,
      Constants::ObjectTypeMiscPermanentSpaHeater => :PermanentSpaHeater,
      Constants::ObjectTypeMiscGrill => :FuelLoadsGrill,
      Constants::ObjectTypeMiscLighting => :FuelLoadsLighting,
      Constants::ObjectTypeMiscFireplace => :FuelLoadsFireplace,
    }

    kwh_yr = 0.0
    therm_yr = 0.0
    model.getElectricEquipments.each do |ee|
      next unless ee.name.to_s.include?(name)

      if ee.schedule.get.to_ScheduleFile.is_initialized
        hrs = schedules_file.annual_equivalent_full_load_hrs(col_name: SchedulesFile::Columns[sch_file_col_name_map[name]].name)
      else
        hrs = Schedule.annual_equivalent_full_load_hrs(model.yearDescription.get.assumedYear, ee.schedule.get)
      end
      kwh_yr += UnitConversions.convert(hrs * ee.designLevel.get * ee.multiplier * ee.space.get.multiplier, 'Wh', 'kWh')
    end
    model.getGasEquipments.each do |ge|
      next unless ge.name.to_s.include?(name)

      if ge.schedule.get.to_ScheduleFile.is_initialized
        hrs = schedules_file.annual_equivalent_full_load_hrs(col_name: SchedulesFile::Columns[sch_file_col_name_map[name]].name)
      else
        hrs = Schedule.annual_equivalent_full_load_hrs(model.yearDescription.get.assumedYear, ge.schedule.get)
      end
      therm_yr += UnitConversions.convert(hrs * ge.definition.to_GasEquipmentDefinition.get.designLevel.get * ge.multiplier * ge.space.get.multiplier, 'Wh', 'therm')
    end
    model.getOtherEquipments.each do |oe|
      next unless oe.name.to_s.include?(name)

      if oe.schedule.get.to_ScheduleFile.is_initialized
        hrs = schedules_file.annual_equivalent_full_load_hrs(col_name: SchedulesFile::Columns[sch_file_col_name_map[name]].name)
      else
        hrs = Schedule.annual_equivalent_full_load_hrs(model.yearDescription.get.assumedYear, oe.schedule.get)
      end
      therm_yr += UnitConversions.convert(hrs * oe.definition.to_OtherEquipmentDefinition.get.designLevel.get * oe.multiplier * oe.space.get.multiplier, 'Wh', 'therm')
    end
    return kwh_yr, therm_yr
  end

  def test_misc_loads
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

      # Check misc plug loads
      kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscPlugLoads, schedules_file)
      assert_in_delta(2457, kwh_yr, 1.0)
      assert_equal(0, therm_yr)

      # Check television
      kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscTelevision, schedules_file)
      assert_in_delta(620, kwh_yr, 1.0)
      assert_equal(0, therm_yr)

      # Check others
      objects = [Constants::ObjectTypeMiscElectricVehicleCharging,
                 Constants::ObjectTypeMiscWellPump,
                 Constants::ObjectTypeMiscPoolPump,
                 Constants::ObjectTypeMiscPoolHeater,
                 Constants::ObjectTypeMiscPermanentSpaPump,
                 Constants::ObjectTypeMiscPermanentSpaHeater,
                 Constants::ObjectTypeMiscGrill,
                 Constants::ObjectTypeMiscLighting,
                 Constants::ObjectTypeMiscFireplace]
      objects.each do |object_name|
        kwh_yr, therm_yr = get_kwh_therm_per_year(model, object_name, schedules_file)
        assert_equal(0, kwh_yr)
        assert_equal(0, therm_yr)
      end
    end
  end

  def test_monthly_multipliers
    # Monthly multipliers that don't average to 1 scale the annual energy use
    args_hash = {}
    args_hash['hpxml_path'] = @tmp_hpxml_path
    hpxml, hpxml_bldg = _create_hpxml('base.xml')
    hpxml_bldg.plug_loads.each do |plug_load|
      plug_load.monthly_multipliers = ([0.5] * 12).join(', ')
    end
    XMLHelper.write_file(hpxml.to_doc, @tmp_hpxml_path)
    model, _hpxml, _hpxml_bldg = _test_measure(args_hash)

    kwh_yr, _therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscPlugLoads)
    assert_in_delta(2457 * 0.5, kwh_yr, 1.0)
    kwh_yr, _therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscTelevision)
    assert_in_delta(620 * 0.5, kwh_yr, 1.0)
  end

  def test_daily_multipliers
    args_hash = {}
    args_hash['hpxml_path'] = @tmp_hpxml_path
    year = 2007 # Starts on a Monday

    # Daily multipliers that average to 1 only affect the timing of energy use
    hpxml, hpxml_bldg = _create_hpxml('base.xml')
    hpxml_bldg.plug_loads.each do |plug_load|
      plug_load.daily_multipliers = '0.5, 1, 1, 1, 1, 1, 1.5'
    end
    XMLHelper.write_file(hpxml.to_doc, @tmp_hpxml_path)
    model, _hpxml, _hpxml_bldg = _test_measure(args_hash)

    kwh_yr, _therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscPlugLoads)
    assert_in_delta(2457, kwh_yr, 2.0)
    sch = model.getElectricEquipments.find { |ee| ee.name.to_s.include?(Constants::ObjectTypeMiscPlugLoads) }.schedule.get.to_ScheduleRuleset.get
    day_schs = sch.getDaySchedules(OpenStudio::Date.new(OpenStudio::MonthOfYear.new(1), 7, year), OpenStudio::Date.new(OpenStudio::MonthOfYear.new(1), 13, year)).to_a # Sun-Sat
    daily_sums = day_schs.map { |day_sch| (1..24).map { |h| day_sch.getValue(OpenStudio::Time.new(0, h, 0, 0)) }.sum }
    assert_in_delta(0.5, daily_sums[0] / daily_sums[1], 0.001) # Sunday
    assert_in_delta(1.0, daily_sums[5] / daily_sums[1], 0.001) # Friday
    assert_in_delta(1.5, daily_sums[6] / daily_sums[1], 0.001) # Saturday

    # Daily multipliers that don't average to 1 scale the annual energy use
    hpxml_bldg.plug_loads.each do |plug_load|
      plug_load.daily_multipliers = '0, 1, 1, 1, 1, 1, 0'
    end
    XMLHelper.write_file(hpxml.to_doc, @tmp_hpxml_path)
    model, _hpxml, _hpxml_bldg = _test_measure(args_hash)

    num_weekdays = (1..365).count { |d| (1..5).include? OpenStudio::Date::fromDayOfYear(d, year).dayOfWeek.value }
    kwh_yr, _therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscPlugLoads)
    assert_in_delta(2457 * num_weekdays / 365.0, kwh_yr, 2.0)
    kwh_yr, _therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscTelevision)
    assert_in_delta(620 * num_weekdays / 365.0, kwh_yr, 1.0)
  end

  def test_large_uncommon_loads
    args_hash = {}
    args_hash['hpxml_path'] = File.absolute_path(File.join(@sample_files_path, 'base-misc-loads-large-uncommon.xml'))
    model, _hpxml, _hpxml_bldg = _test_measure(args_hash)

    # Check misc plug loads
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscPlugLoads)
    assert_in_delta(2457, kwh_yr, 1.0)
    assert_equal(0, therm_yr)

    # Check television
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscTelevision)
    assert_in_delta(620, kwh_yr, 1.0)
    assert_equal(0, therm_yr)

    # Check vehicle
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscElectricVehicleCharging)
    assert_in_delta(1500, kwh_yr, 1.0)
    assert_equal(0, therm_yr)

    # Check well pump
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscWellPump)
    assert_in_delta(475, kwh_yr, 1.0)
    assert_equal(0, therm_yr)

    # Check pool pump
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscPoolPump)
    assert_in_delta(2698, kwh_yr, 1.0)
    assert_equal(0, therm_yr)

    # Check pool heater
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscPoolHeater)
    assert_equal(0, kwh_yr)
    assert_in_delta(500, therm_yr, 1.0)

    # Check permanent spa pump
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscPermanentSpaPump)
    assert_in_delta(1000, kwh_yr, 1.0)
    assert_equal(0, therm_yr)

    # Check permanent spa heater
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscPermanentSpaHeater)
    assert_in_delta(1300, kwh_yr, 1.0)
    assert_equal(0, therm_yr)

    # Check grill
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscGrill)
    assert_equal(0, kwh_yr)
    assert_in_delta(25, therm_yr, 1.0)

    # Check lighting
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscLighting)
    assert_equal(0, kwh_yr)
    assert_in_delta(28, therm_yr, 1.0)

    # Check fireplace
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscFireplace)
    assert_equal(0, kwh_yr)
    assert_in_delta(55, therm_yr, 1.0)
  end

  def test_large_uncommon_loads2
    args_hash = {}
    args_hash['hpxml_path'] = File.absolute_path(File.join(@sample_files_path, 'base-misc-loads-large-uncommon2.xml'))
    model, _hpxml, _hpxml_bldg = _test_measure(args_hash)

    # Check misc plug loads
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscPlugLoads)
    assert_in_delta(2457, kwh_yr, 1.0)
    assert_equal(0, therm_yr)

    # Check television
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscTelevision)
    assert_in_delta(620, kwh_yr, 1.0)
    assert_equal(0, therm_yr)

    # Check vehicle
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscElectricVehicleCharging)
    assert_in_delta(1500, kwh_yr, 1.0)
    assert_equal(0, therm_yr)

    # Check well pump
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscWellPump)
    assert_in_delta(475, kwh_yr, 1.0)
    assert_equal(0, therm_yr)

    # Check pool pump
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscPoolPump)
    assert_in_delta(2698, kwh_yr, 1.0)
    assert_equal(0, therm_yr)

    # Check pool heater
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscPoolHeater)
    assert_equal(0, kwh_yr)
    assert_equal(0, therm_yr)

    # Check permanent spa pump
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscPermanentSpaPump)
    assert_in_delta(1000, kwh_yr, 1.0)
    assert_equal(0, therm_yr)

    # Check permanent spa heater
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscPermanentSpaHeater)
    assert_in_delta(260, kwh_yr, 1.0)
    assert_equal(0, therm_yr)

    # Check grill
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscGrill)
    assert_equal(0, kwh_yr)
    assert_in_delta(25, therm_yr, 1.0)

    # Check lighting
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscLighting)
    assert_equal(0, kwh_yr)
    assert_in_delta(28, therm_yr, 1.0)

    # Check fireplace
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscFireplace)
    assert_equal(0, kwh_yr)
    assert_in_delta(55, therm_yr, 1.0)
  end

  def test_operational_0_occupants
    args_hash = {}
    args_hash['hpxml_path'] = @tmp_hpxml_path
    hpxml, hpxml_bldg = _create_hpxml('base-residents-0.xml')
    [HPXML::PlugLoadTypeElectricVehicleCharging,
     HPXML::PlugLoadTypeWellPump].each do |plug_load_type|
      hpxml_bldg.plug_loads.add(id: "PlugLoad#{hpxml_bldg.plug_loads.size + 1}",
                                plug_load_type: plug_load_type)
    end
    [HPXML::FuelLoadTypeFireplace,
     HPXML::FuelLoadTypeGrill,
     HPXML::FuelLoadTypeLighting].each do |fuel_load_type|
      hpxml_bldg.fuel_loads.add(id: "FuelLoad#{hpxml_bldg.fuel_loads.size + 1}",
                                fuel_type: HPXML::FuelTypeNaturalGas,
                                fuel_load_type: fuel_load_type)
    end
    hpxml_bldg.pools.add(id: "Pool#{hpxml_bldg.pools.size + 1}",
                         type: HPXML::TypeUnknown,
                         pump_type: HPXML::TypeUnknown,
                         heater_type: HPXML::HeaterTypeGas)
    hpxml_bldg.permanent_spas.add(id: "PermanentSpa#{hpxml_bldg.permanent_spas.size + 1}",
                                  type: HPXML::TypeUnknown,
                                  pump_type: HPXML::TypeUnknown,
                                  heater_type: HPXML::HeaterTypeElectricResistance)

    XMLHelper.write_file(hpxml.to_doc, @tmp_hpxml_path)
    model, _hpxml, _hpxml_bldg = _test_measure(args_hash)

    # Check misc plug loads
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscPlugLoads)
    assert_equal(0, kwh_yr)
    assert_equal(0, therm_yr)

    # Check television
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscTelevision)
    assert_equal(0, kwh_yr)
    assert_equal(0, therm_yr)

    # Check vehicle
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscElectricVehicleCharging)
    assert_equal(0, kwh_yr)
    assert_equal(0, therm_yr)

    # Check well pump
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscWellPump)
    assert_equal(0, kwh_yr)
    assert_equal(0, therm_yr)

    # Check pool pump
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscPoolPump)
    assert_equal(0, kwh_yr)
    assert_equal(0, therm_yr)

    # Check pool heater
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscPoolHeater)
    assert_equal(0, kwh_yr)
    assert_equal(0, therm_yr)

    # Check permanent spa pump
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscPermanentSpaPump)
    assert_equal(0, kwh_yr)
    assert_equal(0, therm_yr)

    # Check permanent spa heater
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscPermanentSpaHeater)
    assert_equal(0, kwh_yr)
    assert_equal(0, therm_yr)

    # Check grill
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscGrill)
    assert_equal(0, kwh_yr)
    assert_equal(0, therm_yr)

    # Check lighting
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscLighting)
    assert_equal(0, kwh_yr)
    assert_equal(0, therm_yr)

    # Check fireplace
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscFireplace)
    assert_equal(0, kwh_yr)
    assert_equal(0, therm_yr)
  end

  def test_operational_0_occupants_kwh_or_therm_per_year
    # Test that any provided kWh/yr or therm/yr values are not overridden
    args_hash = {}
    args_hash['hpxml_path'] = @tmp_hpxml_path
    hpxml, hpxml_bldg = _create_hpxml('base-residents-0.xml')
    [HPXML::PlugLoadTypeElectricVehicleCharging,
     HPXML::PlugLoadTypeWellPump].each do |plug_load_type|
      hpxml_bldg.plug_loads.add(id: "PlugLoad#{hpxml_bldg.plug_loads.size + 1}",
                                plug_load_type: plug_load_type)
    end
    hpxml_bldg.plug_loads.each do |plug_load|
      plug_load.kwh_per_year = 100
    end
    [HPXML::FuelLoadTypeFireplace,
     HPXML::FuelLoadTypeGrill,
     HPXML::FuelLoadTypeLighting].each do |fuel_load_type|
      hpxml_bldg.fuel_loads.add(id: "FuelLoad#{hpxml_bldg.fuel_loads.size + 1}",
                                fuel_type: HPXML::FuelTypeNaturalGas,
                                fuel_load_type: fuel_load_type)
    end
    hpxml_bldg.fuel_loads.each do |fuel_load|
      fuel_load.therm_per_year = 100
    end
    hpxml_bldg.pools.add(id: "Pool#{hpxml_bldg.pools.size + 1}",
                         type: HPXML::TypeUnknown,
                         pump_type: HPXML::TypeUnknown,
                         heater_type: HPXML::HeaterTypeGas,
                         pump_kwh_per_year: 100,
                         heater_load_units: HPXML::UnitsThermPerYear,
                         heater_load_value: 100)
    hpxml_bldg.permanent_spas.add(id: "PermanentSpa#{hpxml_bldg.permanent_spas.size + 1}",
                                  type: HPXML::TypeUnknown,
                                  pump_type: HPXML::TypeUnknown,
                                  heater_type: HPXML::HeaterTypeElectricResistance,
                                  pump_kwh_per_year: 100,
                                  heater_load_units: HPXML::UnitsKwhPerYear,
                                  heater_load_value: 100)

    XMLHelper.write_file(hpxml.to_doc, @tmp_hpxml_path)
    model, _hpxml, _hpxml_bldg = _test_measure(args_hash)

    # Check misc plug loads
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscPlugLoads)
    assert_in_delta(100, kwh_yr, 1.0)
    assert_equal(0, therm_yr)

    # Check television
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscTelevision)
    assert_in_delta(100, kwh_yr, 1.0)
    assert_equal(0, therm_yr)

    # Check vehicle
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscElectricVehicleCharging)
    assert_in_delta(100, kwh_yr, 1.0)
    assert_equal(0, therm_yr)

    # Check well pump
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscWellPump)
    assert_in_delta(100, kwh_yr, 1.0)
    assert_equal(0, therm_yr)

    # Check pool pump
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscPoolPump)
    assert_in_delta(100, kwh_yr, 1.0)
    assert_equal(0, therm_yr)

    # Check pool heater
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscPoolHeater)
    assert_equal(0, kwh_yr)
    assert_in_delta(100, therm_yr, 1.0)

    # Check permanent spa pump
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscPermanentSpaPump)
    assert_in_delta(100, kwh_yr, 1.0)
    assert_equal(0, therm_yr)

    # Check permanent spa heater
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscPermanentSpaHeater)
    assert_in_delta(100, kwh_yr, 1.0)
    assert_equal(0, therm_yr)

    # Check grill
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscGrill)
    assert_equal(0, kwh_yr)
    assert_in_delta(100, therm_yr, 1.0)

    # Check lighting
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscLighting)
    assert_equal(0, kwh_yr)
    assert_in_delta(100, therm_yr, 1.0)

    # Check fireplace
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscFireplace)
    assert_equal(0, kwh_yr)
    assert_in_delta(100, therm_yr, 1.0)
  end

  def test_operational_5point5_occupants
    args_hash = {}
    args_hash['hpxml_path'] = File.absolute_path(File.join(@sample_files_path, 'base-residents-5-5.xml'))
    model, _hpxml, _hpxml_bldg = _test_measure(args_hash)

    # Check misc plug loads
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscPlugLoads)
    assert_in_delta(3008, kwh_yr, 1.0)
    assert_equal(0, therm_yr)

    # Check television
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscTelevision)
    assert_in_delta(1003, kwh_yr, 1.0)
    assert_equal(0, therm_yr)

    # Check vehicle
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscElectricVehicleCharging)
    assert_equal(0, kwh_yr)
    assert_equal(0, therm_yr)

    # Check well pump
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscWellPump)
    assert_equal(0, kwh_yr)
    assert_equal(0, therm_yr)

    # Check pool pump
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscPoolPump)
    assert_equal(0, kwh_yr)
    assert_equal(0, therm_yr)

    # Check pool heater
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscPoolHeater)
    assert_equal(0, kwh_yr)
    assert_equal(0, therm_yr)

    # Check permanent spa pump
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscPermanentSpaPump)
    assert_equal(0, kwh_yr)
    assert_equal(0, therm_yr)

    # Check permanent spa heater
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscPermanentSpaHeater)
    assert_equal(0, kwh_yr)
    assert_equal(0, therm_yr)

    # Check grill
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscGrill)
    assert_equal(0, kwh_yr)
    assert_equal(0, therm_yr)

    # Check lighting
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscLighting)
    assert_equal(0, kwh_yr)
    assert_equal(0, therm_yr)

    # Check fireplace
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscFireplace)
    assert_equal(0, kwh_yr)
    assert_equal(0, therm_yr)
  end

  def test_operational_large_uncommon_loads
    args_hash = {}
    args_hash['hpxml_path'] = File.absolute_path(File.join(@sample_files_path, 'base-residents-1-misc-loads-large-uncommon.xml'))
    model, _hpxml, _hpxml_bldg = _test_measure(args_hash)

    # Check misc plug loads
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscPlugLoads)
    assert_in_delta(1920, kwh_yr, 1.0)
    assert_equal(0, therm_yr)

    # Check television
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscTelevision)
    assert_in_delta(588, kwh_yr, 1.0)
    assert_equal(0, therm_yr)

    # Check vehicle
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscElectricVehicleCharging)
    assert_in_delta(2389, kwh_yr, 1.0)
    assert_equal(0, therm_yr)

    # Check well pump
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscWellPump)
    assert_in_delta(337, kwh_yr, 1.0)
    assert_equal(0, therm_yr)

    # Check pool pump
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscPoolPump)
    assert_in_delta(1907, kwh_yr, 1.0)
    assert_equal(0, therm_yr)

    # Check pool heater
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscPoolHeater)
    assert_equal(0, kwh_yr)
    assert_in_delta(181, therm_yr, 1.0)

    # Check permanent spa pump
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscPermanentSpaPump)
    assert_in_delta(850, kwh_yr, 1.0)
    assert_equal(0, therm_yr)

    # Check permanent spa heater
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscPermanentSpaHeater)
    assert_in_delta(861, kwh_yr, 1.0)
    assert_equal(0, therm_yr)

    # Check grill
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscGrill)
    assert_equal(0, kwh_yr)
    assert_in_delta(25, therm_yr, 1.0)

    # Check lighting
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscLighting)
    assert_equal(0, kwh_yr)
    assert_in_delta(15, therm_yr, 1.0)

    # Check fireplace
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscFireplace)
    assert_equal(0, kwh_yr)
    assert_in_delta(51, therm_yr, 1.0)
  end

  def test_operational_large_uncommon_loads2
    args_hash = {}
    args_hash['hpxml_path'] = File.absolute_path(File.join(@sample_files_path, 'base-residents-1-misc-loads-large-uncommon2.xml'))
    model, _hpxml, _hpxml_bldg = _test_measure(args_hash)

    # Check misc plug loads
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscPlugLoads)
    assert_in_delta(1920, kwh_yr, 1.0)
    assert_equal(0, therm_yr)

    # Check television
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscTelevision)
    assert_in_delta(588, kwh_yr, 1.0)
    assert_equal(0, therm_yr)

    # Check vehicle
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscElectricVehicleCharging)
    assert_in_delta(2389, kwh_yr, 1.0)
    assert_equal(0, therm_yr)

    # Check well pump
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscWellPump)
    assert_in_delta(337, kwh_yr, 1.0)
    assert_equal(0, therm_yr)

    # Check pool pump
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscPoolPump)
    assert_in_delta(1907, kwh_yr, 1.0)
    assert_equal(0, therm_yr)

    # Check pool heater
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscPoolHeater)
    assert_equal(0, kwh_yr)
    assert_equal(0, therm_yr)

    # Check permanent spa pump
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscPermanentSpaPump)
    assert_in_delta(850, kwh_yr, 1.0)
    assert_equal(0, therm_yr)

    # Check permanent spa heater
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscPermanentSpaHeater)
    assert_in_delta(172, kwh_yr, 1.0)
    assert_equal(0, therm_yr)

    # Check grill
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscGrill)
    assert_equal(0, kwh_yr)
    assert_in_delta(25, therm_yr, 1.0)

    # Check lighting
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscLighting)
    assert_equal(0, kwh_yr)
    assert_in_delta(15, therm_yr, 1.0)

    # Check fireplace
    kwh_yr, therm_yr = get_kwh_therm_per_year(model, Constants::ObjectTypeMiscFireplace)
    assert_equal(0, kwh_yr)
    assert_in_delta(51, therm_yr, 1.0)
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
