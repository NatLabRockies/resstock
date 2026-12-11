# frozen_string_literal: true

require 'minitest/autorun'
require_relative '../../../resources/hpxml-measures/HPXMLtoOpenStudio/resources/hpxml'
require_relative '../resources/electrical_panel'

class ElectricalPanelSamplerTest < Minitest::Test
  Runner = Struct.new(:errors) do
    def registerError(message)
      errors << message
    end
  end

  def setup
    @runner = Runner.new([])
    @args = { building_id: 123, geometry_unit_cfa_bin: '1000-1499', vintage: '1980s' }
  end

  def building(type)
    hpxml = HPXML.new
    hpxml.buildings.add
    bldg = hpxml.buildings[0]
    bldg.building_construction.residential_facility_type = type
    bldg.building_construction.number_of_units_in_building = 4
    return bldg
  end

  def sampler(bldg)
    return ElectricalPanelSampler.new(@runner, bldg, @args)
  end

  def expected_sample(table, keys, random)
    row = table.find { |entry| entry[0, keys.size] == keys }
    refute_nil row
    draw = random.rand
    cumulative = 0.0
    index = row.drop(keys.size).index do |probability|
      cumulative += Float(probability)
      draw <= cumulative
    end
    refute_nil index
    return table[0][keys.size + index].sub(/^Option=/, '')
  end

  def test_multifamily_sampling_and_in_unit_loads
    bldg = building(HPXML::ResidentialTypeApartment)
    bldg.heating_systems.add(primary_system: true, is_shared_system: true, heating_system_fuel: HPXML::FuelTypeElectricity, fraction_heat_load_served: 1.0)
    bldg.water_heating_systems.add(is_shared_system: true, fuel_type: HPXML::FuelTypeElectricity)
    bldg.cooling_systems.add(primary_system: true, cooling_system_type: HPXML::HVACTypeRoomAirConditioner, cooling_system_fuel: HPXML::FuelTypeElectricity, fraction_cool_load_served: 1.0)
    bldg.clothes_dryers.add(fuel_type: HPXML::FuelTypeElectricity)
    bldg.cooking_ranges.add(fuel_type: HPXML::FuelTypeNaturalGas)
    bldg.pv_systems.add
    bldg.ev_chargers.add
    panel_sampler = sampler(bldg)
    assert_equal 2, panel_sampler.get_new_model_major_elec_load_count

    random = Random.new(123)
    capacity = expected_sample(panel_sampler.read_rated_capacity_probs, ['1000-1499', '1980s', '2'], random)
    bin, value = panel_sampler.assign_rated_capacity
    assert_equal capacity, bin
    assert_equal panel_sampler.convert_capacity_bin_to_value(capacity), value
    headroom = expected_sample(panel_sampler.read_breaker_space_headroom_probs, ['1000-1499', '1980s', '2', capacity], random)
    assert_equal Integer(headroom), panel_sampler.assign_breaker_space_headroom(bin)
    assert_empty @runner.errors
  end

  def test_manufactured_home_sampling_with_absent_dryer_and_cooling_only_heat_pump
    bldg = building(HPXML::ResidentialTypeManufactured)
    bldg.heating_systems.add(primary_system: true, heating_system_fuel: HPXML::FuelTypeNaturalGas, fraction_heat_load_served: 1.0)
    bldg.heat_pumps.add(primary_cooling_system: true, heat_pump_fuel: HPXML::FuelTypeElectricity, fraction_heat_load_served: 0.0, fraction_cool_load_served: 1.0)
    bldg.water_heating_systems.add(fuel_type: HPXML::FuelTypeElectricity)
    bldg.cooking_ranges.add(fuel_type: HPXML::FuelTypeElectricity)
    panel_sampler = sampler(bldg)
    assert_equal 3, panel_sampler.get_new_model_major_elec_load_count
    assert_equal 50, panel_sampler.convert_capacity_bin_to_value('<100')

    random = Random.new(123)
    keys = ['1000-1499', '1980s', 'non-electricity', 'electricity', 'electricity', 'none']
    capacity = expected_sample(panel_sampler.read_rated_capacity_probs, keys, random)
    bin, = panel_sampler.assign_rated_capacity
    assert_equal capacity, bin
    headroom = expected_sample(panel_sampler.read_breaker_space_headroom_probs, ['1000-1499', '1980s', '3', capacity], random)
    assert_equal Integer(headroom), panel_sampler.assign_breaker_space_headroom(bin)
    assert_empty @runner.errors
  end

  def test_new_capacity_labels_and_breaker_tail
    panel_sampler = sampler(building(HPXML::ResidentialTypeApartment))
    expected = {
      HPXML::ResidentialTypeApartment => { '<60' => 40, '60' => 60, '70-90' => 70, '100' => 100, '110-125' => 125, '150+' => 200 },
      HPXML::ResidentialTypeManufactured => { '<100' => 50, '100' => 100, '101-199' => 125, '200+' => 200 }
    }
    expected.each do |type, capacities|
      [HPXML::FuelTypeElectricity, HPXML::FuelTypeNaturalGas].each do |fuel|
        bldg = building(type)
        bldg.heating_systems.add(primary_system: true, heating_system_fuel: fuel)
        ['1000-1499', '4000+'].each do |cfa_bin|
          @args[:geometry_unit_cfa_bin] = cfa_bin
          capacities.each do |bin, value|
            assert_equal value, sampler(bldg).convert_capacity_bin_to_value(bin)
          end
        end
      end
    end
    headers = (0..31).map { |i| "Option=#{i}" }
    probabilities = Array.new(31, '0') + ['1']
    table = [['cfa', 'vintage', 'load', 'capacity'] + headers,
             ['1000-1499', '1980s', '0', '150+'] + probabilities]
    assert_equal 31, panel_sampler.sample_breaker_space_headroom(table, '150+')
  end

  def test_single_family_capacity_conversion_is_unchanged
    [HPXML::ResidentialTypeSFD, HPXML::ResidentialTypeSFA].each do |type|
      [HPXML::FuelTypeElectricity, HPXML::FuelTypeNaturalGas].each do |fuel|
        bldg = building(type)
        bldg.heating_systems.add(primary_system: true, heating_system_fuel: fuel)
        { '1000-1499' => 250, '3000-3999' => 300, '4000+' => 400 }.each do |cfa_bin, large_capacity|
          @args[:geometry_unit_cfa_bin] = cfa_bin
          expected = { '<100' => (fuel == HPXML::FuelTypeElectricity ? 90 : 60), '100' => 100,
                       '101-124' => 120, '125' => 125, '126-199' => 150, '200' => 200, '201+' => large_capacity }
          expected.each do |bin, value|
            assert_equal value, sampler(bldg).convert_capacity_bin_to_value(bin)
          end
        end
      end
    end
  end

  def test_new_tables_have_complete_keys_and_matching_capacity_labels
    [HPXML::ResidentialTypeApartment, HPXML::ResidentialTypeManufactured].each do |type|
      panel_sampler = sampler(building(type))
      capacity = panel_sampler.read_rated_capacity_probs
      breaker = panel_sampler.read_breaker_space_headroom_probs
      capacity_key_count = capacity[0].count { |header| header.start_with?('Dependency=') }
      capacity_labels = capacity[0].drop(capacity_key_count).map { |header| header.delete_prefix('Option=') }
      assert_equal capacity_labels.sort, breaker.drop(1).map { |row| row[3] }.uniq.sort

      [[capacity, capacity_key_count], [breaker, 4]].each do |table, key_count|
        rows = table.drop(1)
        keys = rows.map { |row| row.take(key_count) }
        assert_equal keys.size, keys.uniq.size
        assert_equal keys.size, (0...key_count).map { |i| keys.map { |key| key[i] }.uniq.size }.inject(:*)
        rows.each do |row|
          probabilities = row.drop(key_count).map { |value| Float(value) }
          assert probabilities.all? { |probability| probability.finite? && probability >= 0.0 }
          assert_in_delta 1.0, probabilities.sum, 1e-10
        end
      end
    end
  end

  def test_heat_pump_counts_heating_and_cooling_once_each
    bldg = building(HPXML::ResidentialTypeApartment)
    bldg.heat_pumps.add(primary_heating_system: true, primary_cooling_system: true, heat_pump_fuel: HPXML::FuelTypeElectricity, fraction_heat_load_served: 1.0, fraction_cool_load_served: 1.0)
    bldg.water_heating_systems.add(fuel_type: HPXML::FuelTypeElectricity)
    bldg.cooking_ranges.add(fuel_type: HPXML::FuelTypeElectricity)
    bldg.clothes_dryers.add(fuel_type: HPXML::FuelTypeElectricity)
    assert_equal 5, sampler(bldg).get_new_model_major_elec_load_count
    bldg.heat_pumps[0].is_shared_system = true
    assert_equal 3, sampler(bldg).get_new_model_major_elec_load_count
  end

  def test_missing_model_inputs_and_lookup_are_errors
    bldg = building(HPXML::ResidentialTypeManufactured)
    bldg.water_heating_systems.add(fuel_type: HPXML::FuelTypeElectricity)
    bldg.clothes_dryers.add(id: 'Dryer1')
    assert_raises(ArgumentError) { sampler(bldg).assign_rated_capacity }
    bldg.clothes_dryers[0].fuel_type = HPXML::FuelTypeElectricity
    @args[:vintage] = 'invalid'
    assert_raises(ArgumentError) { sampler(bldg).assign_rated_capacity }
    assert_match(/cannot find row_probability/, @runner.errors.last)
  end

  def test_single_family_seeded_results_are_unchanged
    expected = {
      [HPXML::ResidentialTypeSFD, HPXML::FuelTypeElectricity] => ['200', 200.0, 2],
      [HPXML::ResidentialTypeSFD, HPXML::FuelTypeNaturalGas] => ['126-199', 150.0, 1],
      [HPXML::ResidentialTypeSFA, HPXML::FuelTypeElectricity] => ['200', 200.0, 2],
      [HPXML::ResidentialTypeSFA, HPXML::FuelTypeNaturalGas] => ['200', 200.0, 2]
    }
    expected.each do |(type, fuel), result|
      bldg = building(type)
      bldg.heating_systems.add(primary_system: true, heating_system_fuel: fuel, fraction_heat_load_served: 1.0)
      bldg.cooling_systems.add(primary_system: true, cooling_system_type: HPXML::HVACTypeCentralAirConditioner, cooling_system_fuel: HPXML::FuelTypeElectricity, fraction_cool_load_served: 1.0)
      bldg.water_heating_systems.add(fuel_type: HPXML::FuelTypeElectricity)
      bldg.clothes_dryers.add(fuel_type: HPXML::FuelTypeElectricity)
      bldg.cooking_ranges.add(fuel_type: HPXML::FuelTypeNaturalGas)
      panel_sampler = sampler(bldg)
      bin, value = panel_sampler.assign_rated_capacity
      assert_equal result, [bin, value, panel_sampler.assign_breaker_space_headroom(bin)]
    end
  end
end
