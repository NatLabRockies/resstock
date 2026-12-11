# frozen_string_literal: true

require 'csv'

# HPXML declared values: https://github.com/NREL/OpenStudio-HPXML/blob/master/HPXMLtoOpenStudio/resources/hpxml.rb
class ElectricalPanelSampler
  def initialize(runner, hpxml_bldg, args)
    @runner = runner
    @prng = Random.new(Integer(args[:building_id])) # initialize a random number generator
    @hpxml_bldg = hpxml_bldg

    @unit_type = hpxml_bldg.building_construction.residential_facility_type
    @num_units = hpxml_bldg.building_construction.number_of_units_in_building
    if hpxml_bldg.heat_pumps.any? { |hp| hp.primary_system }
      @heating_fuel = HPXML::FuelTypeElectricity
    else
      @heating_fuel = (hpxml_bldg.heating_systems.find { |h| h.primary_system }.heating_system_fuel rescue nil)
    end
    @hp_type = (hpxml_bldg.heat_pumps.find { |hp| hp.primary_system }.heat_pump_type rescue nil)
    @cooling_type = (hpxml_bldg.cooling_systems.find { |c| c.primary_system }.cooling_system_type rescue nil)
    @dryer_fuel = (hpxml_bldg.clothes_dryers[0].fuel_type rescue nil)
    @cooking_range_oven_fuel = (hpxml_bldg.cooking_ranges[0].fuel_type rescue nil)
    @water_heater_fuel = (hpxml_bldg.water_heating_systems[0].fuel_type rescue nil)
    @has_pv = (hpxml_bldg.pv_systems.size > 0)
    @has_ev_charging = (hpxml_bldg.ev_chargers.size > 0)

    @cfa_bin = args[:geometry_unit_cfa_bin]
    @vintage = args[:vintage]
  end

  def assign_rated_capacity()
    # load probability distribution csv
    capacity_prob_map = read_rated_capacity_probs()

    # assign rated capacity bin and value
    capacity_bin = sample_rated_capacity_bin(capacity_prob_map)
    capacity_value = convert_capacity_bin_to_value(capacity_bin)

    return capacity_bin, Float(capacity_value)
  end

  def assign_breaker_space_headroom(cap_bin)
    # load probability distribution csv
    breaker_space_headroom_prob_map = read_breaker_space_headroom_probs()

    # assign breaker space headroom number
    breaker_space_headroom = sample_breaker_space_headroom(breaker_space_headroom_prob_map, cap_bin)

    return breaker_space_headroom
  end

  def sample_rated_capacity_bin(rated_capacity_map)
    if @unit_type == HPXML::ResidentialTypeApartment
      lookup_array = [
        @cfa_bin,
        @vintage,
        get_new_model_major_elec_load_count().to_s,
      ]
      header_size = 6
    elsif @unit_type == HPXML::ResidentialTypeManufactured
      water_heater = @hpxml_bldg.water_heating_systems[0]
      if water_heater.nil? || water_heater.fuel_type.nil?
        raise ArgumentError, 'ElectricalPanelSampler requires the water heater fuel.'
      end
      dryer = @hpxml_bldg.clothes_dryers[0]
      cooking_range = @hpxml_bldg.cooking_ranges[0]
      if (!dryer.nil? && dryer.fuel_type.nil?) || (!cooking_range.nil? && cooking_range.fuel_type.nil?)
        raise ArgumentError, 'ElectricalPanelSampler requires the fuel for present cooking ranges and clothes dryers.'
      end
      lookup_array = [
        @cfa_bin,
        @vintage,
        simplify_fuel(new_model_heating_fuel()),
        simplify_fuel(water_heater.fuel_type),
        convert_fuel_and_presence(!cooking_range.nil?, cooking_range&.fuel_type),
        convert_fuel_and_presence(!dryer.nil?, dryer&.fuel_type),
      ]
      header_size = 4
    elsif @heating_fuel == HPXML::FuelTypeElectricity
      cooling_type = convert_cooling_type(@cooling_type, @hp_type)
      clothes_dryer_fuel = simplify_fuel(@dryer_fuel)
      cooking_range_fuel = simplify_fuel(@cooking_range_oven_fuel)
      water_heater_fuel = simplify_fuel(@water_heater_fuel)

      lookup_array = [
        clothes_dryer_fuel,
        cooking_range_fuel,
        @unit_type,
        @cfa_bin,
        cooling_type,
        @vintage,
        water_heater_fuel,
      ]
      header_size = 7
    else
      lookup_array = [
        @unit_type,
        @cfa_bin,
        @vintage,
      ]
      header_size = 7
    end
    capacity_bins = get_row_headers(rated_capacity_map, lookup_array, header_size: header_size)
    row_probability = get_row_probability(rated_capacity_map, lookup_array, header_size: header_size)
    index = weighted_random(row_probability)
    return capacity_bins[index]
  end

  def sample_breaker_space_headroom(breaker_space_headroom_prob_map, cap_bin)
    if [HPXML::ResidentialTypeApartment, HPXML::ResidentialTypeManufactured].include?(@unit_type)
      lookup_array = [@cfa_bin, @vintage, get_new_model_major_elec_load_count().to_s, cap_bin.to_s]
    else
      geometry_building_type_recs = convert_building_type(@unit_type, @num_units)
      lookup_array = [geometry_building_type_recs, @cfa_bin, get_major_elec_load_count().to_s, cap_bin.to_s]
    end
    breaker_space_headroom = get_row_headers(breaker_space_headroom_prob_map, lookup_array, header_size: 32)
    row_probability = get_row_probability(breaker_space_headroom_prob_map, lookup_array, header_size: 32)
    index = weighted_random(row_probability)
    # The new tables aggregate all values of 31 or more into the 31 bin.
    return Integer(breaker_space_headroom[index])
  end

  def convert_capacity_bin_to_value(capacity_bin)
    # Provisional survey medians by dwelling type, not engineering sizing recommendations.
    if @unit_type == HPXML::ResidentialTypeApartment
      return { '<60' => 40, '60' => 60, '70-90' => 70, '100' => 100, '110-125' => 125, '150+' => 200 }.fetch(capacity_bin)
    elsif @unit_type == HPXML::ResidentialTypeManufactured
      return { '<100' => 50, '100' => 100, '101-199' => 125, '200+' => 200 }.fetch(capacity_bin)
    end

    if capacity_bin == '<100'
      if @heating_fuel == HPXML::FuelTypeElectricity
        return 90
      else
        return 60
      end
    elsif capacity_bin == '101-124'
      return 120
    elsif capacity_bin == '126-199'
      return 150
    elsif capacity_bin == '201+'
      if @cfa_bin == '3000-3999'
        return 300
      elsif @cfa_bin == '4000+'
        return 400
      else
        return 250
      end
    else
      return Float(capacity_bin)
    end
  end

  def new_model_heating_fuel()
    heating_system = @hpxml_bldg.heating_systems.find { |system| system.primary_system }
    heat_pump = @hpxml_bldg.heat_pumps.find { |system| system.primary_heating_system }
    fuel = heat_pump.nil? ? heating_system&.heating_system_fuel : heat_pump.heat_pump_fuel
    if (!heating_system.nil? || !heat_pump.nil?) && fuel.nil?
      raise ArgumentError, 'ElectricalPanelSampler requires the primary heating fuel.'
    end
    return fuel
  end

  def new_model_electric_fuel?(fuel, component)
    raise ArgumentError, "ElectricalPanelSampler requires the fuel for #{component}." if fuel.nil?

    return fuel == HPXML::FuelTypeElectricity
  end

  def get_new_model_major_elec_load_count()
    exclude_shared = @unit_type == HPXML::ResidentialTypeApartment
    heating = @hpxml_bldg.heating_systems.any? do |system|
      (!exclude_shared || !system.is_shared_system) && system.fraction_heat_load_served.to_f > 0 && new_model_electric_fuel?(system.heating_system_fuel, 'heating')
    end
    heating ||= @hpxml_bldg.heat_pumps.any? do |system|
      (!exclude_shared || !system.is_shared_system) && system.fraction_heat_load_served.to_f > 0 && new_model_electric_fuel?(system.heat_pump_fuel, 'heat pump')
    end
    cooling = @hpxml_bldg.cooling_systems.any? do |system|
      (!exclude_shared || !system.is_shared_system) && system.fraction_cool_load_served.to_f > 0 && new_model_electric_fuel?(system.cooling_system_fuel, 'cooling')
    end
    cooling ||= @hpxml_bldg.heat_pumps.any? do |system|
      (!exclude_shared || !system.is_shared_system) && system.fraction_cool_load_served.to_f > 0 && new_model_electric_fuel?(system.heat_pump_fuel, 'heat pump')
    end
    water_heating = @hpxml_bldg.water_heating_systems.any? do |system|
      (!exclude_shared || !system.is_shared_system) && new_model_electric_fuel?(system.fuel_type, 'water heating')
    end
    cooking = @hpxml_bldg.cooking_ranges.any? { |system| new_model_electric_fuel?(system.fuel_type, 'cooking') }
    drying = @hpxml_bldg.clothes_dryers.any? { |system| new_model_electric_fuel?(system.fuel_type, 'clothes drying') }
    return [heating, cooling, water_heating, cooking, drying].count(true)
  end

  def get_major_elec_load_count()
    has_elec_heating_primary = is_electric_fuel(@heating_fuel)
    has_elec_water_heater = is_electric_fuel(@water_heater_fuel)
    has_cooling = has_central_non_heat_pump_cooling()
    has_elec_drying = is_electric_fuel(@dryer_fuel)
    has_elec_cooking = is_electric_fuel(@cooking_range_oven_fuel)
    has_pv = to_numeric(@has_pv)
    has_ev_charging = to_numeric(@has_ev_charging)

    load_vars = [
      has_elec_heating_primary,
      has_elec_water_heater,
      has_elec_drying,
      has_elec_cooking,
      has_cooling,
      has_ev_charging,
      has_pv
    ]
    # The maximum load_count is 7.
    # The calculation of load_count is based on the available information of training data, not the real load count in the model.
    load_count = load_vars.sum
    return load_count
  end

  def convert_building_type(geometry_facility_type, geometry_building_num_units)
    if geometry_facility_type == HPXML::ResidentialTypeApartment
      if geometry_building_num_units < 5
        return 'apartment unit, 2-4'
      else
        return 'apartment unit, 5+'
      end
    elsif [HPXML::ResidentialTypeSFA, HPXML::ResidentialTypeSFD, HPXML::ResidentialTypeManufactured].include?(geometry_facility_type)
      return geometry_facility_type
    else
      @runner.registerError("ElectricalPanelSampler cannot map geometry_facility_type: '#{geometry_facility_type}'.")
    end
  end

  def convert_cooling_type(cooling_type, hp_type)
    if [HPXML::HVACTypeCentralAirConditioner, HPXML::HVACTypeRoomAirConditioner].include?(cooling_type)
      return cooling_type
    elsif cooling_type.nil?
      if not hp_type.nil?
        return 'heat pump'
      else
        return 'none'
      end
    elsif cooling_type == HPXML::HVACTypeMiniSplitAirConditioner
      # shared cooling, use none for lookup (note: this would be different if assigned via tsv since shared cooling is not none in HVAC Cooling Type)
      return 'none'
    else
      @runner.registerError("ElectricalPanelSampler cannot map cooling type based on: '#{cooling_type}' and '#{hp_type}'.")
    end
  end

  def has_central_non_heat_pump_cooling()
    # emulate HVAC Cooling Type
    hvac_cooling_type = convert_cooling_type(@cooling_type, @heat_pump_type)
    is_ducted_heat_pump_heating = is_ducted_heat_pump_heating(@heat_pump_type)

    # Adjust count for cooling
    if hvac_cooling_type == 'none'
      return 0
    elsif hvac_cooling_type == 'heat pump' && is_ducted_heat_pump_heating
      return 0 # Ducted heat pump provides heating and cooling, so no additional slots for cooling
    elsif hvac_cooling_type == HPXML::HVACTypeRoomAirConditioner
      return 0 # All Room ACs are assumed plug-in and do not take up slots
    else
      return 1
    end
  end

  def is_ducted_heat_pump_heating(heat_pump_type)
    if [HPXML::HVACTypeHeatPumpAirToAir, HPXML::HVACTypeHeatPumpGroundToAir].include?(heat_pump_type)
      return true
    else
      return false
    end
  end

  def convert_fuel_and_presence(equipment_present, fuel)
    if not equipment_present
      return 'none'
    else
      return simplify_fuel(fuel)
    end
  end

  def simplify_fuel(fuel)
    if fuel == HPXML::FuelTypeElectricity
      return fuel
    else
      return 'non-electricity'
    end
  end

  def is_electric_fuel(fuel)
    if fuel.nil?
      return 0
    elsif fuel == HPXML::FuelTypeElectricity
      return 1
    else
      return 0
    end
  end

  def to_numeric(is_present)
    if is_present
      return 1
    else
      return 0
    end
  end

  def read_rated_capacity_probs()
    if @unit_type == HPXML::ResidentialTypeApartment
      filename = 'electrical_panel_rated_capacity__multi_family.csv'
    elsif @unit_type == HPXML::ResidentialTypeManufactured
      filename = 'electrical_panel_rated_capacity__mobile_home.csv'
    elsif @heating_fuel == HPXML::FuelTypeElectricity
      filename = 'electrical_panel_rated_capacity__single_family_electric_heating.csv'
    else
      filename = 'electrical_panel_rated_capacity__single_family_nonelectric_heating.csv'
    end
    file = File.absolute_path(File.join(File.dirname(__FILE__), 'electrical_panel', filename))
    prob_table = CSV.read(file)
    return prob_table
  end

  def read_breaker_space_headroom_probs()
    if @unit_type == HPXML::ResidentialTypeApartment
      filename = 'electrical_panel_breaker_space__multi_family.csv'
    elsif @unit_type == HPXML::ResidentialTypeManufactured
      filename = 'electrical_panel_breaker_space__manufactured home.csv'
    else
      filename = 'electrical_panel_breaker_space.csv'
    end
    file = File.absolute_path(File.join(File.dirname(__FILE__), 'electrical_panel', filename))
    prob_table = CSV.read(file)
    return prob_table
  end

  def get_row_headers(prob_table, lookup_array, header_size:)
    len = lookup_array.length()
    row_headers = prob_table[0][len..len + header_size - 1].map { |header| header.sub(/^Option=/, '') }
    return row_headers
  end

  def get_row_probability(prob_table, lookup_array, header_size:)
    len = lookup_array.length()
    row_probability = []
    prob_table.each do |row|
      next if row[0..len - 1] != lookup_array

      row_probability = row[len..len + header_size - 1].map(&:to_f)
    end

    if row_probability.length() != header_size
      @runner.registerError("ElectricalPanelSampler cannot find row_probability for keys: #{lookup_array}")
      raise ArgumentError, "ElectricalPanelSampler cannot find row_probability for keys: #{lookup_array}"
    end
    return row_probability
  end

  def weighted_random(weights)
    n = @prng.rand
    cum_weights = 0
    weights.each_with_index do |w, index|
      cum_weights += w
      if n <= cum_weights
        return index
      end
    end
    return weights.size - 1 # If the prob weight don't sum to n, return last index
  end
end
