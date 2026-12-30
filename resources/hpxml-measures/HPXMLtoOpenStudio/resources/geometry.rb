# frozen_string_literal: true

# Collection of methods related to geometry.
module Geometry
  RimJoistHeight = 0.75 # Approximate assumed height, 2x8 (7.5") rim joist + 1.5" sill plate per ASHRAE 140 (ft)

  # Adds any HPXML Roofs to the OpenStudio model.
  #
  # @param runner [OpenStudio::Measure::OSRunner] Object typically used to display warnings
  # @param model [OpenStudio::Model::Model] OpenStudio Model object
  # @param spaces [Hash] Map of HPXML locations => OpenStudio Space objects
  # @param hpxml_bldg [HPXML::Building] HPXML Building object representing an individual dwelling unit
  # @param hpxml_header [HPXML::Header] HPXML Header object (one per HPXML file)
  # @return [nil]
  def self.apply_roofs(runner, model, spaces, hpxml_bldg, hpxml_header)
    default_azimuths = Defaults.get_azimuths(hpxml_bldg)
    walls_top_z = hpxml_bldg.additional_properties.walls_top_z

    hpxml_bldg.roofs.each do |roof|
      next if roof.net_area < 1.0 # skip modeling net surface area for surfaces comprised entirely of subsurface area

      if roof.azimuth.nil?
        if roof.pitch > 0
          azimuths = default_azimuths # Model as four directions for average exterior incident solar
        else
          azimuths = [default_azimuths[0]] # Arbitrary azimuth for flat roof
        end
      else
        azimuths = [roof.azimuth]
      end

      surfaces = []

      azimuths.each do |azimuth|
        width = Math::sqrt(roof.net_area)
        length = (roof.net_area / width) / azimuths.size
        tilt = roof.pitch / 12.0
        z_origin = walls_top_z + 0.5 * Math.sin(Math.atan(tilt)) * width

        vertices = create_roof_vertices(length, width, z_origin, azimuth, tilt)
        surface = OpenStudio::Model::Surface.new(vertices, model)
        surfaces << surface
        surface.additionalProperties.setFeature('Length', length)
        surface.additionalProperties.setFeature('Width', width)
        surface.additionalProperties.setFeature('Azimuth', azimuth)
        surface.additionalProperties.setFeature('Tilt', tilt)
        surface.additionalProperties.setFeature('SurfaceType', 'Roof')
        if azimuths.size > 1
          surface.setName("#{roof.id}:#{azimuth}")
        else
          surface.setName(roof.id)
        end
        surface.setSurfaceType(EPlus::SurfaceTypeRoofCeiling)
        surface.setOutsideBoundaryCondition(EPlus::BoundaryConditionOutdoors)
        set_surface_interior(model, spaces, surface, roof, hpxml_bldg)
      end

      Constructions.apply_roof(runner, model, roof, surfaces, hpxml_header)
    end
  end

  # Adds any HPXML Walls to the OpenStudio model.
  #
  # @param runner [OpenStudio::Measure::OSRunner] Object typically used to display warnings
  # @param model [OpenStudio::Model::Model] OpenStudio Model object
  # @param spaces [Hash] Map of HPXML locations => OpenStudio Space objects
  # @param hpxml_bldg [HPXML::Building] HPXML Building object representing an individual dwelling unit
  # @param hpxml_header [HPXML::Header] HPXML Header object (one per HPXML file)
  # @return [nil]
  def self.apply_walls(runner, model, spaces, hpxml_bldg, hpxml_header)
    default_azimuths = Defaults.get_azimuths(hpxml_bldg)
    above_grade_floor_z = hpxml_bldg.additional_properties.above_grade_floor_z
    walls_top_z = hpxml_bldg.additional_properties.walls_top_z

    hpxml_bldg.walls.each do |wall|
      next if wall.sameas_id && hpxml_header.whole_sfa_or_mf_building_sim
      next if wall.net_area < 1.0 # skip modeling net surface area for surfaces comprised entirely of subsurface area

      azimuths = get_wall_azimuths(wall, default_azimuths)
      surfaces = []
      azimuths.each do |azimuth|
        height = walls_top_z - above_grade_floor_z
        height = hpxml_bldg.building_construction.average_ceiling_height if height <= 0 # e.g., conditioned basement unit w/ above-grade walls
        length = (wall.net_area / height) / azimuths.size
        z_origin = get_wall_z_origin(hpxml_bldg, wall)

        if azimuths.size > 1
          name = "#{wall.id}:#{azimuth}"
        else
          name = wall.id
        end
        surfaces << create_wall_surface(model, spaces, hpxml_bldg, hpxml_header, wall,
                                        name: name, length: length, height: height, z_origin: z_origin,
                                        azimuth: azimuth, surface_type: 'Wall')
      end

      Constructions.apply_wall(runner, model, wall, surfaces, hpxml_header)
    end
  end

  # Adds any HPXML RimJoists to the OpenStudio model.
  #
  # @param runner [OpenStudio::Measure::OSRunner] Object typically used to display warnings
  # @param model [OpenStudio::Model::Model] OpenStudio Model object
  # @param spaces [Hash] Map of HPXML locations => OpenStudio Space objects
  # @param hpxml_bldg [HPXML::Building] HPXML Building object representing an individual dwelling unit
  # @param hpxml_header [HPXML::Header] HPXML Header object (one per HPXML file)
  # @return [nil]
  def self.apply_rim_joists(runner, model, spaces, hpxml_bldg, hpxml_header)
    default_azimuths = Defaults.get_azimuths(hpxml_bldg)
    above_grade_floor_z = hpxml_bldg.additional_properties.above_grade_floor_z
    top_story_floor_z = hpxml_bldg.additional_properties.walls_top_z - hpxml_bldg.building_construction.average_ceiling_height

    hpxml_bldg.rim_joists.each do |rim_joist|
      next if rim_joist.sameas_id && hpxml_header.whole_sfa_or_mf_building_sim

      azimuths = get_wall_azimuths(rim_joist, default_azimuths)
      surfaces = []
      azimuths.each do |azimuth|
        height = RimJoistHeight
        length = (rim_joist.area / height) / azimuths.size
        if (rim_joist.interior_adjacent_to == HPXML::LocationConditionedSpace) && (top_story_floor_z > above_grade_floor_z)
          z_origin = top_story_floor_z # Between stories, at the floor of the top story
        else
          z_origin = [above_grade_floor_z - height, 0].max # Below the above-grade floor
        end

        if azimuths.size > 1
          name = "#{rim_joist.id}:#{azimuth}"
        else
          name = rim_joist.id
        end
        surfaces << create_wall_surface(model, spaces, hpxml_bldg, hpxml_header, rim_joist,
                                        name: name, length: length, height: height, z_origin: z_origin,
                                        azimuth: azimuth, surface_type: 'RimJoist')
      end

      Constructions.apply_rim_joist(runner, model, rim_joist, surfaces, hpxml_header)
    end
  end

  # Adds any HPXML Floors to the OpenStudio model.
  #
  # @param runner [OpenStudio::Measure::OSRunner] Object typically used to display warnings
  # @param model [OpenStudio::Model::Model] OpenStudio Model object
  # @param spaces [Hash] Map of HPXML locations => OpenStudio Space objects
  # @param hpxml_bldg [HPXML::Building] HPXML Building object representing an individual dwelling unit
  # @param hpxml_header [HPXML::Header] HPXML Header object (one per HPXML file)
  # @return [nil]
  def self.apply_floors(runner, model, spaces, hpxml_bldg, hpxml_header)
    default_azimuths = Defaults.get_azimuths(hpxml_bldg)
    walls_top_z = hpxml_bldg.additional_properties.walls_top_z
    above_grade_floor_z = hpxml_bldg.additional_properties.above_grade_floor_z

    hpxml_bldg.floors.each do |floor|
      next if floor.sameas_id && hpxml_header.whole_sfa_or_mf_building_sim
      next if floor.net_area < 1.0 # skip modeling net surface area for surfaces comprised entirely of subsurface area

      area = floor.net_area
      width = Math::sqrt(area)
      length = area / width
      if floor.interior_adjacent_to.include?('attic') || floor.exterior_adjacent_to.include?('attic')
        z_origin = walls_top_z
      else
        z_origin = above_grade_floor_z
      end

      if floor.is_ceiling
        vertices = create_ceiling_vertices(length, width, z_origin, default_azimuths)
        surface = OpenStudio::Model::Surface.new(vertices, model)
        surface.additionalProperties.setFeature('SurfaceType', 'Ceiling')
      else
        vertices = create_floor_vertices(length, width, z_origin, default_azimuths)
        surface = OpenStudio::Model::Surface.new(vertices, model)
        surface.additionalProperties.setFeature('SurfaceType', 'Floor')
      end
      surface.additionalProperties.setFeature('Tilt', 0.0)
      set_surface_interior(model, spaces, surface, floor, hpxml_bldg)
      set_surface_exterior(model, spaces, surface, floor, hpxml_bldg, hpxml_header)
      surface.setName(floor.id)
      if floor.is_interior
        surface.setSunExposure(EPlus::SurfaceSunExposureNo)
        surface.setWindExposure(EPlus::SurfaceWindExposureNo)
      elsif floor.is_floor
        surface.setSunExposure(EPlus::SurfaceSunExposureNo)
        if floor.exterior_adjacent_to == HPXML::LocationManufacturedHomeUnderBelly
          foundation = hpxml_bldg.foundations.find { |x| x.to_location == floor.exterior_adjacent_to }
          if foundation.belly_wing_skirt_present
            zero_wind = true
            surface.setWindExposure(EPlus::SurfaceWindExposureNo)
          end
        end
        if floor.is_exterior && hpxml_header.apply_ashrae140_assumptions
          zero_wind = true
          surface.setWindExposure(EPlus::SurfaceWindExposureNo)
        end
      end
      if hpxml_header.whole_sfa_or_mf_building_sim && floor.additional_properties.respond_to?(:adjacent_hpxml_id)
        surface.additionalProperties.setFeature('adjacentHpxmlID', floor.additional_properties.adjacent_hpxml_id)
        surface.additionalProperties.setFeature('adjacentUnitNumber', floor.additional_properties.adjacent_unit_number)
        surface.additionalProperties.setFeature('adjacentSpaceType', floor.additional_properties.adjacent_space_type)
      end

      Constructions.apply_floor(runner, model, floor, surface, hpxml_header, zero_wind)
    end
  end

  # Adds any HPXML Slabs and exterior Foundation Walls (i.e., in contact with ground) to the OpenStudio model,
  # using Kiva foundations.
  #
  # @param runner [OpenStudio::Measure::OSRunner] Object typically used to display warnings
  # @param model [OpenStudio::Model::Model] OpenStudio Model object
  # @param spaces [Hash] Map of HPXML locations => OpenStudio Space objects
  # @param weather [WeatherFile] Weather object containing EPW information
  # @param hpxml_bldg [HPXML::Building] HPXML Building object representing an individual dwelling unit
  # @param hpxml_header [HPXML::Header] HPXML Header object (one per HPXML file)
  # @param schedules_file [SchedulesFile] SchedulesFile wrapper class instance of detailed schedule files
  # @return [nil]
  def self.apply_foundation_walls_slabs(runner, model, spaces, weather, hpxml_bldg, hpxml_header, schedules_file)
    return if hpxml_bldg.slabs.empty?

    Constructions.apply_kiva_settings(model, hpxml_bldg, hpxml_header)

    default_azimuths = Defaults.get_azimuths(hpxml_bldg)

    hpxml_bldg.slabs.group_by { |slab| slab.interior_adjacent_to }.values.each do |slabs|
      # Slabs w/ little or no exposed perimeter (e.g., interior slabs) are given a minimum exposed perimeter to
      # prevent Kiva errors. Since this is not actual exposed perimeter, these slabs are excluded when determining
      # the exposed perimeter w/o a foundation wall (e.g., walkout basement) and are instead attached to the deepest
      # foundation wall (unless all the slabs are interior slabs).
      interior_slabs = slabs.select { |slab| slab.exposed_perimeter < 1.0 }
      interior_slabs = [] if interior_slabs.size == slabs.size
      slabs.each do |slab|
        slab.exposed_perimeter = [slab.exposed_perimeter, 1.0].max # minimum value to prevent error if no exposed slab
      end

      # Since we don't know which FoundationWalls are adjacent to which Slabs, we assign whole Slabs to
      # FoundationWalls. We line up the exposed perimeter end to end twice: once by FoundationWall, from
      # shallowest to deepest (starting with any exposed perimeter w/o a FoundationWall, e.g., walkout
      # basement), and once by Slab, from most to least insulated (slabs closest to grade are the most likely
      # to be insulated since they experience the most heat transfer) followed by any interior slabs (which
      # are therefore attached to the deepest FoundationWall). Each overlap between a FoundationWall
      # and a Slab becomes one Kiva foundation, so there are at most #Slabs + #FoundationWalls Kiva foundations.
      # For example:
      #
      #   ft:        0               40      60          90                          160
      #   FndWalls:  |--- No wall ---|---- FndWall1 -----|-------- FndWall2 ---------|
      #   Slabs:     |-------- Slab1 --------|---------------- Slab2 ----------------|
      #   Kiva:      |------ 1 ------|-- 2 --|---- 3 ----|------------ 4 ------------|
      #
      #   1: Slab1 w/o FndWall (40 ft)   2: Slab1 w/ FndWall1 (20 ft)
      #   3: Slab2 w/ FndWall1 (30 ft)   4: Slab2 w/ FndWall2 (70 ft)
      total_exposed_perimeter = (slabs - interior_slabs).map { |s| s.exposed_perimeter }.sum
      ext_fnd_walls = slabs[0].connected_foundation_walls.select { |fw| fw.net_area >= 1.0 && fw.is_exterior }
      ext_fnd_walls = ext_fnd_walls.sort_by.with_index { |fw, i| [fw.depth_below_grade, i] }

      # Both the foundation wall and slab must have same exposed length to prevent Kiva errors. Each foundation
      # wall is modeled at its full length with its height reduced to account for any windows/doors (see
      # get_foundation_wall_modeled_dimensions); any remaining length is modeled as exposed perimeter w/o a wall.
      # If the foundation walls are longer than the total slab exposed perimeter, or shorter by a negligible
      # amount (e.g., due to rounding), they are scaled to match it.
      fnd_walls_length = ext_fnd_walls.map { |fw| fw.area / fw.height }.sum
      no_wall_length = total_exposed_perimeter - fnd_walls_length
      no_wall_length = 0.0 if (not ext_fnd_walls.empty?) && (no_wall_length <= 1.0)
      walls = ext_fnd_walls.map { |fw| [fw, fw.area / fw.height * (total_exposed_perimeter - no_wall_length) / fnd_walls_length] }
      walls.unshift([nil, no_wall_length]) if no_wall_length > 0 # No foundation wall
      walls[-1][1] += interior_slabs.map { |s| s.exposed_perimeter }.sum # Deepest foundation wall (or no foundation wall if none)

      slabs = (slabs - interior_slabs).sort_by.with_index { |s, i| [-(s.perimeter_insulation_r_value + s.under_slab_insulation_r_value + s.gap_insulation_r_value + s.exterior_horizontal_insulation_r_value), i] } + interior_slabs
      slabs = slabs.map { |s| [s, s.exposed_perimeter] }

      pairings = [] # [HPXML foundation wall (or nil), HPXML slab, exposed length (ft)]
      until walls.empty? || slabs.empty?
        fnd_wall, wall_length = walls[0]
        slab, slab_length = slabs[0]
        exposed_length = [wall_length, slab_length].min
        # Avoid short (< 0.1 ft) pieces, which Kiva cannot model with a foundation wall. Slab lengths are
        # preserved; any short remainder (positive or negative) is given to the next foundation wall.
        exposed_length = slab_length if slab_length - exposed_length < 0.1
        walls[0][1] -= exposed_length
        slabs[0][1] -= exposed_length
        if walls[0][1] < 0.1
          remainder = walls.shift[1]
          walls[0][1] += remainder unless walls.empty?
        end
        slabs.shift if slabs[0][1] < 0.1

        pairings << [fnd_wall, slab, exposed_length]
      end

      pairings.each do |fnd_wall, slab, exposed_length|
        if fnd_wall.nil?
          # Slab w/o foundation wall (e.g., slab-on-grade, or the walkout portion of a basement)
          kiva_foundation = nil
          z_origin = -1 * slab.depth_below_grade.to_f # Only defined for slabs w/o connected foundation walls
        else
          kiva_foundation = apply_foundation_wall(runner, model, spaces, hpxml_bldg, hpxml_header, fnd_wall, exposed_length, default_azimuths)
          z_origin = -1 * get_foundation_wall_modeled_dimensions(fnd_wall)[1]
        end
        apply_foundation_slab(model, weather, spaces, hpxml_bldg, hpxml_header, slab, z_origin, exposed_length, kiva_foundation, default_azimuths, schedules_file)
      end
    end
  end

  # Adds any interzonal HPXML Foundation Walls (e.g., adjacent to another housing unit) to the OpenStudio model.
  #
  # The above-grade portion of these walls are modeled as EnergyPlus surfaces with standard adjacency.
  # The below-grade portion of these walls (in contact with ground) are not modeled, as Kiva does not
  # calculate heat flow between two zones through the ground.
  #
  # @param runner [OpenStudio::Measure::OSRunner] Object typically used to display warnings
  # @param model [OpenStudio::Model::Model] OpenStudio Model object
  # @param spaces [Hash] Map of HPXML locations => OpenStudio Space objects
  # @param hpxml_bldg [HPXML::Building] HPXML Building object representing an individual dwelling unit
  # @param hpxml_header [HPXML::Header] HPXML Header object (one per HPXML file)
  # @return [nil]
  def self.apply_interzonal_foundation_walls(runner, model, spaces, hpxml_bldg, hpxml_header)
    default_azimuths = Defaults.get_azimuths(hpxml_bldg)

    hpxml_bldg.foundation_walls.each do |fnd_wall|
      next if fnd_wall.sameas_id && hpxml_header.whole_sfa_or_mf_building_sim
      next unless fnd_wall.is_interior

      ag_height = fnd_wall.above_grade_height
      ag_net_area = fnd_wall.net_area * ag_height / fnd_wall.height
      next if ag_net_area < 1.0

      length = ag_net_area / ag_height
      z_origin = -1 * ag_height
      azimuth = get_wall_azimuths(fnd_wall, default_azimuths)[0] # Interior surface, so only one azimuth

      surface = create_wall_surface(model, spaces, hpxml_bldg, hpxml_header, fnd_wall,
                                    name: fnd_wall.id, length: length, height: ag_height, z_origin: z_origin,
                                    azimuth: azimuth, surface_type: 'FoundationWall')

      Constructions.apply_interzonal_foundation_wall(runner, model, fnd_wall, surface, hpxml_header)
    end
  end

  # Adds an HPXML Foundation Wall to the OpenStudio model.
  #
  # Note: Since we don't know which FoundationWalls are adjacent to which Slabs, we may call this method multiple times
  # for the same HPXML Foundation Wall, each time with a different exposed_length, specific to an adjacent HPXML Slab.
  #
  # @param runner [OpenStudio::Measure::OSRunner] Object typically used to display warnings
  # @param model [OpenStudio::Model::Model] OpenStudio Model object
  # @param spaces [Hash] Map of HPXML locations => OpenStudio Space objects
  # @param hpxml_bldg [HPXML::Building] HPXML Building object representing an individual dwelling unit
  # @param hpxml_header [HPXML::Header] HPXML Header object (one per HPXML file)
  # @param foundation_wall [HPXML::FoundationWall] The HPXML foundation wall of interest
  # @param exposed_length [Double] Length of foundation wall exposed to ambient conditions, specific to an associated HPXML Slab (ft)
  # @param default_azimuths [Array<Double>] Default azimuths for the four sides of the home, used for surfaces without an orientation
  # @return [OpenStudio::Model::FoundationKiva] OpenStudio Foundation Kiva object, or nil if the exposed length is too small
  def self.apply_foundation_wall(runner, model, spaces, hpxml_bldg, hpxml_header, foundation_wall, exposed_length, default_azimuths)
    return if exposed_length < 0.1 # Avoid Kiva error if exposed wall length is too small

    modeled_height, modeled_depth_below_grade = get_foundation_wall_modeled_dimensions(foundation_wall)
    z_origin = -1 * modeled_depth_below_grade

    # Model a surface for each azimuth, all sharing a single Kiva foundation (Kiva ignores orientation; solar incidence
    # is applied as an orientation average to the above grade portion of the wall). Length w/o an orientation is divided
    # equally among the default azimuths so that the walls exchange interior radiation with each other (EnergyPlus'
    # approximate view factors assume surfaces with the same azimuth cannot see each other).
    azimuth_lengths = Hash.new(0.0)
    get_foundation_wall_azimuth_fractions(foundation_wall).each do |azimuth, frac|
      azimuths = azimuth.nil? ? default_azimuths : [azimuth]
      azimuths.each { |az| azimuth_lengths[az] += exposed_length * frac / azimuths.size }
    end

    # Avoid short surfaces; the remaining surfaces are scaled up to preserve the exposed length
    long_lengths = azimuth_lengths.select { |_azimuth, length| length >= 0.1 }
    long_lengths = azimuth_lengths.max_by(1) { |_azimuth, length| length }.to_h if long_lengths.empty?

    surfaces = long_lengths.map do |azimuth, length|
      name = (long_lengths.size > 1) ? "#{foundation_wall.id}:#{azimuth}" : foundation_wall.id
      create_wall_surface(model, spaces, hpxml_bldg, hpxml_header, foundation_wall,
                          name: name, length: length * exposed_length / long_lengths.values.sum, height: modeled_height,
                          z_origin: z_origin, azimuth: azimuth, surface_type: 'FoundationWall')
    end

    kiva_foundation = Model.add_foundation_kiva(
      model,
      name: "#{foundation_wall.id} foundation",
      wall_height_above_grade: UnitConversions.convert(modeled_height - modeled_depth_below_grade, 'ft', 'm'),
      wall_depth_below_slab: UnitConversions.convert(8.0, 'in', 'm')
    )

    Constructions.apply_foundation_wall(runner, model, foundation_wall, surfaces, kiva_foundation, modeled_height, modeled_depth_below_grade)

    return kiva_foundation
  end

  # Returns the fraction of an HPXML Foundation Wall's length by orientation, which is preserved when like foundation
  # walls are collapsed (see HPXML::Building.collapse_enclosure_surfaces).
  #
  # @param foundation_wall [HPXML::FoundationWall] The HPXML foundation wall of interest
  # @return [Hash] Map of azimuth (nil if w/o an orientation) => fraction of length
  def self.get_foundation_wall_azimuth_fractions(foundation_wall)
    return { foundation_wall.azimuth => 1.0 } unless foundation_wall.additional_properties.respond_to?(:azimuth_lengths)

    azimuth_lengths = foundation_wall.additional_properties.azimuth_lengths
    return azimuth_lengths.transform_values { |length| length / azimuth_lengths.values.sum }
  end

  # Returns the modeled height and depth below grade of an exterior HPXML Foundation Wall. The wall is modeled at its
  # full length (preserving the adjacent slab exposed perimeter) with its height reduced to account for any windows/doors.
  # Windows/doors are assumed to be located in the above-grade portion of the wall, so the top of the wall is lowered;
  # this preserves the below-grade portion of the wall and the depth of the adjacent slab. If the windows/doors exceed
  # the above-grade wall area (e.g., a window in a window well), the top of the wall is lowered to grade and the
  # remainder is accounted for by reducing the depth below grade (i.e., raising the bottom of the wall and the slab).
  #
  # @param foundation_wall [HPXML::FoundationWall] The HPXML foundation wall of interest
  # @return [Array<Double, Double>] Modeled height (ft) and depth below grade (ft) of the foundation wall
  def self.get_foundation_wall_modeled_dimensions(foundation_wall)
    modeled_height = foundation_wall.height * foundation_wall.net_area / foundation_wall.area
    modeled_depth_below_grade = [foundation_wall.depth_below_grade, modeled_height].min
    return modeled_height, modeled_depth_below_grade
  end

  # Adds an HPXML Slab to the OpenStudio model.
  #
  # Note: Since we don't know which FoundationWalls are adjacent to which Slabs, we may call this method multiple times
  # for the same HPXML Slab, each time with a different exposed_length, specific to an adjacent HPXML FoundationWall.
  #
  # @param model [OpenStudio::Model::Model] OpenStudio Model object
  # @param weather [WeatherFile] Weather object containing EPW information
  # @param spaces [Hash] Map of HPXML locations => OpenStudio Space objects
  # @param hpxml_bldg [HPXML::Building] HPXML Building object representing an individual dwelling unit
  # @param hpxml_header [HPXML::Header] HPXML Header object (one per HPXML file)
  # @param slab [HPXML::Slab] The HPXML slab of interest
  # @param z_origin [Double] The z-coordinate for which the slab is relative (ft)
  # @param exposed_length [Double] Length of foundation wall exposed to ambient conditions, specific to an associated HPXML Slab (ft)
  # @param kiva_foundation [OpenStudio::Model::FoundationKiva] OpenStudio Foundation Kiva object of the adjacent foundation wall, or nil to create a slab-only Kiva foundation
  # @param default_azimuths [Array<Double>] Default azimuths for the four sides of the home, used for surfaces without an orientation
  # @param schedules_file [SchedulesFile] SchedulesFile wrapper class instance of detailed schedule files
  # @return [OpenStudio::Model::FoundationKiva] OpenStudio Foundation Kiva object
  def self.apply_foundation_slab(model, weather, spaces, hpxml_bldg, hpxml_header, slab, z_origin,
                                 exposed_length, kiva_foundation, default_azimuths, schedules_file)
    exposed_fraction = exposed_length / slab.exposed_perimeter
    slab_tot_perim = exposed_length
    slab_area = slab.area * exposed_fraction
    if slab_tot_perim**2 - 16.0 * slab_area <= 0
      # Cannot construct rectangle with this perimeter/area. Some of the
      # perimeter is presumably not exposed, so bump up perimeter value.
      slab_tot_perim = Math.sqrt(16.0 * slab_area)
    end
    sqrt_term = [slab_tot_perim**2 - 16.0 * slab_area, 0.0].max
    slab_length = slab_tot_perim / 4.0 + Math.sqrt(sqrt_term) / 4.0
    slab_width = slab_tot_perim / 4.0 - Math.sqrt(sqrt_term) / 4.0

    vertices = create_floor_vertices(slab_length, slab_width, z_origin, default_azimuths)
    surface = OpenStudio::Model::Surface.new(vertices, model)
    surface.setName(slab.id)
    surface.setSurfaceType(EPlus::SurfaceTypeFloor)
    surface.setOutsideBoundaryCondition(EPlus::BoundaryConditionFoundation)
    surface.additionalProperties.setFeature('SurfaceType', 'Slab')
    set_surface_interior(model, spaces, surface, slab, hpxml_bldg)
    surface.setSunExposure(EPlus::SurfaceSunExposureNo)
    surface.setWindExposure(EPlus::SurfaceWindExposureNo)

    if kiva_foundation.nil?
      # Slab w/o foundation wall
      kiva_foundation = Model.add_foundation_kiva(
        model,
        name: "#{slab.id} foundation",
        wall_height_above_grade: UnitConversions.convert(slab.thickness, 'in', 'm'),
        wall_depth_below_slab: UnitConversions.convert(8.0, 'in', 'm')
      )
    end

    Constructions.apply_slab(model, slab, surface, kiva_foundation, exposed_length, hpxml_bldg)

    Constructions.apply_kiva_initial_temperature(kiva_foundation, weather, hpxml_bldg, hpxml_header,
                                                 spaces, schedules_file, slab.interior_adjacent_to)

    return kiva_foundation
  end

  # Adds any HPXML Windows to the OpenStudio model.
  #
  # @param runner [OpenStudio::Measure::OSRunner] Object typically used to display warnings
  # @param model [OpenStudio::Model::Model] OpenStudio Model object
  # @param spaces [Hash] Map of HPXML locations => OpenStudio Space objects
  # @param hpxml_bldg [HPXML::Building] HPXML Building object representing an individual dwelling unit
  # @param hpxml_header [HPXML::Header] HPXML Header object (one per HPXML file)
  # @return [nil]
  def self.apply_windows(runner, model, spaces, hpxml_bldg, hpxml_header)
    # We already stored @fraction_of_windows_operable, so lets remove the
    # fraction_operable properties from windows and re-collapse the enclosure
    # so as to prevent potentially modeling multiple identical windows in E+,
    # which can increase simulation runtime.
    hpxml_bldg.windows.each do |window|
      window.fraction_operable = nil
    end
    hpxml_bldg.collapse_enclosure_surfaces()

    shading_schedules = {}

    surfaces = []
    hpxml_bldg.windows.each do |window|
      window_height = 4.0 # ft, default

      overhang_depth = nil
      if (not window.overhangs_depth.nil?) && (window.overhangs_depth > 0)
        overhang_depth = window.overhangs_depth
        overhang_distance_to_top = window.overhangs_distance_to_top_of_window
        overhang_distance_to_bottom = window.overhangs_distance_to_bottom_of_window
        window_height = overhang_distance_to_bottom - overhang_distance_to_top
      end

      window_length = window.area / window_height
      z_origin = get_wall_z_origin(hpxml_bldg, window.wall)

      ufactor, shgc = Constructions.get_ufactor_shgc_adjusted_by_storms(runner, window.storm_type, window.ufactor, window.shgc)

      if window.is_exterior

        # Create parent surface slightly bigger than window
        vertices = create_wall_vertices(window_length, window_height, z_origin, window.azimuth, add_buffer: true)
        surface = OpenStudio::Model::Surface.new(vertices, model)

        surface.additionalProperties.setFeature('Length', window_length)
        surface.additionalProperties.setFeature('Azimuth', window.azimuth)
        surface.additionalProperties.setFeature('Tilt', 90.0)
        surface.additionalProperties.setFeature('SurfaceType', 'Window')
        surface.setName("surface #{window.id}")
        surface.setSurfaceType(EPlus::SurfaceTypeWall)
        set_surface_interior(model, spaces, surface, window.wall, hpxml_bldg)

        vertices = create_wall_vertices(window_length, window_height, z_origin, window.azimuth)
        sub_surface = OpenStudio::Model::SubSurface.new(vertices, model)
        sub_surface.setName(window.id)
        sub_surface.setSurface(surface)
        sub_surface.setSubSurfaceType(EPlus::SubSurfaceTypeWindow)

        set_subsurface_exterior(surface, spaces, model, window.wall, hpxml_bldg, hpxml_header)
        surfaces << surface

        if not overhang_depth.nil?
          overhang = sub_surface.addOverhang(UnitConversions.convert(overhang_depth, 'ft', 'm'), UnitConversions.convert(overhang_distance_to_top, 'ft', 'm'))
          overhang.get.setName("#{sub_surface.name} overhangs")
        end

        # Apply construction
        Constructions.apply_window(model, sub_surface, 'WindowConstruction', ufactor, shgc)

        # Apply interior/exterior shading (as needed)
        Constructions.apply_window_skylight_shading(model, window, sub_surface, shading_schedules, hpxml_header, hpxml_bldg)
      else
        # Window is on an interior surface, which E+ does not allow. Model
        # as a door instead so that we can get the appropriate conduction
        # heat transfer; there is no solar gains anyway.

        # Create parent surface slightly bigger than window
        vertices = create_wall_vertices(window_length, window_height, z_origin, window.azimuth, add_buffer: true)
        surface = OpenStudio::Model::Surface.new(vertices, model)

        surface.additionalProperties.setFeature('Length', window_length)
        surface.additionalProperties.setFeature('Azimuth', window.azimuth)
        surface.additionalProperties.setFeature('Tilt', 90.0)
        surface.additionalProperties.setFeature('SurfaceType', 'Door')
        surface.setName("surface #{window.id}")
        surface.setSurfaceType(EPlus::SurfaceTypeWall)
        set_surface_interior(model, spaces, surface, window.wall, hpxml_bldg)

        vertices = create_wall_vertices(window_length, window_height, z_origin, window.azimuth)
        sub_surface = OpenStudio::Model::SubSurface.new(vertices, model)
        sub_surface.setName(window.id)
        sub_surface.setSurface(surface)
        sub_surface.setSubSurfaceType(EPlus::SubSurfaceTypeDoor)

        set_subsurface_exterior(surface, spaces, model, window.wall, hpxml_bldg, hpxml_header)
        surfaces << surface

        # Apply construction
        interior_film = Material.AirFilmIndoorWall
        exterior_film = Material.AirFilmIndoorWall
        Constructions.apply_door(model, [sub_surface], 'Window', ufactor, interior_film, exterior_film)
      end
    end

    Constructions.apply_adiabatic_construction(model, surfaces, 'wall')
  end

  # Adds any HPXML Doors to the OpenStudio model.
  #
  # @param model [OpenStudio::Model::Model] OpenStudio Model object
  # @param spaces [Hash] Map of HPXML locations => OpenStudio Space objects
  # @param hpxml_bldg [HPXML::Building] HPXML Building object representing an individual dwelling unit
  # @param hpxml_header [HPXML::Header] HPXML Header object (one per HPXML file)
  # @return [nil]
  def self.apply_doors(model, spaces, hpxml_bldg, hpxml_header)
    surfaces = []
    hpxml_bldg.doors.each do |door|
      door_height = 6.67 # ft
      door_length = door.area / door_height
      z_origin = get_wall_z_origin(hpxml_bldg, door.wall)

      # Create parent surface slightly bigger than door
      vertices = create_wall_vertices(door_length, door_height, z_origin, door.azimuth, add_buffer: true)
      surface = OpenStudio::Model::Surface.new(vertices, model)

      surface.additionalProperties.setFeature('Length', door_length)
      surface.additionalProperties.setFeature('Azimuth', door.azimuth)
      surface.additionalProperties.setFeature('Tilt', 90.0)
      surface.additionalProperties.setFeature('SurfaceType', 'Door')
      surface.setName("surface #{door.id}")
      surface.setSurfaceType(EPlus::SurfaceTypeWall)
      set_surface_interior(model, spaces, surface, door.wall, hpxml_bldg)

      vertices = create_wall_vertices(door_length, door_height, z_origin, door.azimuth)
      sub_surface = OpenStudio::Model::SubSurface.new(vertices, model)
      sub_surface.setName(door.id)
      sub_surface.setSurface(surface)
      sub_surface.setSubSurfaceType(EPlus::SubSurfaceTypeDoor)

      set_subsurface_exterior(surface, spaces, model, door.wall, hpxml_bldg, hpxml_header)
      surfaces << surface

      # Apply construction
      ufactor = 1.0 / door.r_value
      interior_film = Material.AirFilmIndoorWall
      if door.wall.is_exterior
        exterior_film = Material.AirFilmOutside
      else
        exterior_film = Material.AirFilmIndoorWall
      end
      Constructions.apply_door(model, [sub_surface], 'Door', ufactor, interior_film, exterior_film)
    end

    Constructions.apply_adiabatic_construction(model, surfaces, 'wall')
  end

  # Adds any HPXML Skylights to the OpenStudio model.
  #
  # @param runner [OpenStudio::Measure::OSRunner] Object typically used to display warnings
  # @param model [OpenStudio::Model::Model] OpenStudio Model object
  # @param spaces [Hash] Map of HPXML locations => OpenStudio Space objects
  # @param hpxml_bldg [HPXML::Building] HPXML Building object representing an individual dwelling unit
  # @param hpxml_header [HPXML::Header] HPXML Header object (one per HPXML file)
  # @return [nil]
  def self.apply_skylights(runner, model, spaces, hpxml_bldg, hpxml_header)
    default_azimuths = Defaults.get_azimuths(hpxml_bldg)
    walls_top_z = hpxml_bldg.additional_properties.walls_top_z

    surfaces = []
    shading_schedules = {}

    hpxml_bldg.skylights.each do |skylight|
      tilt = skylight.roof.pitch / 12.0
      width = Math::sqrt(skylight.area)
      length = skylight.area / width
      z_origin = walls_top_z + 0.5 * Math.sin(Math.atan(tilt)) * width

      ufactor, shgc = Constructions.get_ufactor_shgc_adjusted_by_storms(runner, skylight.storm_type, skylight.ufactor, skylight.shgc)

      if not skylight.curb_area.nil?
        # Create parent surface that includes curb heat transfer
        total_area = skylight.area + skylight.curb_area
        total_width = Math::sqrt(total_area)
        total_length = total_area / total_width
        vertices = create_roof_vertices(total_length, total_width, z_origin, skylight.azimuth, tilt, add_buffer: true)
        surface = OpenStudio::Model::Surface.new(vertices, model)
        surface.additionalProperties.setFeature('Length', total_length)
        surface.additionalProperties.setFeature('Width', total_width)

        # Assign curb construction
        curb_assembly_r = [skylight.curb_assembly_r_value - Material.AirFilmIndoorWall.rvalue - Material.AirFilmOutside.rvalue, 0.1].max
        curb_mat = Model.add_massless_material(
          model,
          name: 'SkylightCurbMaterial',
          rvalue: UnitConversions.convert(curb_assembly_r, 'hr*ft^2*f/btu', 'm^2*k/w')
        )
        curb_const = Model.add_construction(
          model,
          name: 'SkylightCurbConstruction',
          layers: [curb_mat]
        )
        surface.setConstruction(curb_const)
      else
        # Create parent surface slightly bigger than skylight
        vertices = create_roof_vertices(length, width, z_origin, skylight.azimuth, tilt, add_buffer: true)
        surface = OpenStudio::Model::Surface.new(vertices, model)
        surface.additionalProperties.setFeature('Length', length)
        surface.additionalProperties.setFeature('Width', width)
        surfaces << surface # Add to surfaces list so it's assigned an adiabatic construction
      end
      surface.additionalProperties.setFeature('Azimuth', skylight.azimuth)
      surface.additionalProperties.setFeature('Tilt', tilt)
      surface.additionalProperties.setFeature('SurfaceType', 'Skylight')
      surface.setName("surface #{skylight.id}")
      surface.setSurfaceType(EPlus::SurfaceTypeRoofCeiling)
      surface.setSpace(create_or_get_space(model, spaces, HPXML::LocationConditionedSpace, hpxml_bldg))
      surface.setOutsideBoundaryCondition(EPlus::BoundaryConditionOutdoors) # cannot be adiabatic because subsurfaces won't be created

      vertices = create_roof_vertices(length, width, z_origin, skylight.azimuth, tilt)
      sub_surface = OpenStudio::Model::SubSurface.new(vertices, model)
      sub_surface.setName(skylight.id)
      sub_surface.setSurface(surface)
      sub_surface.setSubSurfaceType('Skylight')

      # Apply construction
      Constructions.apply_skylight(model, sub_surface, 'SkylightConstruction', ufactor, shgc)

      # Apply interior/exterior shading (as needed)
      Constructions.apply_window_skylight_shading(model, skylight, sub_surface, shading_schedules, hpxml_header, hpxml_bldg)

      next unless (not skylight.shaft_area.nil?) && (not skylight.floor.nil?)

      # Add skylight shaft heat transfer, similar to attic knee walls

      shaft_height = Math::sqrt(skylight.shaft_area)
      shaft_width = skylight.shaft_area / shaft_height
      shaft_azimuth = default_azimuths[0] # Arbitrary direction, doesn't receive exterior incident solar
      shaft_z_origin = walls_top_z - shaft_height

      vertices = create_wall_vertices(shaft_width, shaft_height, shaft_z_origin, shaft_azimuth)
      surface = OpenStudio::Model::Surface.new(vertices, model)
      surface.additionalProperties.setFeature('Length', shaft_width)
      surface.additionalProperties.setFeature('Width', shaft_height)
      surface.additionalProperties.setFeature('Azimuth', shaft_azimuth)
      surface.additionalProperties.setFeature('Tilt', 90.0)
      surface.additionalProperties.setFeature('SurfaceType', 'Skylight')
      surface.setName("surface #{skylight.id} shaft")
      surface.setSurfaceType(EPlus::SurfaceTypeWall)
      set_surface_interior(model, spaces, surface, skylight.floor, hpxml_bldg)
      set_surface_exterior(model, spaces, surface, skylight.floor, hpxml_bldg, hpxml_header)
      surface.setSunExposure(EPlus::SurfaceSunExposureNo)
      surface.setWindExposure(EPlus::SurfaceWindExposureNo)

      # Apply construction
      shaft_assembly_r = [skylight.shaft_assembly_r_value - 2 * Material.AirFilmIndoorWall.rvalue, 0.1].max
      shaft_mat = Model.add_massless_material(
        model,
        name: 'SkylightShaftMaterial',
        rvalue: UnitConversions.convert(shaft_assembly_r, 'hr*ft^2*f/btu', 'm^2*k/w')
      )
      shaft_const = Model.add_construction(
        model,
        name: 'SkylightShaftConstruction',
        layers: [shaft_mat]
      )
      surface.setConstruction(shaft_const)
    end

    Constructions.apply_adiabatic_construction(model, surfaces, 'roof')
  end

  # Check if we need to add floors between conditioned spaces (e.g., between first
  # and second story or conditioned basement ceiling).
  # This ensures that the E+ reported Conditioned Floor Area is correct.
  #
  # @param model [OpenStudio::Model::Model] OpenStudio Model object
  # @param spaces [Hash] Map of HPXML locations => OpenStudio Space objects
  # @param hpxml_bldg [HPXML::Building] HPXML Building object representing an individual dwelling unit
  # @param hpxml_header [HPXML::Header] HPXML Header object (one per HPXML file)
  # @return [nil]
  def self.apply_conditioned_floor_area(model, spaces, hpxml_bldg, hpxml_header)
    default_azimuths = Defaults.get_azimuths(hpxml_bldg)
    above_grade_floor_z = hpxml_bldg.additional_properties.above_grade_floor_z

    sum_cfa = 0.0
    hpxml_bldg.floors.each do |floor|
      next unless floor.is_floor
      next unless [HPXML::LocationConditionedSpace, HPXML::LocationBasementConditioned].include?(floor.interior_adjacent_to) ||
                  [HPXML::LocationConditionedSpace, HPXML::LocationBasementConditioned].include?(floor.exterior_adjacent_to)

      sum_cfa += floor.area
    end
    hpxml_bldg.slabs.each do |slab|
      next unless [HPXML::LocationConditionedSpace, HPXML::LocationBasementConditioned].include? slab.interior_adjacent_to

      sum_cfa += slab.area
    end

    addtl_cfa = hpxml_bldg.building_construction.conditioned_floor_area - sum_cfa

    fail if addtl_cfa < -1.0 # Allow some rounding; EPvalidator.sch should prevent this

    return unless addtl_cfa > 1.0 # Allow some rounding

    # The additional floor area above a conditioned basement (i.e., the basement ceiling) is modeled as a floor/ceiling
    # surface pair between the conditioned space and conditioned basement spaces, so that the two spaces exchange heat.
    bsmt_ceiling_area = 0.0
    bsmt_space = spaces[HPXML::LocationBasementConditioned]
    if not bsmt_space.nil?
      bsmt_floor_area = UnitConversions.convert(bsmt_space.floorArea, 'm^2', 'ft^2')
      modeled_bsmt_ceiling_area = hpxml_bldg.floors.select { |floor|
        floor.is_floor &&
          floor.interior_adjacent_to == HPXML::LocationConditionedSpace &&
          floor.exterior_adjacent_to == HPXML::LocationBasementConditioned
      }.map { |floor| floor.area }.sum(0.0)
      bsmt_ceiling_area = (bsmt_floor_area - modeled_bsmt_ceiling_area).clamp(0.0, addtl_cfa)
    end
    bsmt_ceiling_area = 0.0 if bsmt_ceiling_area <= 1.0 # Allow some rounding

    if bsmt_ceiling_area > 0
      floor_surface = add_inferred_conditioned_floor(model, spaces, hpxml_bldg, 'inferred conditioned basement ceiling',
                                                     bsmt_ceiling_area, above_grade_floor_z, default_azimuths)
      ceiling_surface = floor_surface.createAdjacentSurface(bsmt_space).get
      ceiling_surface.setName("#{floor_surface.name} reversed")
      ceiling_surface.setSunExposure(EPlus::SurfaceSunExposureNo)
      ceiling_surface.setWindExposure(EPlus::SurfaceWindExposureNo)
      ceiling_surface.additionalProperties.setFeature('SurfaceType', 'InferredCeiling')
      ceiling_surface.additionalProperties.setFeature('Tilt', 0.0)

      # Apply Construction
      Constructions.apply_inferred_basement_ceiling_construction(model, floor_surface, hpxml_header)
    end

    addtl_cfa -= bsmt_ceiling_area
    return unless addtl_cfa > 1.0 # Allow some rounding

    # The remaining additional floor area (e.g., between the first and second story) is modeled as an adiabatic floor
    top_story_floor_z = hpxml_bldg.additional_properties.walls_top_z - hpxml_bldg.building_construction.average_ceiling_height
    z_origin = [top_story_floor_z, above_grade_floor_z].max
    floor_surface = add_inferred_conditioned_floor(model, spaces, hpxml_bldg, 'inferred conditioned floor',
                                                   addtl_cfa, z_origin, default_azimuths)
    floor_surface.setOutsideBoundaryCondition(EPlus::BoundaryConditionAdiabatic)

    # Apply Construction
    Constructions.apply_adiabatic_construction(model, [floor_surface], 'floor')
  end

  # Adds an inferred floor surface (i.e., one w/o an associated HPXML Floor) to the conditioned space.
  #
  # @param model [OpenStudio::Model::Model] OpenStudio Model object
  # @param spaces [Hash] Map of HPXML locations => OpenStudio Space objects
  # @param hpxml_bldg [HPXML::Building] HPXML Building object representing an individual dwelling unit
  # @param name [String] Name for the OpenStudio surface
  # @param area [Double] Floor area (ft^2)
  # @param z_origin [Double] The z-coordinate of the floor (ft)
  # @param default_azimuths [Array<Double>] Default azimuths for the four sides of the home
  # @return [OpenStudio::Model::Surface] The OpenStudio surface
  def self.add_inferred_conditioned_floor(model, spaces, hpxml_bldg, name, area, z_origin, default_azimuths)
    floor_width = Math::sqrt(area)
    floor_length = area / floor_width
    vertices = create_floor_vertices(floor_length, floor_width, z_origin, default_azimuths)
    floor_surface = OpenStudio::Model::Surface.new(vertices, model)

    floor_surface.setSunExposure(EPlus::SurfaceSunExposureNo)
    floor_surface.setWindExposure(EPlus::SurfaceWindExposureNo)
    floor_surface.setName(name)
    floor_surface.setSurfaceType(EPlus::SurfaceTypeFloor)
    floor_surface.setSpace(create_or_get_space(model, spaces, HPXML::LocationConditionedSpace, hpxml_bldg))
    floor_surface.additionalProperties.setFeature('SurfaceType', 'InferredFloor')
    floor_surface.additionalProperties.setFeature('Tilt', 0.0)

    return floor_surface
  end

  # Calls construction methods for applying partition walls and furniture to the OpenStudio model.
  #
  # @param model [OpenStudio::Model::Model] OpenStudio Model object
  # @param spaces [Hash] Map of HPXML locations => OpenStudio Space objects
  # @param hpxml_bldg [HPXML::Building] HPXML Building object representing an individual dwelling unit
  # @param hpxml_header [HPXML::Header] HPXML Header object (one per HPXML file)
  # @return [nil]
  def self.apply_thermal_mass(model, spaces, hpxml_bldg, hpxml_header)
    if hpxml_header.apply_ashrae140_assumptions
      # 1024 ft2 of interior partition wall mass, no furniture mass
      mat_int_finish = Material.InteriorFinish(HPXML::InteriorFinishGypsumBoard, 0.5)
      partition_wall_area = 1024.0 * 2 # Exposed partition wall area (both sides)
      Constructions.apply_partition_walls(model, 'PartitionWallConstruction', mat_int_finish, partition_wall_area, spaces)
    else
      mat_int_finish = Material.InteriorFinish(hpxml_bldg.partition_wall_mass.interior_finish_type, hpxml_bldg.partition_wall_mass.interior_finish_thickness)
      partition_wall_area = hpxml_bldg.partition_wall_mass.area_fraction * hpxml_bldg.building_construction.conditioned_floor_area # Exposed partition wall area (both sides)
      Constructions.apply_partition_walls(model, 'PartitionWallConstruction', mat_int_finish, partition_wall_area, spaces)

      Constructions.apply_furniture(model, hpxml_bldg.furniture_mass, spaces)
    end
  end

  # Assigns the z-coordinates (ft above grade) used to position the above-grade surfaces of the model:
  # the dwelling unit's above-grade floor (above any foundation walls and rim joist/sill plate) and the
  # top of the dwelling unit's walls. Must be called before surfaces are collapsed, which may average
  # foundation wall depths.
  #
  # @param hpxml_bldg [HPXML::Building] HPXML Building object representing an individual dwelling unit
  # @param hpxml_header [HPXML::Header] HPXML Header object (one per HPXML file)
  # @return [nil]
  def self.apply_above_grade_floor_and_walls_top(hpxml_bldg, hpxml_header)
    above_grade_floor_z = [hpxml_bldg.building_construction.unit_height_above_grade, 0.0].max
    hpxml_bldg.foundation_walls.each do |foundation_wall|
      next if foundation_wall.sameas_id && hpxml_header.whole_sfa_or_mf_building_sim

      top = foundation_wall.above_grade_height + RimJoistHeight
      above_grade_floor_z = top if top > above_grade_floor_z
    end

    # Conditioned stories above the foundation
    nstories = hpxml_bldg.building_construction.number_of_conditioned_floors_above_grade
    nstories -= 1 if hpxml_bldg.has_walkout_basement # Walkout basement is above the foundation walls
    nstories = [nstories, 0].max

    hpxml_bldg.additional_properties.above_grade_floor_z = above_grade_floor_z
    hpxml_bldg.additional_properties.walls_top_z = above_grade_floor_z + hpxml_bldg.building_construction.average_ceiling_height * nstories
  end

  # Returns the z-coordinate (ft above grade) of the bottom of the given wall, which is also used to position
  # any windows/doors on the wall. Garage walls start at the garage floor; all other walls start at the
  # dwelling unit's above-grade floor.
  #
  # @param hpxml_bldg [HPXML::Building] HPXML Building object representing an individual dwelling unit
  # @param wall [HPXML::Wall or HPXML::FoundationWall] The HPXML wall of interest
  # @return [Double] The z-coordinate of the bottom of the wall (ft)
  def self.get_wall_z_origin(hpxml_bldg, wall)
    if wall.is_a?(HPXML::Wall) && (wall.interior_adjacent_to == HPXML::LocationGarage)
      return get_garage_floor_z(hpxml_bldg)
    end

    return hpxml_bldg.additional_properties.above_grade_floor_z
  end

  # Returns the z-coordinate (ft above grade) of the garage floor, i.e., the shallowest garage slab as positioned
  # in apply_foundation_walls_slabs. The garage is either on grade or below grade (e.g., walkout garage).
  #
  # @param hpxml_bldg [HPXML::Building] HPXML Building object representing an individual dwelling unit
  # @return [Double] The z-coordinate of the garage floor (ft)
  def self.get_garage_floor_z(hpxml_bldg)
    # Slabs w/o foundation walls are positioned by the slab's depth below grade; slabs w/ foundation walls
    # are positioned by the foundation walls' depths below grade.
    depths = hpxml_bldg.slabs.select { |slab| slab.interior_adjacent_to == HPXML::LocationGarage && !slab.depth_below_grade.nil? }.map { |slab| slab.depth_below_grade }
    depths += hpxml_bldg.foundation_walls.select { |fw| fw.is_exterior && fw.interior_adjacent_to == HPXML::LocationGarage }.map { |fw| fw.depth_below_grade }
    return 0.0 if depths.empty?

    return -1 * depths.min
  end

  # Get the default number of occupants.
  #
  # @param nbeds [Integer] Number of bedrooms in the dwelling unit
  # @return [Double] Number of occupants in the dwelling unit
  def self.get_occupancy_default_num(nbeds)
    return Float(nbeds) # Per ANSI/RESNET/ICC 301 for an asset calculation
  end

  # Creates a space and zone based on contents of spaces and value of location.
  # Sets a "dwelling unit multiplier" equal to the number of similar units represented.
  #
  # A conditioned basement is created as a separate space within the conditioned space's thermal zone, rather
  # than as its own thermal zone. It shares the zone's air node, thermostat, and HVAC, but its surfaces form a
  # separate radiant/solar enclosure (e.g., the basement surfaces don't exchange radiation with the above-grade
  # surfaces, and solar transmitted through above-grade windows doesn't reach the basement floor). See
  # create_conditioned_spaces for when the conditioned basement is instead modeled as the conditioned space.
  #
  # @param model [OpenStudio::Model::Model] OpenStudio Model object
  # @param spaces [Hash] Map of HPXML locations => OpenStudio Space objects
  # @param location [String] The location of interest (HPXML::LocationXXX)
  # @param hpxml_bldg [HPXML::Building] HPXML Building object representing an individual dwelling unit
  # @return [OpenStudio::Model::Space, nil] updated spaces hash if location is not already a key
  def self.create_space_and_zone(model, spaces, location, hpxml_bldg)
    zone_multiplier = hpxml_bldg.building_construction.number_of_units
    building_id = hpxml_bldg.building_id
    if not spaces.keys.include? location
      if HPXML::conditioned_below_grade_locations.include? location
        thermal_zone = create_or_get_space(model, spaces, HPXML::LocationConditionedSpace, hpxml_bldg).thermalZone.get
      else
        thermal_zone = OpenStudio::Model::ThermalZone.new(model)
        thermal_zone.setName(location)
        thermal_zone.additionalProperties.setFeature('ObjectType', location)
        thermal_zone.additionalProperties.setFeature('BuildingID', building_id) # Used by reporting measure
        thermal_zone.setMultiplier(zone_multiplier)
      end

      space = OpenStudio::Model::Space.new(model)
      space.setName(location)
      space.additionalProperties.setFeature('ObjectType', location)

      space.setThermalZone(thermal_zone)
      spaces[location] = space

      if not HPXML::conditioned_locations_this_unit.include? location
        space.setPartofTotalFloorArea(false)
      end
    end
  end

  # Create vertices for a pitched horizontal plane based on length, height, z origin, azimuth, tilt, and presence of a buffer.
  #
  # @param length [Double] length of the roof (ft)
  # @param width [Double] width of the roof (ft)
  # @param z_origin [Double] The z-coordinate for which the length and height are relative (ft)
  # @param azimuth [Double] azimuth (degrees)
  # @param tilt [Double] ratio of vertical rise to horizontal run (frac)
  # @param add_buffer [Boolean] whether to use a buffer on each side of a subsurface
  # @return [OpenStudio::Point3dVector] an array of points
  def self.create_roof_vertices(length, width, z_origin, azimuth, tilt, add_buffer: false)
    length = UnitConversions.convert(length, 'ft', 'm')
    width = UnitConversions.convert(width, 'ft', 'm')
    z_origin = UnitConversions.convert(z_origin, 'ft', 'm')

    if add_buffer
      buffer = calculate_subsurface_parent_buffer(length, width)
      buffer /= 2.0 # Buffer on each side
    else
      buffer = 0
    end

    vertices = OpenStudio::Point3dVector.new
    vertices << OpenStudio::Point3d.new(length / 2 + buffer, -width / 2 - buffer, 0)
    vertices << OpenStudio::Point3d.new(length / 2 + buffer, width / 2 + buffer, 0)
    vertices << OpenStudio::Point3d.new(-length / 2 - buffer, width / 2 + buffer, 0)
    vertices << OpenStudio::Point3d.new(-length / 2 - buffer, -width / 2 - buffer, 0)

    # Rotate about the x axis
    m = OpenStudio::Matrix.new(4, 4, 0)
    m[0, 0] = 1
    m[1, 1] = Math::cos(Math::atan(tilt))
    m[1, 2] = -Math::sin(Math::atan(tilt))
    m[2, 1] = Math::sin(Math::atan(tilt))
    m[2, 2] = Math::cos(Math::atan(tilt))
    m[3, 3] = 1
    transformation = OpenStudio::Transformation.new(m)
    vertices = transformation * vertices

    # Rotate about the z axis
    azimuth_rad = UnitConversions.convert(azimuth, 'deg', 'rad')
    rad180 = UnitConversions.convert(180, 'deg', 'rad')
    m = OpenStudio::Matrix.new(4, 4, 0)
    m[0, 0] = Math::cos(rad180 - azimuth_rad)
    m[1, 1] = Math::cos(rad180 - azimuth_rad)
    m[0, 1] = -Math::sin(rad180 - azimuth_rad)
    m[1, 0] = Math::sin(rad180 - azimuth_rad)
    m[2, 2] = 1
    m[3, 3] = 1
    transformation = OpenStudio::Transformation.new(m)
    vertices = transformation * vertices

    # Shift up by z
    new_vertices = OpenStudio::Point3dVector.new
    vertices.each do |vertex|
      new_vertices << OpenStudio::Point3d.new(vertex.x, vertex.y, vertex.z + z_origin)
    end

    return new_vertices
  end

  # Create vertices for a vertical plane based on length, height, z origin, azimuth, and presence of a buffer.
  #
  # @param length [Double] length of the wall (ft)
  # @param height [Double] height of the wall (ft)
  # @param z_origin [Double] The z-coordinate for which the length and height are relative (ft)
  # @param azimuth [Double] azimuth (degrees)
  # @param add_buffer [Boolean] whether to use a buffer on each side of a subsurface
  # @return [OpenStudio::Point3dVector] an array of points
  def self.create_wall_vertices(length, height, z_origin, azimuth, add_buffer: false)
    length = UnitConversions.convert(length, 'ft', 'm')
    height = UnitConversions.convert(height, 'ft', 'm')
    z_origin = UnitConversions.convert(z_origin, 'ft', 'm')

    if add_buffer
      buffer = calculate_subsurface_parent_buffer(length, height)
      buffer /= 2.0 # Buffer on each side
    else
      buffer = 0
    end

    vertices = OpenStudio::Point3dVector.new
    vertices << OpenStudio::Point3d.new(-length / 2 - buffer, 0, z_origin - buffer)
    vertices << OpenStudio::Point3d.new(-length / 2 - buffer, 0, z_origin + height + buffer)
    vertices << OpenStudio::Point3d.new(length / 2 + buffer, 0, z_origin + height + buffer)
    vertices << OpenStudio::Point3d.new(length / 2 + buffer, 0, z_origin - buffer)

    # Rotate about the z axis
    azimuth_rad = UnitConversions.convert(azimuth, 'deg', 'rad')
    m = OpenStudio::Matrix.new(4, 4, 0)
    m[0, 0] = Math::cos(-azimuth_rad)
    m[1, 1] = Math::cos(-azimuth_rad)
    m[0, 1] = -Math::sin(-azimuth_rad)
    m[1, 0] = Math::sin(-azimuth_rad)
    m[2, 2] = 1
    m[3, 3] = 1
    transformation = OpenStudio::Transformation.new(m)

    return transformation * vertices
  end

  # Reverse the vertices after calling create_floor_vertices with the same argument values.
  #
  # @param length [Double] length of the ceiling (ft)
  # @param width [Double] width of the ceiling (ft)
  # @param z_origin [Double] The z-coordinate for which the length and width are relative (ft)
  # @param default_azimuths [Array<Double>] Default azimuths for the four sides of the home, used for surfaces without an orientation
  # @return [OpenStudio::Point3dVector] an array of points
  def self.create_ceiling_vertices(length, width, z_origin, default_azimuths)
    return OpenStudio::reverse(create_floor_vertices(length, width, z_origin, default_azimuths))
  end

  # Create vertices for a horizontal plane based on length, width, z origin, and default azimuths.
  #
  # @param length [Double] length of the floor (ft)
  # @param width [Double] width of the floor (ft)
  # @param z_origin [Double] The z-coordinate for which the length and width are relative (ft)
  # @param default_azimuths [Array<Double>] Default azimuths for the four sides of the home, used for surfaces without an orientation
  # @return [OpenStudio::Point3dVector] an array of points
  def self.create_floor_vertices(length, width, z_origin, default_azimuths)
    length = UnitConversions.convert(length, 'ft', 'm')
    width = UnitConversions.convert(width, 'ft', 'm')
    z_origin = UnitConversions.convert(z_origin, 'ft', 'm')

    vertices = OpenStudio::Point3dVector.new
    vertices << OpenStudio::Point3d.new(-length / 2, -width / 2, z_origin)
    vertices << OpenStudio::Point3d.new(-length / 2, width / 2, z_origin)
    vertices << OpenStudio::Point3d.new(length / 2, width / 2, z_origin)
    vertices << OpenStudio::Point3d.new(length / 2, -width / 2, z_origin)

    # Rotate about the z axis
    # This is not strictly needed, but will make the floor edges
    # parallel to the walls for a better geometry rendering.
    azimuth_rad = UnitConversions.convert(default_azimuths[0], 'deg', 'rad')
    m = OpenStudio::Matrix.new(4, 4, 0)
    m[0, 0] = Math::cos(-azimuth_rad)
    m[1, 1] = Math::cos(-azimuth_rad)
    m[0, 1] = -Math::sin(-azimuth_rad)
    m[1, 0] = Math::sin(-azimuth_rad)
    m[2, 2] = 1
    m[3, 3] = 1
    transformation = OpenStudio::Transformation.new(m)

    return transformation * vertices
  end

  # Set calculated zone volumes for all HPXML locations on OpenStudio Thermal Zone and Space objects.
  #
  # @param spaces [Hash] Map of HPXML locations => OpenStudio Space objects
  # @param hpxml_bldg [HPXML::Building] HPXML Building object representing an individual dwelling unit
  # @param hpxml_header [HPXML::Header] HPXML Header object (one per HPXML file)
  # @return [nil]
  def self.set_zone_volumes(spaces, hpxml_bldg, hpxml_header)
    # Conditioned space; the zone volume is apportioned to its spaces (e.g., any conditioned basement) by floor area
    volume = UnitConversions.convert(hpxml_bldg.building_construction.conditioned_building_volume, 'ft^3', 'm^3')
    spaces[HPXML::LocationConditionedSpace].thermalZone.get.setVolume(volume)
    get_conditioned_space_fractions(spaces).each do |space, frac, _obj_name|
      space.setVolume(volume * frac)
    end

    # Basement, crawlspace, garage
    spaces.keys.each do |location|
      next unless [HPXML::LocationBasementUnconditioned, HPXML::LocationCrawlspaceUnvented, HPXML::LocationCrawlspaceVented, HPXML::LocationGarage].include? location

      volume = UnitConversions.convert(calculate_zone_volume(hpxml_bldg, location), 'ft^3', 'm^3')
      spaces[location].thermalZone.get.setVolume(volume)
      spaces[location].setVolume(volume)
    end

    # Attic
    spaces.keys.each do |location|
      next unless [HPXML::LocationAtticUnvented, HPXML::LocationAtticVented].include? location

      if hpxml_header.apply_ashrae140_assumptions
        volume = UnitConversions.convert(3463, 'ft^3', 'm^3') # Hardcode the attic volume to match ASHRAE 140 Table 7-2 specification
      else
        volume = UnitConversions.convert(calculate_zone_volume(hpxml_bldg, location), 'ft^3', 'm^3')
      end

      spaces[location].thermalZone.get.setVolume(volume)
      spaces[location].setVolume(volume)
    end
  end

  # Re-position surfaces so as to not shade each other and to make it easier to visualize the building.
  # Horizontally pushes out OpenStudio::Model::Surface, OpenStudio::Model::SubSurface, and OpenStudio::Model::ShadingSurface objects.
  #
  # @param model [OpenStudio::Model::Model] OpenStudio Model object
  # @param hpxml_bldg [HPXML::Building] HPXML Building object representing an individual dwelling unit
  # @return [nil]
  def self.explode_surfaces(model, hpxml_bldg)
    gap_distance = UnitConversions.convert(10.0, 'ft', 'm') # distance between surfaces of the same azimuth
    rad90 = UnitConversions.convert(90, 'deg', 'rad')

    # Determine surfaces to shift and distance with which to explode surfaces horizontally outward
    surfaces = []
    azimuth_lengths = {}
    model.getSurfaces.sort.each do |surface|
      next unless [EPlus::SurfaceTypeWall, EPlus::SurfaceTypeRoofCeiling].include? surface.surfaceType
      next unless [EPlus::BoundaryConditionOutdoors, EPlus::BoundaryConditionFoundation, EPlus::BoundaryConditionAdiabatic, EPlus::BoundaryConditionCoefficients].include? surface.outsideBoundaryCondition
      next if surface.additionalProperties.getFeatureAsDouble('Tilt').get <= 0 # skip flat roofs

      surfaces << surface
      azimuth = surface.additionalProperties.getFeatureAsInteger('Azimuth').get
      if azimuth_lengths[azimuth].nil?
        azimuth_lengths[azimuth] = 0.0
      end
      azimuth_lengths[azimuth] += surface.additionalProperties.getFeatureAsDouble('Length').get + gap_distance
    end
    max_azimuth_length = azimuth_lengths.values.max

    # Using the max length for a given azimuth, calculate the apothem (radius of the incircle) of a regular
    # n-sided polygon to create the smallest polygon possible without self-shading. The number of polygon
    # sides is defined by the minimum difference between two azimuths.
    min_azimuth_diff = 360
    azimuths_sorted = azimuth_lengths.keys.sort
    azimuths_sorted.each_with_index do |az, idx|
      diff1 = (az - azimuths_sorted[(idx + 1) % azimuths_sorted.size]).abs
      diff2 = 360.0 - diff1 # opposite direction
      if diff1 < min_azimuth_diff
        min_azimuth_diff = diff1
      end
      if diff2 < min_azimuth_diff
        min_azimuth_diff = diff2
      end
    end
    if min_azimuth_diff > 0
      nsides = [(360.0 / min_azimuth_diff).ceil, 4].max # assume rectangle at the minimum
    else
      nsides = 4
    end
    explode_distance = max_azimuth_length / (2.0 * Math.tan(UnitConversions.convert(180.0 / nsides, 'deg', 'rad')))

    add_neighbor_shading(model, max_azimuth_length, hpxml_bldg)

    # Initial distance of shifts at 90-degrees to horizontal outward
    azimuth_side_shifts = {}
    azimuth_lengths.keys.each do |azimuth|
      azimuth_side_shifts[azimuth] = max_azimuth_length / 2.0
    end

    # Explode neighbors
    model.getShadingSurfaceGroups.each do |shading_group|
      next unless shading_group.name.to_s == Constants::ObjectTypeNeighbors

      shading_group.shadingSurfaces.each do |shading_surface|
        azimuth = shading_surface.additionalProperties.getFeatureAsInteger('Azimuth').get
        azimuth_rad = UnitConversions.convert(azimuth, 'deg', 'rad')
        distance = shading_surface.additionalProperties.getFeatureAsDouble('Distance').get

        unless azimuth_lengths.keys.include? azimuth
          fail "A neighbor building has an azimuth (#{azimuth}) not equal to the azimuth of any wall."
        end

        # Push out horizontally
        distance += explode_distance
        transformation = get_surface_transformation(offset: distance, x: Math::sin(azimuth_rad), y: Math::cos(azimuth_rad), z: 0)

        shading_surface.setVertices(transformation * shading_surface.vertices)
      end
    end

    # Explode walls, windows, doors, roofs, and skylights
    surfaces_moved = []

    surfaces.sort.each do |surface|
      next if surface.additionalProperties.getFeatureAsDouble('Tilt').get <= 0 # skip flat roofs

      if surface.adjacentSurface.is_initialized
        next if surfaces_moved.include? surface.adjacentSurface.get
      end

      azimuth = surface.additionalProperties.getFeatureAsInteger('Azimuth').get
      azimuth_rad = UnitConversions.convert(azimuth, 'deg', 'rad')

      # Get associated shading surfaces (e.g., overhangs, interior shading surfaces)
      overhang_surfaces = []
      shading_surfaces = []
      surface.subSurfaces.each do |subsurface|
        next unless subsurface.subSurfaceType == EPlus::SubSurfaceTypeWindow

        subsurface.shadingSurfaceGroups.each do |overhang_group|
          overhang_group.shadingSurfaces.each do |overhang|
            overhang_surfaces << overhang
          end
        end
      end

      # Push out horizontally
      distance = explode_distance

      if surface.surfaceType == EPlus::SurfaceTypeRoofCeiling
        # Ensure pitched surfaces are positioned outward justified with walls, etc.
        tilt = surface.additionalProperties.getFeatureAsDouble('Tilt').get
        width = surface.additionalProperties.getFeatureAsDouble('Width').get
        distance -= 0.5 * Math.cos(Math.atan(tilt)) * width
      end
      transformation = get_surface_transformation(offset: distance, x: Math::sin(azimuth_rad), y: Math::cos(azimuth_rad), z: 0)
      transformation_shade = get_surface_transformation(offset: distance + 0.001, x: Math::sin(azimuth_rad), y: Math::cos(azimuth_rad), z: 0) # Offset slightly from window

      ([surface] + surface.subSurfaces + overhang_surfaces).each do |s|
        s.setVertices(transformation * s.vertices)
      end
      shading_surfaces.each do |s|
        s.setVertices(transformation_shade * s.vertices)
      end
      if surface.adjacentSurface.is_initialized
        surface.adjacentSurface.get.setVertices(transformation * surface.adjacentSurface.get.vertices)
      end

      # Shift at 90-degrees to previous transformation, so surfaces don't overlap and shade each other
      azimuth_side_shifts[azimuth] -= surface.additionalProperties.getFeatureAsDouble('Length').get / 2.0
      transformation_shift = get_surface_transformation(offset: azimuth_side_shifts[azimuth], x: Math::sin(azimuth_rad + rad90), y: Math::cos(azimuth_rad + rad90), z: 0)

      ([surface] + surface.subSurfaces + overhang_surfaces + shading_surfaces).each do |s|
        s.setVertices(transformation_shift * s.vertices)
      end
      if surface.adjacentSurface.is_initialized
        surface.adjacentSurface.get.setVertices(transformation_shift * surface.adjacentSurface.get.vertices)
      end

      azimuth_side_shifts[azimuth] -= (surface.additionalProperties.getFeatureAsDouble('Length').get / 2.0 + gap_distance)

      surfaces_moved << surface
    end
  end

  # Shift units so they aren't right on top and shade each other.
  #
  # @param model [OpenStudio::Model::Model] OpenStudio Model object
  # @param unit_number [Integer] index number corresponding to an HPXML Building object
  # @return [nil]
  def self.shift_surfaces(model, unit_number)
    y_shift = 200.0 * unit_number # meters

    # shift the unit so it's not right on top of the previous one
    model.getSpaces.sort.each do |space|
      space.setYOrigin(y_shift)
    end

    # shift shading surfaces
    m = OpenStudio::Matrix.new(4, 4, 0)
    m[0, 0] = 1
    m[1, 1] = 1
    m[2, 2] = 1
    m[3, 3] = 1
    m[1, 3] = y_shift
    t = OpenStudio::Transformation.new(m)

    model.getShadingSurfaceGroups.each do |shading_surface_group|
      next if shading_surface_group.space.is_initialized # already got shifted

      shading_surface_group.shadingSurfaces.each do |shading_surface|
        shading_surface.setVertices(t * shading_surface.vertices)
      end
    end
  end

  # Get the surface transformation using the translation matrix defined by an offset multiplied by 3D translation vector (x, y, z).
  # Applying the affine transformation will shift a set of vertices.
  #
  # @param offset [Double] the magnitude of the vector (ft)
  # @param x [Double] the x-coordinate of the translation vector
  # @param y [Double] the y-coordinate of the translation vector
  # @param z [Double] the z-coordinate of the translation vector
  # @return [OpenStudio::Transformation] the OpenStudio transformation object
  def self.get_surface_transformation(offset:, x:, y:, z:)
    x = UnitConversions.convert(x, 'ft', 'm')
    y = UnitConversions.convert(y, 'ft', 'm')
    z = UnitConversions.convert(z, 'ft', 'm')

    m = OpenStudio::Matrix.new(4, 4, 0)
    m[0, 0] = 1
    m[1, 1] = 1
    m[2, 2] = 1
    m[3, 3] = 1
    m[0, 3] = x * offset
    m[1, 3] = y * offset
    m[2, 3] = z.abs * offset

    return OpenStudio::Transformation.new(m)
  end

  # Add OpenStudio Shading Surfaces representing neighbor buildings.
  #
  # @param model [OpenStudio::Model::Model] OpenStudio Model object
  # @param length [Double] the shading surface length for each neighbor azimuth (ft)
  # @param hpxml_bldg [HPXML::Building] HPXML Building object representing an individual dwelling unit
  # @return [nil]
  def self.add_neighbor_shading(model, length, hpxml_bldg)
    walls_top_z = hpxml_bldg.additional_properties.walls_top_z
    z_origin = 0 # shading surface always starts at grade

    shading_surfaces = []
    hpxml_bldg.neighbor_buildings.each do |neighbor_building|
      height = neighbor_building.height.nil? ? walls_top_z : neighbor_building.height

      vertices = create_wall_vertices(length, height, z_origin, neighbor_building.azimuth)
      shading_surface = OpenStudio::Model::ShadingSurface.new(vertices, model)
      shading_surface.additionalProperties.setFeature('Azimuth', neighbor_building.azimuth)
      shading_surface.additionalProperties.setFeature('Distance', neighbor_building.distance)
      shading_surface.setName("Neighbor azimuth #{neighbor_building.azimuth} distance #{neighbor_building.distance}")

      shading_surfaces << shading_surface
    end

    unless shading_surfaces.empty?
      shading_surface_group = OpenStudio::Model::ShadingSurfaceGroup.new(model)
      shading_surface_group.setName(Constants::ObjectTypeNeighbors)
      shading_surfaces.each do |shading_surface|
        shading_surface.setShadingSurfaceGroup(shading_surface_group)
      end
    end
  end

  # Calculate zone volume for an HPXML location based on floor area and an assumed height.
  #
  # @param hpxml_bldg [HPXML::Building] HPXML Building object representing an individual dwelling unit
  # @param location [String] The location of interest (HPXML::LocationXXX)
  # @return [Double] The zone volume (ft^3)
  def self.calculate_zone_volume(hpxml_bldg, location)
    if [HPXML::LocationBasementConditioned,
        HPXML::LocationBasementUnconditioned,
        HPXML::LocationCrawlspaceUnvented,
        HPXML::LocationCrawlspaceVented,
        HPXML::LocationGarage].include? location
      floor_area = hpxml_bldg.slabs.select { |s| s.interior_adjacent_to == location }.map { |s| s.area }.sum(0.0)
      height = calculate_zone_height(hpxml_bldg, location)
      return floor_area * height
    elsif [HPXML::LocationAtticUnvented,
           HPXML::LocationAtticVented].include? location
      footprint_area = calculate_height_and_footprint_of_roofs(hpxml_bldg, location)[1]
      height = calculate_zone_height(hpxml_bldg, location)
      return [footprint_area * height / 3.0, 0.01].max # Assume square hip roof
    end
  end

  # Calculate (or assume) the zone height (difference between top and bottom of the zone) for a
  # given HPXML location.
  #
  # @param hpxml_bldg [HPXML::Building] HPXML Building object representing an individual dwelling unit
  # @param location [String] The location of interest (HPXML::LocationXXX)
  # @param above_grade [Boolean] True to return the above-grade height (vs the total height) for a below-grade space
  # @return [Double] The zone height (ft)
  def self.calculate_zone_height(hpxml_bldg, location, above_grade: false)
    if [HPXML::LocationBasementConditioned,
        HPXML::LocationBasementUnconditioned,
        HPXML::LocationCrawlspaceUnvented,
        HPXML::LocationCrawlspaceVented,
        HPXML::LocationGarage].include? location
      if above_grade
        height = hpxml_bldg.foundation_walls.select { |w| w.interior_adjacent_to == location }.map { |w| w.above_grade_height }.max
      else
        height = hpxml_bldg.foundation_walls.select { |w| w.interior_adjacent_to == location }.map { |w| w.height }.max
      end
      if height.nil? # No foundation walls, need to make assumption because HPXML Wall elements don't have a height
        height = { HPXML::LocationBasementConditioned => 8,
                   HPXML::LocationBasementUnconditioned => 8,
                   HPXML::LocationCrawlspaceUnvented => 3,
                   HPXML::LocationCrawlspaceVented => 3,
                   HPXML::LocationGarage => 8 }[location]
      end
    elsif [HPXML::LocationAtticUnvented,
           HPXML::LocationAtticVented].include? location
      height = calculate_height_and_footprint_of_roofs(hpxml_bldg, location)[0]
    end
    return height
  end

  # Approximates the height (difference between top and bottom) for the roof surfaces
  # adjacent to the specified location.
  #
  # @param hpxml_bldg [HPXML::Building] HPXML Building object representing an individual dwelling unit
  # @param location [String] The location of interest (HPXML::LocationXXX)
  # @return [Double, Double] The height (ft) and footprint area (ft^2) of the roof
  def self.calculate_height_and_footprint_of_roofs(hpxml_bldg, location)
    roofs = hpxml_bldg.roofs.select { |r| r.interior_adjacent_to == location }
    roof_area = roofs.map { |r| r.area }.sum(0.0)
    avg_pitch = roofs.map { |r| r.pitch * r.area }.sum(0.0) / roof_area # Area-weighted
    roof_footprint_area = roofs.map { |r| r.area / ((r.pitch / 12.0)**2 + 1)**0.5 }.sum(0.0) # Horizontal projection
    if avg_pitch > 0
      # Assume square hip roof
      length = roof_footprint_area**0.5
      height = 0.5 * length * avg_pitch / 12.0
    else
      if [HPXML::LocationAtticUnvented,
          HPXML::LocationAtticVented].include? location
        # Flat roof w/ attic, assume height
        height = 2.0
      else
        height = 0.0
      end
    end
    return height, roof_footprint_area
  end

  # Get temperature scheduled space values for an HPXML location.
  #
  # @param location [String] The location of interest (HPXML::LocationXXX)
  # @return [Hash] Map of minimum temperature, indoor/outdoor/ground weights, duct regain factor
  def self.get_temperature_scheduled_space_values(location)
    case location
    when HPXML::LocationOtherHeatedSpace
      # Average of indoor/outdoor temperatures with minimum of heating setpoint
      return { temp_min: 68,
               indoor_weight: 0.5,
               outdoor_weight: 0.5,
               ground_weight: 0.0,
               f_regain: 0.0 }
    when HPXML::LocationOtherMultifamilyBufferSpace
      # Average of indoor/outdoor temperatures with minimum of 50 F
      return { temp_min: 50,
               indoor_weight: 0.5,
               outdoor_weight: 0.5,
               ground_weight: 0.0,
               f_regain: 0.0 }
    when HPXML::LocationOtherNonFreezingSpace
      # Floating with outdoor air temperature with minimum of 40 F
      return { temp_min: 40,
               indoor_weight: 0.0,
               outdoor_weight: 1.0,
               ground_weight: 0.0,
               f_regain: 0.0 }
    when HPXML::LocationOtherHousingUnit
      # Indoor air temperature
      return { temp_min: nil,
               indoor_weight: 1.0,
               outdoor_weight: 0.0,
               ground_weight: 0.0,
               f_regain: 0.0 }
    when HPXML::LocationExteriorWall
      # Average of indoor/outdoor temperatures
      return { temp_min: nil,
               indoor_weight: 0.5,
               outdoor_weight: 0.5,
               ground_weight: 0.0,
               f_regain: 0.5 } # From LBNL's "Technical Background for default values used for Forced Air Systems in Proposed ASHRAE Standard 152P"
    when HPXML::LocationUnderSlab
      # Ground temperature
      return { temp_min: nil,
               indoor_weight: 0.0,
               outdoor_weight: 0.0,
               ground_weight: 1.0,
               f_regain: 0.83 } # From LBNL's "Technical Background for default values used for Forced Air Systems in Proposed ASHRAE Standard 152P"
    when HPXML::LocationManufacturedHomeBelly
      # Based on 2007 paper by Francisco & Palmiter "Thermal Characterization and Duct Losses of Belly Spaces in Manufactured Homes",
      # Table 5 shows an average belly space connection to outdoors of 15%.
      # https://www.researchgate.net/publication/290674828_Thermal_characterization_and_duct_losses_of_belly_spaces_in_manufactured_homes
      #
      # Regain assumption is based on LBNL's "Technical Background for default values used for Forced Air Systems in Proposed ASHRAE Standard 152P";
      # see Section 3.5: Manufactured Home Belly Pan Temperatures.
      # https://eta-publications.lbl.gov/sites/default/files/40588.pdf
      #
      # FUTURE: Consider modeling the belly as a separate thermal zone so that we dynamically calculate temperatures.
      return { temp_min: nil,
               indoor_weight: 0.85,
               outdoor_weight: 0.15,
               ground_weight: 0.0,
               f_regain: 0.62 }
    end
    fail "Unhandled location: #{location}."
  end

  # Returns the azimuths at which to model an HPXML wall-type surface (wall, rim joist, or foundation wall).
  #
  # @param hpxml_surface [HPXML::Wall or HPXML::RimJoist or HPXML::FoundationWall] The HPXML surface of interest
  # @param default_azimuths [Array<Double>] Default azimuths for the four sides of the home, used for surfaces without an orientation
  # @return [Array<Double>] Azimuths (degrees)
  def self.get_wall_azimuths(hpxml_surface, default_azimuths)
    return [hpxml_surface.azimuth] unless hpxml_surface.azimuth.nil?
    return default_azimuths if hpxml_surface.is_exterior # Model as four directions for average exterior incident solar

    return [default_azimuths[0]] # Arbitrary direction, doesn't receive exterior incident solar
  end

  # Creates an OpenStudio wall Surface for an HPXML wall-type surface (wall, rim joist, or foundation wall),
  # including its interior/exterior adjacencies.
  #
  # @param model [OpenStudio::Model::Model] OpenStudio Model object
  # @param spaces [Hash] Map of HPXML locations => OpenStudio Space objects
  # @param hpxml_bldg [HPXML::Building] HPXML Building object representing an individual dwelling unit
  # @param hpxml_header [HPXML::Header] HPXML Header object (one per HPXML file)
  # @param hpxml_surface [HPXML::Wall or HPXML::RimJoist or HPXML::FoundationWall] The HPXML surface of interest
  # @param name [String] Name for the OpenStudio surface
  # @param length [Double] length of the wall (ft)
  # @param height [Double] height of the wall (ft)
  # @param z_origin [Double] The z-coordinate for which the length and height are relative (ft)
  # @param azimuth [Double] azimuth (degrees)
  # @param surface_type [String] Type of HPXML surface (e.g., 'Wall', 'RimJoist', 'FoundationWall'), stored as an additional property
  # @return [OpenStudio::Model::Surface] The OpenStudio surface
  def self.create_wall_surface(model, spaces, hpxml_bldg, hpxml_header, hpxml_surface, name:, length:, height:, z_origin:, azimuth:, surface_type:)
    vertices = create_wall_vertices(length, height, z_origin, azimuth)
    surface = OpenStudio::Model::Surface.new(vertices, model)
    surface.additionalProperties.setFeature('Length', length)
    surface.additionalProperties.setFeature('Azimuth', azimuth)
    surface.additionalProperties.setFeature('Tilt', 90.0)
    surface.additionalProperties.setFeature('SurfaceType', surface_type) # Before set_surface_exterior, which copies it to any adjacent surface
    surface.setName(name)
    surface.setSurfaceType(EPlus::SurfaceTypeWall)
    set_surface_interior(model, spaces, surface, hpxml_surface, hpxml_bldg)
    set_surface_exterior(model, spaces, surface, hpxml_surface, hpxml_bldg, hpxml_header)
    if hpxml_surface.is_interior
      surface.setSunExposure(EPlus::SurfaceSunExposureNo)
      surface.setWindExposure(EPlus::SurfaceWindExposureNo)
    end
    if hpxml_header.whole_sfa_or_mf_building_sim && hpxml_surface.additional_properties.respond_to?(:adjacent_hpxml_id)
      surface.additionalProperties.setFeature('adjacentHpxmlID', hpxml_surface.additional_properties.adjacent_hpxml_id)
      surface.additionalProperties.setFeature('adjacentUnitNumber', hpxml_surface.additional_properties.adjacent_unit_number)
      surface.additionalProperties.setFeature('adjacentSpaceType', hpxml_surface.additional_properties.adjacent_space_type)
    end
    return surface
  end

  # For a given OpenStudio Surface, set the OpenStudio Space based on the adjacent interior location of an HPXML Surface.
  #
  # @param model [OpenStudio::Model::Model] OpenStudio Model object
  # @param spaces [Hash] Map of HPXML locations => OpenStudio Space objects
  # @param surface [OpenStudio::Model::Surface] an OpenStudio::Model::Surface object
  # @param hpxml_surface [HPXML::Wall or HPXML::Roof or HPXML::RimJoist or HPXML::FoundationWall or HPXML::Slab] any HPXML surface
  # @param hpxml_bldg [HPXML::Building] HPXML Building object representing an individual dwelling unit
  # @return [nil]
  def self.set_surface_interior(model, spaces, surface, hpxml_surface, hpxml_bldg)
    surface.setSpace(create_or_get_space(model, spaces, hpxml_surface.interior_adjacent_to, hpxml_bldg))
  end

  # For a given OpenStudio Surface, set either an outside boundary condition or adjacent OpenStudio Surface based on the adjacent exterior location of an HPXML Surface.
  #
  # @param model [OpenStudio::Model::Model] OpenStudio Model object
  # @param spaces [Hash] Map of HPXML locations => OpenStudio Space objects
  # @param surface [OpenStudio::Model::Surface] an OpenStudio::Model::Surface object
  # @param hpxml_surface [HPXML::Wall or HPXML::Roof or HPXML::RimJoist or HPXML::FoundationWall or HPXML::Slab] any HPXML surface
  # @param hpxml_bldg [HPXML::Building] HPXML Building object representing an individual dwelling unit
  # @param hpxml_header [HPXML::Header] HPXML Header object (one per HPXML file)
  # @return [nil]
  def self.set_surface_exterior(model, spaces, surface, hpxml_surface, hpxml_bldg, hpxml_header)
    return if hpxml_header.whole_sfa_or_mf_building_sim && hpxml_surface.additional_properties.respond_to?(:adjacent_hpxml_id)

    exterior_adjacent_to = hpxml_surface.exterior_adjacent_to
    is_adiabatic = hpxml_surface.is_adiabatic
    if [HPXML::LocationOutside, HPXML::LocationManufacturedHomeUnderBelly].include? exterior_adjacent_to
      surface.setOutsideBoundaryCondition(EPlus::BoundaryConditionOutdoors)
    elsif exterior_adjacent_to == HPXML::LocationGround
      surface.setOutsideBoundaryCondition(EPlus::BoundaryConditionFoundation)
    elsif is_adiabatic
      adjacent_space = get_space_from_location(exterior_adjacent_to, spaces)
      if HPXML::conditioned_locations_this_unit.include?(exterior_adjacent_to) && (not adjacent_space.nil?) && (adjacent_space != surface.space.get)
        # Surface between the conditioned space and a conditioned basement modeled as a separate space (e.g., the
        # floor over the conditioned basement); the two spaces exchange heat through it
        adjacent_surface = surface.createAdjacentSurface(adjacent_space).get
        adjacent_surface.additionalProperties.setFeature('SurfaceType', surface.additionalProperties.getFeatureAsString('SurfaceType').get)
      else
        surface.setOutsideBoundaryCondition(EPlus::BoundaryConditionAdiabatic)
      end
    elsif [HPXML::LocationOtherHeatedSpace, HPXML::LocationOtherMultifamilyBufferSpace,
           HPXML::LocationOtherNonFreezingSpace, HPXML::LocationOtherHousingUnit].include? exterior_adjacent_to
      set_surface_otherside_coefficients(surface, exterior_adjacent_to, model, spaces)
    else
      adjacent_surface = surface.createAdjacentSurface(create_or_get_space(model, spaces, exterior_adjacent_to, hpxml_bldg)).get
      adjacent_surface.additionalProperties.setFeature('SurfaceType', surface.additionalProperties.getFeatureAsString('SurfaceType').get)
    end
  end

  # Set its parent surface outside boundary condition, which will be also applied to subsurfaces through OS
  # The parent surface is entirely comprised of the subsurface.
  #
  # @param surface [OpenStudio::Model::Surface] an OpenStudio::Model::Surface object
  # @param spaces [Hash] Map of HPXML locations => OpenStudio Space objects
  # @param model [OpenStudio::Model::Model] OpenStudio Model object
  # @param hpxml_surface [HPXML::Wall or HPXML::Roof or HPXML::RimJoist or HPXML::FoundationWall or HPXML::Slab] any HPXML surface
  # @param hpxml_bldg [HPXML::Building] HPXML Building object representing an individual dwelling unit
  # @param hpxml_header [HPXML::Header] HPXML Header object (one per HPXML file)
  # @return [nil]
  def self.set_subsurface_exterior(surface, spaces, model, hpxml_surface, hpxml_bldg, hpxml_header)
    # Subsurface on foundation wall, set it to be adjacent to outdoors
    if hpxml_surface.exterior_adjacent_to == HPXML::LocationGround
      surface.setOutsideBoundaryCondition(EPlus::BoundaryConditionOutdoors)
    else
      set_surface_exterior(model, spaces, surface, hpxml_surface, hpxml_bldg, hpxml_header)
    end
  end

  # For a given OpenStudio Surface, set the Other Side Coefficients (based on space temperature schedule) and sun/wind exposure.
  #
  # @param surface [OpenStudio::Model::Surface] an OpenStudio::Model::Surface object
  # @param exterior_adjacent_to [String] Exterior adjacent to location (HPXML::LocationXXX)
  # @param model [OpenStudio::Model::Model] OpenStudio Model object
  # @param spaces [Hash] Map of HPXML locations => OpenStudio Space objects
  # @return [nil]
  def self.set_surface_otherside_coefficients(surface, exterior_adjacent_to, model, spaces)
    otherside_coeffs = nil
    model.getSurfacePropertyOtherSideCoefficientss.each do |c|
      next unless c.name.to_s == exterior_adjacent_to

      otherside_coeffs = c
    end
    if otherside_coeffs.nil?
      # Create E+ other side coefficient object
      otherside_coeffs = OpenStudio::Model::SurfacePropertyOtherSideCoefficients.new(model)
      otherside_coeffs.setName(exterior_adjacent_to)
      otherside_coeffs.setCombinedConvectiveRadiativeFilmCoefficient(UnitConversions.convert(1.0 / Material.AirFilmIndoorWall.rvalue, 'Btu/(hr*ft^2*F)', 'W/(m^2*K)'))
      # Schedule of space temperature, can be shared with water heater/ducts
      sch = get_space_temperature_schedule(model, exterior_adjacent_to, spaces)
      otherside_coeffs.setConstantTemperatureSchedule(sch)
    end
    surface.setSurfacePropertyOtherSideCoefficients(otherside_coeffs)
    surface.setSunExposure(EPlus::SurfaceSunExposureNo)
    surface.setWindExposure(EPlus::SurfaceWindExposureNo)
  end

  # Create outside boundary schedules to be actuated by EMS,
  # can be shared by any surface, duct adjacent to / located in those spaces.
  #
  # @param model [OpenStudio::Model::Model] OpenStudio Model object
  # @param location [String] The location of interest (HPXML::LocationXXX)
  # @param spaces [Hash] Map of HPXML locations => OpenStudio Space objects
  # @return [OpenStudio::Model::ScheduleConstant] OpenStudio ScheduleConstant object
  def self.get_space_temperature_schedule(model, location, spaces)
    # return if already exists
    model.getScheduleConstants.each do |sch|
      next unless sch.name.to_s == location

      return sch
    end

    sch = Model.add_schedule_constant(
      model,
      name: location,
      value: nil,
      limits: EPlus::ScheduleTypeLimitsTemperature
    )
    sch.additionalProperties.setFeature('ObjectType', location)

    space_values = get_temperature_scheduled_space_values(location)

    htg_weekday_setpoints, htg_weekend_setpoints = Defaults.get_heating_setpoint(HPXML::HVACControlTypeManual, @eri_version)
    if htg_weekday_setpoints.split(', ').uniq.size == 1 && htg_weekend_setpoints.split(', ').uniq.size == 1 && htg_weekday_setpoints.split(', ').uniq == htg_weekend_setpoints.split(', ').uniq
      default_htg_sp = htg_weekend_setpoints.split(', ').uniq[0].to_f # F
    else
      fail 'Unexpected heating setpoints.'
    end

    clg_weekday_setpoints, clg_weekend_setpoints = Defaults.get_cooling_setpoint(HPXML::HVACControlTypeManual, @eri_version)
    if clg_weekday_setpoints.split(', ').uniq.size == 1 && clg_weekend_setpoints.split(', ').uniq.size == 1 && clg_weekday_setpoints.split(', ').uniq == clg_weekend_setpoints.split(', ').uniq
      default_clg_sp = clg_weekend_setpoints.split(', ').uniq[0].to_f # F
    else
      fail 'Unexpected cooling setpoints.'
    end

    if location == HPXML::LocationOtherHeatedSpace
      if spaces[HPXML::LocationConditionedSpace].thermalZone.get.thermostatSetpointDualSetpoint.is_initialized
        # Create a sensor to get dynamic heating setpoint
        space_values[:temp_min] = model.getEnergyManagementSystemSensors.find { |s| s.additionalProperties.getFeatureAsString('ObjectType').to_s == Constants::ObjectTypeSensorIndoorHeatingSetpointTemp }
        space_values[:temp_min] = space_values[:temp_min].name.to_s
      else
        # No HVAC system; use the defaulted heating setpoint.
        space_values[:temp_min] = default_htg_sp # F
      end
    end

    # Sensors
    if space_values[:indoor_weight] > 0
      if not spaces[HPXML::LocationConditionedSpace].thermalZone.get.thermostatSetpointDualSetpoint.is_initialized
        # No HVAC system; use the average of defaulted heating/cooling setpoints.
        t_in_sensor = UnitConversions.convert((default_htg_sp + default_clg_sp) / 2.0, 'F', 'C')
      else
        t_in_sensor = model.getEnergyManagementSystemSensors.find { |s| s.additionalProperties.getFeatureAsString('ObjectType').to_s == Constants::ObjectTypeSensorIndoorAirDBTemp }.name
      end
    end

    if space_values[:outdoor_weight] > 0
      t_out_sensor = model.getEnergyManagementSystemSensors.find { |s| s.additionalProperties.getFeatureAsString('ObjectType').to_s == Constants::ObjectTypeSensorSiteOutdoorAirDBTemp }.name
    end

    if space_values[:ground_weight] > 0
      t_gnd_sensor = model.getEnergyManagementSystemSensors.find { |s| s.additionalProperties.getFeatureAsString('ObjectType').to_s == Constants::ObjectTypeSensorSiteGroundTemp }.name
    end

    actuator = Model.add_ems_actuator(
      name: "#{location} temp sch",
      model_object: sch,
      comp_type_and_control: EPlus::EMSActuatorScheduleConstantValue
    )

    # EMS to actuate schedule
    program = Model.add_ems_program(
      model,
      name: "#{location} Temperature Program"
    )
    program.addLine("Set #{actuator.name} = 0.0")
    if not t_in_sensor.nil?
      program.addLine("Set #{actuator.name} = #{actuator.name} + (#{t_in_sensor} * #{space_values[:indoor_weight]})")
    end
    if not t_out_sensor.nil?
      program.addLine("Set #{actuator.name} = #{actuator.name} + (#{t_out_sensor} * #{space_values[:outdoor_weight]})")
    end
    if not t_gnd_sensor.nil?
      program.addLine("Set #{actuator.name} = #{actuator.name} + (#{t_gnd_sensor} * #{space_values[:ground_weight]})")
    end
    if not space_values[:temp_min].nil?
      if space_values[:temp_min].is_a? String
        min_temp_c = space_values[:temp_min]
      else
        min_temp_c = UnitConversions.convert(space_values[:temp_min], 'F', 'C')
      end
      program.addLine("If #{actuator.name} < #{min_temp_c}")
      program.addLine("Set #{actuator.name} = #{min_temp_c}")
      program.addLine('EndIf')
    end

    Model.add_ems_program_calling_manager(
      model,
      name: "#{program.name} manager",
      calling_point: 'EndOfSystemTimestepAfterHVACReporting',
      ems_programs: [program]
    )

    return sch
  end

  # Returns an OS:Space, or temperature OS:Schedule for a MF space, or nil if outside
  # Should be called when the object's energy use is sensitive to ambient temperature
  # (e.g., water heaters, ducts, and refrigerators).
  #
  # @param location [String] The location of interest (HPXML::LocationXXX)
  # @param model [OpenStudio::Model::Model] OpenStudio Model object
  # @param spaces [Hash] Map of HPXML locations => OpenStudio Space objects
  # @return [OpenStudio::Model::Space or OpenStudio::Model::ScheduleConstant] OpenStudio Space or Schedule object
  def self.get_space_or_schedule_from_location(location, model, spaces)
    return if [HPXML::LocationOtherExterior,
               HPXML::LocationOutside,
               HPXML::LocationRoofDeck].include? location

    sch = nil
    space = nil
    if HPXML::scheduled_locations.include? location
      # if located in spaces where we don't model a thermal zone, create and return temperature schedule
      sch = get_space_temperature_schedule(model, location, spaces)
    else
      space = get_space_from_location(location, spaces)
    end

    return space, sch
  end

  # Returns an OS:Space, or nil if outside or a location with a scheduled temperature.
  # Should be called when the object's energy use is NOT sensitive to ambient temperature
  # (e.g., appliances).
  #
  # @param location [String] The location of interest (HPXML::LocationXXX)
  # @param spaces [Hash] Map of HPXML locations => OpenStudio Space objects
  # @return [OpenStudio::Model::Space] OpenStudio Space object
  def self.get_space_from_location(location, spaces)
    return if location == HPXML::LocationOutside
    return if HPXML::scheduled_locations.include? location

    # A conditioned basement w/o its own space is modeled as the conditioned space (see create_conditioned_spaces)
    location = HPXML::LocationConditionedSpace if HPXML::conditioned_below_grade_locations.include?(location) && spaces[location].nil?

    return spaces[location]
  end

  # Returns the conditioned OpenStudio Spaces (i.e., the conditioned space and any conditioned basement), each with
  # its fraction of the conditioned floor area and a name for an object added to it. Used to distribute loads that
  # aren't associated with a specific location (e.g., plug loads, interior lighting, occupants) across the conditioned
  # spaces by floor area. The object in the conditioned space retains the original name.
  #
  # @param spaces [Hash] Map of HPXML locations => OpenStudio Space objects
  # @param obj_name [String] Name for the OpenStudio object distributed across the conditioned spaces
  # @return [Array<Array>] List of [OpenStudio::Model::Space, fraction of conditioned floor area, OpenStudio object name]
  def self.get_conditioned_space_fractions(spaces, obj_name = nil)
    locations = HPXML::conditioned_locations_this_unit.select { |location| !spaces[location].nil? }
    cfas = locations.map { |location| spaces[location].floorArea }
    fail 'Conditioned spaces have no floor area; floor surfaces must be added first.' if cfas.sum <= 0

    return locations.zip(cfas).select { |_location, cfa| cfa > 0 }.map { |location, cfa|
      space_obj_name = (location == HPXML::LocationConditionedSpace) ? obj_name : "#{obj_name} #{spaces[location].name}"
      [spaces[location], cfa / cfas.sum, space_obj_name]
    }
  end

  # Calculates the minimum buffer distance that the parent surface
  # needs relative to the subsurface in order to prevent E+ warnings
  # about "Very small surface area".
  #
  # @param length [Double] length of the subsurface (m)
  # @param width [Double] width of the subsurface (m)
  # @return [Double] minimum needed buffer distance (m)
  def self.calculate_subsurface_parent_buffer(length, width)
    min_surface_area = 0.005 # m^2
    return 0.5 * (((length + width)**2 + 4.0 * min_surface_area)**0.5 - length - width)
  end

  # Creates the conditioned space and, if there's a conditioned basement, a separate conditioned basement space in the
  # same thermal zone (see create_space_and_zone). The conditioned basement is instead modeled as the conditioned space
  # (see get_space_from_location) if the latter would otherwise have no surfaces (e.g., a dwelling unit entirely within
  # a conditioned basement) or no floor area (e.g., the conditioned floor area only includes the basement floor).
  #
  # @param model [OpenStudio::Model::Model] OpenStudio Model object
  # @param spaces [Hash] Map of HPXML locations => OpenStudio Space objects
  # @param hpxml_bldg [HPXML::Building] HPXML Building object representing an individual dwelling unit
  # @return [nil]
  def self.create_conditioned_spaces(model, spaces, hpxml_bldg)
    create_space_and_zone(model, spaces, HPXML::LocationConditionedSpace, hpxml_bldg)
    return unless hpxml_bldg.has_location(HPXML::LocationBasementConditioned)
    return unless hpxml_bldg.has_location(HPXML::LocationConditionedSpace)

    bsmt_slab_area = hpxml_bldg.slabs.select { |slab| slab.interior_adjacent_to == HPXML::LocationBasementConditioned }.map { |slab| slab.area }.sum(0.0)
    return unless hpxml_bldg.building_construction.conditioned_floor_area - bsmt_slab_area > 1.0 # Allow some rounding

    create_space_and_zone(model, spaces, HPXML::LocationBasementConditioned, hpxml_bldg)
  end

  # For a provided HPXML Location, create an OpenStudio Space and Thermal Zone if the provided spaces hash doesn't already contain the OpenStudio Space.
  # Otherwise, return the already-created OpenStudio Space for the provided HPXML Location.
  #
  # @param model [OpenStudio::Model::Model] OpenStudio Model object
  # @param spaces [Hash] Map of HPXML locations => OpenStudio Space objects
  # @param location [String] The location of interest (HPXML::LocationXXX)
  # @param hpxml_bldg [HPXML::Building] HPXML Building object representing an individual dwelling unit
  # @return [OpenStudio::Model::Space] the OpenStudio::Model::Space object corresponding to HPXML::LocationXXX
  def self.create_or_get_space(model, spaces, location, hpxml_bldg)
    space = get_space_from_location(location, spaces)
    return space unless space.nil?

    create_space_and_zone(model, spaces, location, hpxml_bldg)
    return spaces[location]
  end
end
