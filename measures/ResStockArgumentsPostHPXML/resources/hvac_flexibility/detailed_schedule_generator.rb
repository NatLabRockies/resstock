# frozen_string_literal: true

require 'openstudio'
require_relative '../../../../resources/hpxml-measures/HPXMLtoOpenStudio/resources/meta_measure'
require_relative '../../../../resources/hpxml-measures/HPXMLtoOpenStudio/resources/constants'
require 'openstudio'
require 'pathname'
require 'oga'
require 'json'

Dir["#{File.dirname(__FILE__)}/../../../../resources/hpxml-measures/BuildResidentialScheduleFile/resources/*.rb"].each do |resource_file|
  require resource_file
end
Dir["#{File.dirname(__FILE__)}/../../../../resources/hpxml-measures/HPXMLtoOpenStudio/resources/*.rb"].each do |resource_file|
  next if resource_file.include? 'minitest_helper.rb'

  require resource_file
end

class HVACScheduleGenerator
  def initialize(hpxml, hpxml_bldg, hpxml_path, runner, weather)
    @hpxml_path = hpxml_path
    @hpxml = hpxml
    @hpxml_bldg = hpxml_bldg
    @runner = runner
    @weather = weather
    @sim_year = Location.get_sim_calendar_year(@hpxml.header.sim_calendar_year, @weather)
    @total_days_in_year = Calendar.num_days_in_year(@sim_year)
    @sim_start_day = DateTime.new(@sim_year, 1, 1)
    @minutes_per_step = @hpxml.header.timestep
    @steps_in_day = 24 * 60 / @minutes_per_step
  end

  def get_heating_cooling_setpoint_schedule
    @runner.registerInfo("Creating heating and cooling setpoint schedules for building #{@hpxml_path}")
    clg_weekday_setpoints, clg_weekend_setpoints, htg_weekday_setpoints, htg_weekend_setpoints = get_heating_cooling_weekday_weekend_setpoints

    heating_setpoint = []
    cooling_setpoint = []

    @total_days_in_year.times do |day|
      today = @sim_start_day + day
      day_of_week = today.wday
      if [0, 6].include?(day_of_week)
        heating_setpoint_sch = htg_weekend_setpoints
        cooling_setpoint_sch = clg_weekend_setpoints
      else
        heating_setpoint_sch = htg_weekday_setpoints
        cooling_setpoint_sch = clg_weekday_setpoints
      end
      @steps_in_day.times do |step|
        hour = (step * @minutes_per_step) / 60
        heating_setpoint << heating_setpoint_sch[day][hour]
        cooling_setpoint << cooling_setpoint_sch[day][hour]
      end
    end
    return { heating_setpoint: heating_setpoint, cooling_setpoint: cooling_setpoint }
  end

  def c2f(setpoint_sch)
    return setpoint_sch.map { |i| i.map { |j| UnitConversions.convert(j, 'C', 'F') } }
  end

  # The setpoint schedules generated here are written to the detailed schedule file, which causes
  # HPXMLtoOpenStudio to ignore the HPXML setpoints. So we get the same setpoints that HPXMLtoOpenStudio
  # would otherwise use (e.g., incl. the ceiling fan cooling setpoint offset).
  def get_heating_cooling_weekday_weekend_setpoints
    schedules_paths = @hpxml_bldg.header.schedules_filepaths.map do |schedules_path|
      Pathname.new(schedules_path).absolute? ? schedules_path : File.join(File.dirname(@hpxml_path), schedules_path)
    end
    schedules_file = SchedulesFile.new(schedules_paths: schedules_paths,
                                       year: @sim_year,
                                       unavailable_periods: @hpxml.header.unavailable_periods,
                                       output_path: nil)
    htg_weekday_setpoints, htg_weekend_setpoints, clg_weekday_setpoints, clg_weekend_setpoints = HVAC.get_setpoints(@runner, @weather, @hpxml_bldg, @hpxml.header, schedules_file)
    return [c2f(clg_weekday_setpoints), c2f(clg_weekend_setpoints), c2f(htg_weekday_setpoints), c2f(htg_weekend_setpoints)]
  end

  def main(hpxml_path)
    hpxml = HPXML.new(hpxml_path: hpxml_path)
    _ = SchedulesFile.new(schedules_paths: hpxml.buildings[0].header.schedules_filepaths,
                          year: @year,
                          output_path: @tmp_schedule_file_path)
  end
end
