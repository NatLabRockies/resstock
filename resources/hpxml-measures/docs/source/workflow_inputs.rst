.. _workflow_inputs:

Workflow Inputs
===============

OpenStudio-HPXML inputs are described below.

HPXML Software Info
-------------------

High-level simulation inputs are entered in ``/HPXML/SoftwareInfo``.

.. _hpxml_simulation_control:

HPXML Simulation Control
************************

EnergyPlus simulation controls are entered in ``/HPXML/SoftwareInfo/extension/SimulationControl``.

  ============================  =======  =======  ===============================  ========  =========================================  =====================================
  Element                       Type     Units    Constraints                      Required  Default                                    Notes
  ============================  =======  =======  ===============================  ========  =========================================  =====================================
  ``Timestep``                  integer  minutes  See [#simctl_timestep]_          No        60 (1 hour)                                Timestep
  ``BeginMonth``                integer           >= 1, <= 12 [#simctl_beginmon]_  No        1 (January)                                Run period start date
  ``BeginDayOfMonth``           integer           >= 1, <= 31                      No        1                                          Run period start date
  ``EndMonth``                  integer           >= 1, <= 12                      No        12 (December)                              Run period end date
  ``EndDayOfMonth``             integer           >= 1, <= 31                      No        31                                         Run period end date
  ``CalendarYear``              integer           >= 1600 [#simctl_calyear]_       No        2007 (for TMY weather) [#simctl_calyear]_  Calendar year (for start day of week)
  ``AdvancedResearchFeatures``  element                                            No        <none>                                     Features used for advanced research modeling
  ============================  =======  =======  ===============================  ========  =========================================  =====================================

  .. [#simctl_timestep] Timestep choices are 60, 30, 20, 15, 12, 10, 6, 5, 4, 3, 2, and 1.
                        Choice of timestep can have a significant impact on the speed of the EnergyPlus simulation.
  .. [#simctl_beginmon] BeginMonth/BeginDayOfMonth date must occur before EndMonth/EndDayOfMonth date (e.g., a run period from 10/1 to 3/31 is invalid).
                        If either BeginMonth or BeginDayOfMonth is provided, both must be provided; likewise for EndMonth and EndDayOfMonth.
  .. [#simctl_calyear] If a leap year is specified (e.g., 2008), the EPW weather file must contain 8784 hours.
                       CalendarYear only applies to TMY (Typical Meteorological Year) weather. For AMY (Actual Meteorological Year) weather, the AMY year will be used regardless of what is specified.

To enable advanced research features, additional information is entered in ``/HPXML/SoftwareInfo/extension/SimulationControl/AdvancedResearchFeatures``.

These features may require shorter timesteps, allow more sophisticated simulation control, and/or impact simulation runtime.

  =============================================  =======  ======  ========================  ========  ========================  ========================================================
  Element                                        Type     Units   Constraints               Required  Default                   Notes
  =============================================  =======  ======  ========================  ========  ========================  ========================================================
  ``TemperatureCapacitanceMultiplier``           double           > 0                       No        7.0 [#simctl_capmult]_    Multiplier on air heat capacitance
  ``OnOffThermostatDeadbandTemperature``         double   F       > 0 [#simctl_deadband]_   No        <none>                    Temperature difference between cut-in and cut-out temperature for HVAC operation
  ``LatentDegradationModel/Enabled``             boolean                                    No        false                     Whether to use the latent degradation model for cooling systems [#simctl_enabled]_
  ``LatentDegradationModel/HVACBlowerOffDelay``  double   sec     >= 0                      No        See [#simctl_bloweroff]_  HVAC blower-off delay when using the latent degradation model
  ``HeatPumpBackupCapacityIncrement``            double   Btu/hr  > 0 [#simctl_bkupincr]_   No        <none>                    Capacity increment of multi-stage heat pump backup systems
  ``GroundToAirHeatPumpModelType``               string           See [#simctl_gshpmodel]_  No        standard                  Ground-to-air heat pump system model type
  =============================================  =======  ======  ========================  ========  ========================  ========================================================

  .. [#simctl_capmult] TemperatureCapacitanceMultiplier affects the transient calculation of indoor air temperatures.
                       Values greater than 1.0 have the effect of smoothing or damping the rate of change in the indoor air temperature from timestep to timestep.
                       This heat capacitance effect is modeled on top of any other individual mass inputs (e.g., furniture mass, partition wall mass, interior drywall, etc.) in the HPXML.
                       The default value of 7 is an average value found in the literature when calibrating timeseries EnergyPlus indoor temperatures to field data.
  .. [#simctl_deadband] OnOffThermostatDeadbandTemperature is currently only allowed with a 1 minute timestep.
                        Currently only supports homes with at most one cooling system (including heat pumps) serving 100% of the cooling load and at most one heating system (including heat pumps) serving 100% of the heating load (i.e., FractionHeatLoadServed and FractionCoolLoadServed are 1.0).
                        Applies to single speed and two speed AC/ASHP only.
                        An on/off thermostat deadband temperature is applied to both heating and cooling.
                        Typical values are between 2-4 F, with actual values being specific to the thermostat installed.
                        Note that thermostat deadbands are two sided.
                        As an example, if you had a heating setpoint of 71 F and a 2 F deadband, the heating equipment will turn on when the space temperature hits 70 F and off when it hits 72 F.
                        When this feature is enabled, the model will also explicitly model cycling, such that it will take several minutes for the HVAC to reach full capacity for single and two speed AC/ASHP systems, and time-based realistic staging (stay at low speed for 5 minutes before transitioning to the higher stage, and stay at high speed until cut-out deadband temperature is reached) for two speed AC/ASHP systems.
                        This feature should only be used if detailed power profiles and loads are required.
                        Common use cases for this feature are when modeling advanced controls, such as a Home Energy Management System, or if performing co-simulation with a grid model.
  .. [#simctl_enabled] The latent degradation model for cooling systems is suggested when running simulations where latent load or dehumidifier energy use is of interest.
                       This model accounts for latent removal during coil start-up, and moisture re-introduced to the conditioned space during the blower-off delay (forced evaporation) and during the remaining off cycle time after the blower shuts off (natural evaporation).
                       It currently applies to central air conditioners and central air source heat pumps only.
                       See `Understanding the Dehumidification Performance of Air-Conditioning Equipment at Part-Load Conditions <https://www.osti.gov/biblio/881342>`_ for more information.
  .. [#simctl_bloweroff] When the latent degradation model is enabled, the HVAC blower-off delay defaults to 45 seconds.
  .. [#simctl_bkupincr] HeatPumpBackupCapacityIncrement is currently only allowed with a 1 minute timestep.
                        It allows modeling multi-stage electric heat pump backup with time-based staging.
                        If not provided, the heat pump backup is modeled with a single stage.
  .. [#simctl_gshpmodel] Only GroundToAirHeatPumpModelType choice is "standard"; "experimental", a model intended to better account for coil staging, is under development and currently disabled.

.. _hpxml_emissions_scenarios:

HPXML Emissions Scenarios
*************************

One or more emissions scenarios can be entered as an ``/HPXML/SoftwareInfo/extension/EmissionsScenarios/EmissionsScenario``.
If not entered, emissions will not be calculated.

  ===================  =======  =====  =================  ===================  =======  ========================================================
  Element              Type     Units  Constraints        Required             Default  Notes
  ===================  =======  =====  =================  ===================  =======  ========================================================
  ``Name``             string                             Yes                           Name of the scenario (which shows up in the output file)
  ``EmissionsType``    string          See [#emis_type]_  Yes                           Type of emissions (e.g., CO2e)
  ``EmissionsFactor``  element                            See [#emis_factor]_           Emissions factor(s) for a given fuel type; multiple are allowed
  ===================  =======  =====  =================  ===================  =======  ========================================================

  .. [#emis_type] EmissionsType can be anything. But if certain values are provided (e.g., "CO2e"), then some emissions factors can be defaulted as described further below.
  .. [#emis_factor] EmissionsFactor is required for electricity and optional for all non-electric fuel types.

See :ref:`annual_outputs` and :ref:`timeseries_outputs` for descriptions of how the calculated emissions appear in the output files.

Electricity Emissions
~~~~~~~~~~~~~~~~~~~~~

For each scenario, electricity emissions factors must be entered as an ``/HPXML/SoftwareInfo/extension/EmissionsScenarios/EmissionsScenario/EmissionsFactor``.

  =================================  ================  =====  ======================  ========  =======  ============================================================
  Element                            Type              Units  Constraints             Required  Default  Notes
  =================================  ================  =====  ======================  ========  =======  ============================================================
  ``FuelType``                       string                   electricity             Yes                Emissions factor fuel type
  ``Units``                          string                   See [#elecemis_units]_  Yes                Emissions factor units
  ``Value`` or ``ScheduleFilePath``  double or string         See [#elecemis_value]_  Yes                Emissions factor annual value or schedule file with hourly values
  =================================  ================  =====  ======================  ========  =======  ============================================================

  .. [#elecemis_units] Units choices are "lb/MWh" and "kg/MWh".
  .. [#elecemis_value] ScheduleFilePath must point to a CSV file with 8760 numeric hourly values.
                       Sources of electricity emissions data include `NLR's Cambium database <https://www.nlr.gov/analysis/cambium>`_ and `EPA's eGRID <https://www.epa.gov/egrid>`_.

If an electricity schedule file is used, additional information can be entered in the ``/HPXML/SoftwareInfo/extension/EmissionsScenarios/EmissionsScenario/EmissionsFactor``.

  ======================  =======  =====  ===========  ========  =======  ==============================================
  Element                 Type     Units  Constraints  Required  Default  Notes
  ======================  =======  =====  ===========  ========  =======  ==============================================
  ``NumberofHeaderRows``  integer  #      >= 0         No        0        Number of header rows in the schedule file
  ``ColumnNumber``        integer  #      >= 1         No        1        Column number of the data in the schedule file
  ======================  =======  =====  ===========  ========  =======  ==============================================

Fuel Emissions
~~~~~~~~~~~~~~

For each scenario, fuel emissions factors can be optionally entered as an ``/HPXML/SoftwareInfo/extension/EmissionsScenarios/EmissionsScenario/EmissionsFactor``.

  ============  ======  =====  =========================  ========  =======  =============================
  Element       Type    Units  Constraints                Required  Default  Notes
  ============  ======  =====  =========================  ========  =======  =============================
  ``FuelType``  string         See [#fuelemis_fueltype]_  Yes                Emissions factor fuel type
  ``Units``     string         See [#fuelemis_units]_     Yes                Emissions factor units
  ``Value``     double                                    Yes                Emissions factor annual value
  ============  ======  =====  =========================  ========  =======  =============================

  .. [#fuelemis_fueltype] FuelType choices are "natural gas", "propane", "fuel oil", "coal", "wood", and "wood pellets".
  .. [#fuelemis_units] Units choices are "lb/MBtu" and "kg/MBtu" (million Btu).

Default Values
~~~~~~~~~~~~~~

If EmissionsType is "CO2e", "NOx" or "SO2" and a given fuel's emissions factor is not entered, they will be defaulted as follows.

  ============  ==============  =============  =============
  Fuel Type     CO2e [lb/MBtu]  NOx [lb/MBtu]  SO2 [lb/MBtu]
  ============  ==============  =============  =============
  natural gas   147.3           0.0922         0.0006
  propane       177.8           0.1421         0.0002
  fuel oil      195.9           0.1300         0.0015
  coal          --              --             --
  wood          --              --             --
  wood pellets  --              --             --
  ============  ==============  =============  =============

Default values in lb/MBtu (million Btu) are from `ANSI/RESNET/ICC 301-2025 Table 701.2.2.2.1.2 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-7-certification-and-labeling#RESNET3012025V1.0_Ch07_Sec701.2.2.2.1.2>`_ and include both combustion and pre-combustion (e.g., methane leakage for natural gas) emissions.

If no default value is available, a warning will be issued.

.. _hpxml_utility_bill_scenarios:

HPXML Utility Bill Scenarios
****************************

One or more utility bill scenarios can be entered as an ``/HPXML/SoftwareInfo/extension/UtilityBillScenarios/UtilityBillScenario``.
If not entered, utility bills will not be calculated.

  ==================  =======  =====  ===========  ========  =======  ========================================================
  Element             Type     Units  Constraints  Required  Default  Notes
  ==================  =======  =====  ===========  ========  =======  ========================================================
  ``Name``            string                       Yes                Name of the scenario (which shows up in the output file)
  ``UtilityRate``     element                      No                 Utility rate(s) for a given fuel type; multiple are allowed
  ``PVCompensation``  element                      No                 PV compensation information
  ==================  =======  =====  ===========  ========  =======  ========================================================

See :ref:`bill_outputs` for a description of how the calculated utility bills appear in the output files.

.. _electricity_rates:

Electricity Rates
~~~~~~~~~~~~~~~~~

For each scenario, electricity rates can be optionally entered as an ``/HPXML/SoftwareInfo/extension/UtilityBillScenarios/UtilityBillScenario/UtilityRate``.
Electricity rates can be entered using Simple inputs or Detailed inputs.

**Simple**

For simple utility rate structures, inputs can be entered using a fixed charge and a marginal rate.

  ================  ======  =======  ===========  ========  =========================  ====================
  Element           Type    Units    Constraints  Required  Default                    Notes
  ================  ======  =======  ===========  ========  =========================  ====================
  ``FuelType``      string           electricity  Yes                                  Fuel type
  ``FixedCharge``   double  $/month  >= 0         No        12.0                       Monthly fixed charge [#elecrate_fixedchg]_
  ``MarginalRate``  double  $/kWh    >= 0         No        See [#elecrate_marginal]_  Marginal flat rate
  ================  ======  =======  ===========  ========  =========================  ====================

  .. [#elecrate_fixedchg] If running :ref:`bldg_type_whole_mf_buildings`, the fixed charge will apply to every dwelling unit in the building.
  .. [#elecrate_marginal] If MarginalRate not provided, it defaults to state-level value based on EIA SEDS data, available at ``ReportUtilityBills/resources/simple_rates/eia_fuel_rates_by_state.csv``.

**Detailed**

For detailed utility rate structures, inputs can be entered using a tariff JSON file.

  ==================  ======  =====  ===========  ========  =======  =============================
  Element             Type    Units  Constraints  Required  Default  Notes
  ==================  ======  =====  ===========  ========  =======  =============================
  ``FuelType``        string         electricity  Yes                Fuel type
  ``TariffFilePath``  string                      Yes                Path to tariff JSON file [#elecrate_tariff]_
  ==================  ======  =====  ===========  ========  =======  =============================

  .. [#elecrate_tariff] TariffFilePath must point to a JSON file with utility rate structure information.
                        Tariff files can describe flat, tiered, time-of-use, tiered time-of-use, or real-time pricing rates.
                        Sources of tariff files include `OpenEI's U.S. Utility Rate Database (URDB) <https://openei.org/wiki/Utility_Rate_Database>`_;
                        a large set of residential OpenEI URDB rates for U.S. utilities are included at ``ReportUtilityBills/resources/detailed_rates/openei_rates.zip``.
                        Additional sample tariff files can be found in ``ReportUtilityBills/resources/detailed_rates``.
                        Tariff files are formatted based on `OpenEI API version 7 <https://openei.org/services/doc/rest/util_rates/?version=7#response-fields>`_.
                        Detailed utility bills are only calculated for a full annual run period (1/1 to 12/31), and are not currently supported for :ref:`bldg_type_whole_mf_buildings` or when NumberofUnits is greater than 1 (see :ref:`building_construction`).

Fuel Rates
~~~~~~~~~~

For each scenario, fuel rates can be optionally entered as an ``/HPXML/SoftwareInfo/extension/UtilityBillScenarios/UtilityBillScenario/UtilityRate``.

  ================  ======  =========================  =========================  ========  =========================  ====================
  Element           Type    Units                      Constraints                Required  Default                    Notes
  ================  ======  =========================  =========================  ========  =========================  ====================
  ``FuelType``      string                             See [#fuelrate_fueltype]_  Yes                                  Fuel type
  ``FixedCharge``   double  $/month                    >= 0                       No        See [#fuelrate_fixedchg]_  Monthly fixed charge
  ``MarginalRate``  double  See [#fuelrate_marginal]_  >= 0                       No        See [#fuelrate_marginal]_  Marginal flat rate
  ================  ======  =========================  =========================  ========  =========================  ====================

  .. [#fuelrate_fueltype] FuelType choices are "natural gas", "propane", "fuel oil", "coal", "wood", and "wood pellets".
  .. [#fuelrate_fixedchg] FixedCharge defaults to $12/month for natural gas and $0/month for other fuels.
  .. [#fuelrate_marginal] MarginalRate units are $/therm for natural gas, $/gallon for propane and fuel oil, and $/kBtu for other fuels.
                          If not provided, it defaults to state-level value based on EIA SEDS data, available at ``ReportUtilityBills/resources/simple_rates/eia_fuel_rates_by_state.csv``.

PV Compensation
~~~~~~~~~~~~~~~

For each scenario, PV compensation information can be optionally entered in ``/HPXML/SoftwareInfo/extension/UtilityBillScenarios/UtilityBillScenario/PVCompensation``.
If PVCompensation is not entered, net-metering (with the default values below) is assumed.

  =======================================================  =======  =====  ===========  ========  =======  ==============================
  Element                                                  Type     Units  Constraints  Required  Default  Notes
  =======================================================  =======  =====  ===========  ========  =======  ==============================
  ``CompensationType[NetMetering | FeedInTariff]``         element                      Yes                PV compensation type
  ``MonthlyGridConnectionFee[Units="$/kW" or "$"]/Value``  double                       No        0        PV monthly grid connection fee
  =======================================================  =======  =====  ===========  ========  =======  ==============================

**Net-Metering**

If the PV compensation type is net-metering, additional information can be entered in ``/HPXML/SoftwareInfo/extension/UtilityBillScenarios/UtilityBillScenario/PVCompensation/CompensationType/NetMetering``.

  ================================  ======  =====  =======================  ======================  ==============  =======================================================
  Element                           Type    Units  Constraints              Required                Default         Notes
  ================================  ======  =====  =======================  ======================  ==============  =======================================================
  ``AnnualExcessSellbackRateType``  string         See [#pvcomp_selltype]_  No                      User-Specified  Net metering annual excess sellback rate type
  ``AnnualExcessSellbackRate``      double  $/kWh  >= 0                     No [#pvcomp_sellrate]_  0.03            User-specified net metering annual excess sellback rate
  ================================  ======  =====  =======================  ======================  ==============  =======================================================

  .. [#pvcomp_selltype] AnnualExcessSellbackRateType choices are "User-Specified" and "Retail Electricity Cost".
                        When annual PV production exceeds the annual building electricity consumption, this rate, which is often significantly below the retail rate, determines the value of the excess electricity sold back to the utility.
                        This may happen to offset gas consumption, for example.
  .. [#pvcomp_sellrate] AnnualExcessSellbackRate is only used when AnnualExcessSellbackRateType="User-Specified".
                        Since modeled electricity consumption will not change from one year to the next, "indefinite rollover" of annual excess generation credit is best approximated by setting "User-Specified" and entering a rate of zero.

**Feed-in Tariff**

If the PV compensation type is feed-in tariff, additional information can be entered in ``/HPXML/SoftwareInfo/extension/UtilityBillScenarios/UtilityBillScenario/PVCompensation/CompensationType/FeedInTariff``.

  ====================  ======  =====  ===========  ========  =======  ========================
  Element               Type    Units  Constraints  Required  Default  Notes
  ====================  ======  =====  ===========  ========  =======  ========================
  ``FeedInTariffRate``  double  $/kWh  >= 0         No        0.12     Feed-in tariff rate [#pvcomp_feedin]_
  ====================  ======  =====  ===========  ========  =======  ========================

  .. [#pvcomp_feedin] FeedInTariffRate applies to full (not excess) PV production.
                      Some utilities/regions may have a feed-in tariff policy where compensation occurs for *excess* PV production (i.e., PV-generated electricity sent to the grid that is not immediately consumed by the building), rather than *full* PV production.
                      OpenStudio-HPXML is currently unable to calculate utility bills for such a feed-in tariff policy.

HPXML Unavailable Periods
*************************

One or more unavailable periods (e.g., vacancies, power outages) can be entered as an ``/HPXML/SoftwareInfo/extension/UnavailablePeriods/UnavailablePeriod``.
If not entered, the simulation will not include unavailable periods.

  ======================  =======  =====  =======================  ========  ================  ===========
  Element                 Type     Units  Constraints              Required  Default           Notes
  ======================  =======  =====  =======================  ========  ================  ===========
  ``ColumnName``          string                                   Yes                         Column name associated with unavailable_periods.csv below
  ``BeginMonth``          integer         >= 1, <= 12              Yes                         Begin month
  ``BeginDayOfMonth``     integer         >= 1, <= 31              Yes                         Begin day
  ``BeginHourOfDay``      integer         >= 0, <= 23              No        0                 Begin hour [#unavail_beginhour]_
  ``EndMonth``            integer         >= 1, <= 12              Yes                         End month
  ``EndDayOfMonth``       integer         >= 1, <= 31              Yes                         End day
  ``EndHourOfDay``        integer         >= 1, <= 24              No        24                End hour [#unavail_endhour]_
  ``NaturalVentilation``  string          See [#unavail_natvent]_  No        regular schedule  Natural ventilation availability
  ======================  =======  =====  =======================  ========  ================  ===========

  .. [#unavail_beginhour] The hour when the unavailable period begins (i.e., hour 0 = 12am, hour 23 = 11pm).
  .. [#unavail_endhour] The hour when the unavailable period ends (i.e., hour 1 = 1am, hour 24 = 12am midnight of next day).
  .. [#unavail_natvent] NaturalVentilation choices are "regular schedule", "always available", or "always unavailable".

See the table below to understand which components are affected by an unavailable period with a given ``ColumnName``.
You can create an additional column in the CSV file to define another unavailable period type.

.. csv-table::
   :file: ../../HPXMLtoOpenStudio/resources/data/unavailable_periods.csv
   :header-rows: 1

.. warning::

  It is not possible to eliminate all DHW energy use (e.g. water heater parasitics) in EnergyPlus during an unavailable period.

.. _hpxml_electric_panel_calculations:

HPXML Electric Panel Calculations
*********************************

To enable electric panel load calculations, one or more calculation types (e.g., 2023 NEC 220.83) can be entered in ``/HPXML/SoftwareInfo/extension/ElectricPanelLoadCalculations/ServiceFeeders``.
If not entered, electric panel loads will not be calculated.
Load calculations are only performed (and reported) for dwelling units that have an electric panel defined; see :ref:`hpxml_electric_panels`.
These calculations are currently considered experimental research features.

  ========  ======  =====  ======================  ========  =======  ===========
  Element   Type    Units  Constraints             Required  Default  Notes
  ========  ======  =====  ======================  ========  =======  ===========
  ``Type``  string         See [#panelcalc_type]_  Yes                Electric panel calculation vintage/method; multiple are allowed
  ========  ======  =====  ======================  ========  =======  ===========

  .. [#panelcalc_type] Type choices are "2023 Existing Dwelling Load-Based" and "2023 Existing Dwelling Meter-Based", and are described as follows:

                       \- **2023 Existing Dwelling Load-Based**: Using a load summing method based on Section 220.83 of the 2023 National Electrical Code.

                       \- **2023 Existing Dwelling Meter-Based**: Using a maximum demand method based on Section 220.87 of the 2023 National Electrical Code.

                       If running :ref:`bldg_type_whole_mf_buildings`, load calculations will be performed on each individual dwelling unit and then summed across units of the building.

See :ref:`panel_outputs` for descriptions of how calculated loads appear in the output files.

The electric panel baseline peak power is entered in ``/HPXML/Building/BuildingDetails/BuildingSummary/extension``.

  ==================================  ======  =====  ===========  ==========================  =======  ===========
  Element                             Type    Units  Constraints  Required                    Default  Notes
  ==================================  ======  =====  ===========  ==========================  =======  ===========
  ``ElectricPanelBaselinePeakPower``  double  W      > 0          See [#panelcalc_basepeak]_           Used for meter-based load calculations
  ==================================  ======  =====  ===========  ==========================  =======  ===========

  .. [#panelcalc_basepeak] ElectricPanelBaselinePeakPower is required if a meter-based load calculation type is specified and the dwelling unit has an electric panel.

.. _hpxml_building:

HPXML Building
--------------

OpenStudio-HPXML can be used to model either individual residential :ref:`bldg_type_dwelling_units` or :ref:`bldg_type_whole_mf_buildings`.

In either case, each residential dwelling unit is entered as a ``/HPXML/Building``.

  ==============  ====  =====  ===========  ========  =======  =================
  Element         Type  Units  Constraints  Required  Default  Notes
  ==============  ====  =====  ===========  ========  =======  =================
  ``BuildingID``  id                        Yes                Unique identifier
  ==============  ====  =====  ===========  ========  =======  =================

.. _bldg_type_dwelling_units:

Dwelling Units
**************

OpenStudio-HPXML can model individual residential dwelling units -- either a single-family detached (SFD) building, or a single unit of a single-family attached (SFA) or multifamily (MF) building.
This approach:

- Is required/desired for certain applications (e.g., a Home Energy Score or an Energy Rating Index calculation).
- Improves runtime speed by being able to simulate individual units in parallel (as opposed to simulating the entire building).

For these simulations:

- Surfaces can be defined adjacent to generic SFA/MF spaces (e.g., "other housing unit" or "other multifamily buffer space") with assumed temperature profiles (see :ref:`hpxml_locations`).
- Various building components (e.g., ducts, water heaters, appliances) can be located in these SFA/MF spaces.
- Shared systems (HVAC, water heating, mechanical ventilation, etc.) serving multiple dwelling units can be defined, in which these systems are approximated as individual systems with efficiency adjustments to estimate the energy use attributed to the unit.
- Energy use attributed only to the dwelling unit is calculated.

.. _bldg_type_whole_mf_buildings:

Whole SFA/MF Buildings
**********************

Alternatively, OpenStudio-HPXML can model whole SFA/MF buildings in a single combined simulation.

Modeling a whole SFA/MF building is defined in ``/HPXML/SoftwareInfo/extension``.

  ==================================  =======  =====  ===========  ========  =======  ========================================================
  Element                             Type     Units  Constraints  Required  Default  Notes
  ==================================  =======  =====  ===========  ========  =======  ========================================================
  ``WholeSFAorMFBuildingSimulation``  boolean                      No        false    Whether to run an individual dwelling unit or whole building for SFA/MF [#wholemf_wholebldg]_
  ==================================  =======  =====  ===========  ========  =======  ========================================================

  .. [#wholemf_wholebldg] When WholeSFAorMFBuildingSimulation is false and the HPXML contains multiple ``Building`` elements, you must tell OpenStudio-HPXML which ``Building`` to run as described in the :ref:`basic_run` usage instructions.

For these simulations:

- An HPXML file with multiple ``Building`` elements is used, where each ``Building`` represents an individual dwelling unit. See the ``base-bldgtype-mf-whole-building.xml`` sample file for an example.
- Unit multipliers (using the ``NumberofUnits`` element; see :ref:`building_construction`) can be specified to model *unique* dwelling units, rather than *all* dwelling units, reducing simulation runtime.
- Inter-unit heat transfer can be modeled by using the ``SystemIdentifier/@sameas`` attribute on a wall, foundation wall, rim joist, or floor that points to the other corresponding surface. For example, the wall of the second dwelling unit may reference a wall of the first dwelling unit. When the ``@sameas`` attribute is used, no other properties should be specified for that surface. See the ``base-bldgtype-mf-whole-building-inter-unit-heat-transfer.xml`` sample file for an example.
- Adjacent SFA/MF common spaces are still modeled using assumed temperature profiles, not as separate thermal zones. This may change in the future. (As a workaround, common spaces can be modeled as separate thermal zones by describing them as separate dwelling units -- i.e., ``Building`` elements -- and describing them as "conditioned space" or "basement - conditioned". Each common space can then be described with the full detail allowed for dwelling units -- i.e., HVAC systems, infiltration, lighting, plug loads, etc. Inter-unit heat transfer, particularly between common space units and dwelling units, should be specified as described above. See the ``base-bldgtype-mf-whole-building-common-spaces.xml`` sample file for an example.)
- Shared systems are still modeled as individual systems, not shared systems connected to multiple dwelling unit. This may change in the future.
- Energy use for the entire building is calculated; you cannot get energy use for individual dwelling units. This may change in the future.

Notes/caveats about this approach:

- Some inputs (e.g., EPW location or ground conductivity) cannot vary across ``Building`` elements.
- :ref:`hpxml_utility_bill_scenarios` using *detailed* :ref:`electricity_rates` are not supported.

.. _building_site:

HPXML Building Site
-------------------

Building site information can be entered in ``/HPXML/Building/Site``.

  ============================  =======  =====  ========================  ========================  ==========================  ===============
  Element                       Type     Units  Constraints               Required                  Default                     Notes
  ============================  =======  =====  ========================  ========================  ==========================  ===============
  ``SiteID``                    id                                        Yes                                                   Unique identifier
  ``Address/CityMunicipality``  string                                    No                        See [#bldgsite_city]_       Address city/municipality
  ``Address/StateCode``         string                                    No                        See [#bldgsite_statecode]_  Address state/territory
  ``Address/ZipCode``           string          See [#bldgsite_zipcode]_  See [#bldgsite_zipcode]_                              Address ZIP Code
  ``GeoLocation/Latitude``      double   deg    >= -90, <= 90             No                        See [#bldgsite_latitude]_   Site latitude (negative for southern hemisphere)
  ``GeoLocation/Longitude``     double   deg    >= -180, <= 180           No                        See [#bldgsite_longitude]_  Site longitude (negative for western hemisphere)
  ``Elevation``                 double   ft                               No                        See [#bldgsite_elevation]_  Site elevation
  ``TimeZone/UTCOffset``        double          >= -12, <= 14             No                        See [#bldgsite_utcoffset]_  Difference in decimal hours between the home's time zone and UTC
  ``TimeZone/DSTObserved``      boolean                                   No                        See [#bldgsite_dstobs]_     Daylight saving time observed?
  ============================  =======  =====  ========================  ========================  ==========================  ===============

  .. [#bldgsite_city] If CityMunicipality not provided, defaults to using the ZipCode mapping found at ``HPXMLtoOpenStudio/resources/data/zipcode_weather_stations.csv``, or defaults to the EPW weather file header.
  .. [#bldgsite_statecode] If StateCode not provided, defaults to using the ZipCode mapping found at ``HPXMLtoOpenStudio/resources/data/zipcode_weather_stations.csv``, or defaults to the EPW weather file header.
  .. [#bldgsite_zipcode] ZipCode can be defined as the standard 5 number postal code, or it can have the additional 4 number code separated by a hyphen.
                         Either ZipCode or WeatherStation/extension/EPWFilePath (see :ref:`weather_station`) must be provided.
  .. [#bldgsite_latitude] If Latitude not provided, defaults to using the ZipCode mapping found at ``HPXMLtoOpenStudio/resources/data/zipcode_weather_stations.csv``, or defaults to the EPW weather file header.
  .. [#bldgsite_longitude] If Longitude not provided, defaults to using the ZipCode mapping found at ``HPXMLtoOpenStudio/resources/data/zipcode_weather_stations.csv``, or defaults to the EPW weather file header.
  .. [#bldgsite_elevation] If Elevation not provided, defaults according to the EPW weather file header.
  .. [#bldgsite_utcoffset] If UTCOffset not provided, defaults to using the ZipCode mapping found at ``HPXMLtoOpenStudio/resources/data/zipcode_weather_stations.csv``, or defaults to the EPW weather file header.
  .. [#bldgsite_dstobs] If DSTObserved not provided, defaults to false if StateCode is Arizona ('AZ'), Hawaii ('HI'), Puerto Rico ('PR'), US Virgin Islands ('VI'), Guam ('GU'), American Samoa ('AS'), or Northern Marianas Islands ('MP') and no DST dates (see below) are provided, otherwise true.

If daylight saving time is observed, additional information can be specified in ``/HPXML/Building/Site/TimeZone/extension``.
These inputs are not allowed if ``DSTObserved`` is false.
If any of these inputs are provided, all four must be provided.

  ============================================  =======  =====  ===========================  ========  ==============================================  ==========
  Element                                       Type     Units  Constraints                  Required  Default                                         Notes
  ============================================  =======  =====  ===========================  ========  ==============================================  ==========
  ``DSTBeginMonth`` and ``DSTBeginDayOfMonth``  integer         >= 1, <= 12 and >= 1, <= 31  No        EPW else 3/12 (March 12) [#bldgsite_dstbegin]_  Start date
  ``DSTEndMonth`` and ``DSTEndDayOfMonth``      integer         >= 1, <= 12 and >= 1, <= 31  No        EPW else 11/5 (November 5)                      End date
  ============================================  =======  =====  ===========================  ========  ==============================================  ==========

  .. [#bldgsite_dstbegin] Daylight saving dates will be defined according to the EPW weather file header; if not available, fallback default values listed above will be used.

HPXML Building Summary
----------------------

High-level building summary information is entered in ``/HPXML/Building/BuildingDetails/BuildingSummary``.

HPXML Site
**********

Site information is entered in ``/HPXML/Building/BuildingDetails/BuildingSummary/Site``.

  ==============================  =======  ===========  ======================  ========  ======================  ============================================================
  Element                         Type     Units        Constraints             Required  Default                 Notes
  ==============================  =======  ===========  ======================  ========  ======================  ============================================================
  ``SiteType``                    string                See [#site_sitetype]_   No        suburban                Terrain type for infiltration model
  ``ShieldingofHome``             string                See [#site_shielding]_  No        See [#site_shielding]_  Presence of nearby buildings, trees, obstructions for infiltration model
  ``Soil/SoilType``               string                See [#site_soiltype]_   No        unknown                 Soil type
  ``Soil/MoistureType``           string                See [#site_moisttype]_  No        mixed                   Soil moisture type
  ``Soil/Conductivity``           double   Btu/hr-ft-F  > 0                     No        See [#site_conduct]_    Soil thermal conductivity
  ``Soil/extension/Diffusivity``  double   ft2/hr       > 0                     No        See [#site_diffus]_     Soil thermal diffusivity
  ``extension/Neighbors``         element                                       No        <none>                  Presence of neighboring buildings for solar shading
  ==============================  =======  ===========  ======================  ========  ======================  ============================================================

  .. [#site_sitetype] SiteType choices are "rural", "suburban", or "urban".
  .. [#site_shielding] ShieldingofHome choices are "normal", "exposed", or "well-shielded".
                       If not provided, defaults to "normal" for single-family detached or manufactured home and "well-shielded" for single-family attached or apartment unit.
  .. [#site_soiltype] SoilType choices are "sand", "silt", "clay", "loam", "gravel", "other", or "unknown".
  .. [#site_moisttype] MoistureType choices are "dry", "wet", or "mixed".
  .. [#site_conduct] If Conductivity not provided, defaults to Diffusivity / 0.0208 if Diffusivity provided, otherwise defaults based on SoilType and MoistureType per Table 1 of `Ground Thermal Diffusivity Calculation by Direct Soil Temperature Measurement <https://www.ncbi.nlm.nih.gov/pmc/articles/PMC4813881>`_ unless otherwise noted:

                     \- **unknown/other, dry**: 0.3680

                     \- **unknown/other, mixed**: 1.0000 (based on `ANSI/RESNET/ICC 301-2025 Table C101.1(1) <https://codes.iccsafe.org/content/RESNET3012025V1.0/appendix-c-normative-modeling-assumptions#RESNET3012025V1.0_AppxC_SecC101.1_TblC101.1_1>`_)

                     \- **unknown/other, wet**: 1.6320

                     \- **sand, dry**: 0.2311

                     \- **sand, mixed**: 0.8088

                     \- **sand, wet**: 1.3865

                     \- **silt/clay, dry**: 0.2889

                     \- **silt/clay, mixed**: 0.6355

                     \- **silt/clay, wet**: 0.9821

                     \- **loam, dry**: 0.4465

                     \- **loam, mixed**: 1.2132

                     \- **loam, wet**: 1.9799

                     \- **gravel, dry**: 0.2311

                     \- **gravel, mixed**: 0.6355

                     \- **gravel, wet**: 1.0399

  .. [#site_diffus] If Diffusivity not provided, defaults to Conductivity * 0.0208 if Conductivity provided, otherwise defaults based on SoilType and MoistureType per Table 1 of `Ground Thermal Diffusivity Calculation by Direct Soil Temperature Measurement <https://www.ncbi.nlm.nih.gov/pmc/articles/PMC4813881>`_:

                    \- **unknown/other, dry**: 0.0120

                    \- **unknown/other, mixed**: 0.0208

                    \- **unknown/other, wet**: 0.0296

                    \- **sand, dry**: 0.0097

                    \- **sand, mixed**: 0.0210

                    \- **sand, wet**: 0.0322

                    \- **silt/clay, dry**: 0.0120

                    \- **silt/clay, mixed**: 0.0157

                    \- **silt/clay, wet**: 0.0194

                    \- **loam, dry**: 0.0203

                    \- **loam, mixed**: 0.0353

                    \- **loam, wet**: 0.0502

                    \- **gravel, dry**: 0.0097

                    \- **gravel, mixed**: 0.0194

                    \- **gravel, wet**: 0.0291

.. note::

  Soil conductivity is used for foundation heat transfer and ground source heat pumps.
  Soil diffusivity is used for ground source heat pumps.

.. _neighbor_buildings:

HPXML Neighbor Buildings
~~~~~~~~~~~~~~~~~~~~~~~~

For each neighboring building defined, additional information is entered in a ``extension/Neighbors/NeighborBuilding``.

  ==============================  =================  ================  =======================================  ========  =======================  =============================================
  Element                         Type               Units             Constraints                              Required  Default                  Notes
  ==============================  =================  ================  =======================================  ========  =======================  =============================================
  ``Azimuth`` or ``Orientation``  integer or string  deg or direction  >= 0, <= 359 or See [#neighbor_orient]_  Yes                                Direction of neighbors (clockwise from North)
  ``Distance``                    double             ft                > 0                                      Yes                                Distance of neighbor from the dwelling unit
  ``Height``                      double             ft                > 0                                      No        See [#neighbor_height]_  Height of neighbor
  ==============================  =================  ================  =======================================  ========  =======================  =============================================

  .. [#neighbor_orient] Orientation choices are "northeast", "east", "southeast", "south", "southwest", "west", "northwest", or "north".
                        The azimuth/orientation of the neighboring building must match the azimuth/orientation of at least one wall in the home, otherwise an error will be thrown.
  .. [#neighbor_height] If Height not provided, assumed to be same height as the dwelling unit.

.. _building_occupancy:

HPXML Building Occupancy
************************

Building occupancy is entered in ``/HPXML/Building/BuildingDetails/BuildingSummary/BuildingOccupancy``.

  =======================================================  ======  =====  ===========  ========  =====================  ========================
  Element                                                  Type    Units  Constraints  Required  Default                Notes
  =======================================================  ======  =====  ===========  ========  =====================  ========================
  ``NumberofResidents``                                    double         >= 0         No        See [#occ_residents]_  Number of occupants
  ``extension/WeekdayScheduleFractions``                   array                       No        See [#occ_sch]_        24 comma-separated weekday fractions, starting with 12-1 AM
  ``extension/WeekendScheduleFractions``                   array                       No        See [#occ_sch]_        24 comma-separated weekend fractions, starting with 12-1 AM
  ``extension/DailyScheduleMultipliers``                   array                       No        See [#occ_sch]_        7 comma-separated daily multipliers, starting with Sunday
  ``extension/MonthlyScheduleMultipliers``                 array                       No        See [#occ_sch]_        12 comma-separated monthly multipliers, starting with January
  ``extension/GeneralWaterUseUsageMultiplier``             double         >= 0         No        1.0                    Multiplier on general water use internal gains [#occ_gwusage]_
  ``extension/GeneralWaterUseWeekdayScheduleFractions``    array                       No        See [#occ_sch]_        24 comma-separated weekday fractions, starting with 12-1 AM
  ``extension/GeneralWaterUseWeekendScheduleFractions``    array                       No        See [#occ_sch]_        24 comma-separated weekend fractions, starting with 12-1 AM
  ``extension/GeneralWaterUseDailyScheduleMultipliers``    array                       No        See [#occ_sch]_        7 comma-separated daily multipliers, starting with Sunday
  ``extension/GeneralWaterUseMonthlyScheduleMultipliers``  array                       No        See [#occ_sch]_        12 comma-separated monthly multipliers, starting with January
  =======================================================  ======  =====  ===========  ========  =====================  ========================

  .. [#occ_residents] If NumberofResidents not provided, an *asset* calculation is performed assuming standard occupancy, in which occupant-driven end uses (e.g., plug loads, appliances, hot water) are calculated based on NumberofBedrooms.
                      If NumberofResidents is provided, an *operational* calculation is instead performed, in which *some* occupant-driven end uses, as described throughout the documentation, are adjusted using the following relationship from `RECS 2020 <https://www.eia.gov/consumption/residential/data/2020/>`_:

                      \- **manufactured home**: NumberofBedrooms = -1.26 + 1.61 * NumberofResidents

                      \- **single-family detached**: NumberofBedrooms = -2.19 + 2.08 * NumberofResidents

                      \- **single-family attached**: NumberofBedrooms = -1.98 + 1.89 * NumberofResidents

                      \- **apartment unit**: NumberofBedrooms = -1.36 + 1.49 * NumberofResidents

  .. [#occ_sch] If not provided (and :ref:`schedules_detailed` not used), then :ref:`schedules_default` are used.
  .. [#occ_gwusage] Sensible and latent internal gains from general water use (floor mopping, shower evaporation, water films on showers, tubs & sinks surfaces, plant watering, etc.), as defined by `ANSI/RESNET/ICC 301-2025 Table 402.2.8.1.7 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2.8.1.7_Tbl402.2.8.1.7>`_.
                    If NumberofResidents provided, this will be adjusted using the above equations from RECS.

.. _building_construction:

.. _bldg_constr:

HPXML Building Construction
***************************

Building construction is entered in ``/HPXML/Building/BuildingDetails/BuildingSummary/BuildingConstruction``.

  =======================================  =======  =====  =================================  ========================  =======================  =======================================================================
  Element                                  Type     Units  Constraints                        Required                  Default                  Notes
  =======================================  =======  =====  =================================  ========================  =======================  =======================================================================
  ``YearBuilt``                            integer         > 0                                See [#constr_yearbuilt]_                           Year built of the dwelling unit
  ``ResidentialFacilityType``              string          See [#constr_factype]_             Yes                                                Type of dwelling unit
  ``UnitHeightAboveGrade``                 double   ft                                        No                        See [#constr_unithgt]_   Height of the unit's lowest conditioned floor above grade
  ``NumberofUnits``                        integer         >= 1                               No                        1                        Unit multiplier [#constr_numunits]_
  ``NumberofConditionedFloors``            double          > 0                                Yes                                                Number of conditioned floors (including a conditioned basement)
  ``NumberofConditionedFloorsAboveGrade``  double          > 0, <= NumberofConditionedFloors  Yes                                                Number of conditioned floors above grade (including a walkout basement)
  ``AverageCeilingHeight``                 double   ft     > 0                                No                        See [#constr_ceilhgt]_   Floor to ceiling height within conditioned space
  ``NumberofBedrooms``                     integer         >= 0                               Yes                                                Number of bedrooms
  ``NumberofBathrooms``                    integer         > 0                                No                        See [#constr_numbaths]_  Number of bathrooms
  ``ConditionedFloorArea``                 double   ft2    > 0                                Yes                                                Floor area within conditioned space boundary
  ``ConditionedBuildingVolume``            double   ft3    > 0                                No                        See [#constr_condvol]_   Volume within conditioned space boundary (including a conditioned basement)
  =======================================  =======  =====  =================================  ========================  =======================  =======================================================================

  .. [#constr_yearbuilt] YearBuilt is required when :ref:`infil_leakiness_description` is the only air leakage type specified.
  .. [#constr_factype] ResidentialFacilityType choices are "single-family detached", "single-family attached", "apartment unit", or "manufactured home".
  .. [#constr_unithgt] UnitHeightAboveGrade is useful to characterize the height of apartment units above ground level or homes on pier and beam foundations.
                       When greater than zero, it is used along with :ref:`air_infiltration` to calculate the wind speed for the infiltration and natural ventilation models.
                       If not provided, defaults to:

                       \- **Pier and beam or manufactured home**: 2 ft

                       \- **Conditioned basement**: the maximum foundation wall depth below grade (negative)

                       \- **Crawlspace or unconditioned basement**: the maximum foundation wall height above grade plus 0.75 ft (rim joist and sill plate)

                       \- **Otherwise** (e.g., slab-on-grade): 0 ft

                       If there are multiple foundation types, the lowest value is used.
  .. [#constr_numunits] NumberofUnits defines the number of similar dwelling units represented by the HPXML ``Building`` element.
                        EnergyPlus simulation results will be multiplied by this value.
                        For example, when modeling :ref:`bldg_type_whole_mf_buildings`, this allows modeling *unique* dwelling units, rather than *all* dwelling units, to reduce simulation runtime.
                        Note that when NumberofUnits is greater than 1, a few capabilities are not currently supported:

                        \- On-Off Thermostat Deadband Temperature (see :ref:`hpxml_simulation_control`)

                        \- Heat Pump Backup Capacity Increment (see :ref:`hpxml_simulation_control`)

                        \- Utility bill scenarios using *detailed* :ref:`electricity_rates`

  .. [#constr_ceilhgt] If AverageCeilingHeight not provided, defaults to ConditionedBuildingVolume / ConditionedFloorArea if ConditionedBuildingVolume is provided.
                       If ConditionedBuildingVolume not provided, AverageCeilingHeight defaults to 8.0 ft (unless there is a cathedral ceiling, in which case the value is adjusted).
  .. [#constr_numbaths] If NumberofBathrooms not provided, calculated as NumberofBedrooms/2 + 0.5 (rounded down, with a minimum of 1) based on the `2010 BAHSP <https://www1.eere.energy.gov/buildings/publications/pdfs/building_america/house_simulation.pdf>`_.
  .. [#constr_condvol] If ConditionedBuildingVolume not provided, defaults to ConditionedFloorArea * AverageCeilingHeight.

HPXML Schedules
***************

Schedules for a variety of building features can be defined using:

- :ref:`schedules_simple`
- :ref:`schedules_detailed`
- :ref:`schedules_default`

It is allowed to use simple, detailed, and defaulted values in the same HPXML file.
If a detailed schedule column is provided, any corresponding HPXML schedule inputs (e.g., weekday/weekend fractions, monthly multipliers, or setpoint temperatures) are ignored with a warning.

.. _schedules_simple:

Simple Schedule Inputs
~~~~~~~~~~~~~~~~~~~~~~

Simple schedule inputs are available as weekday/weekend fractions and daily/monthly multipliers for a variety of building characteristics.
For example, see the ``WeekdayScheduleFractions``, ``WeekendScheduleFractions``, ``DailyScheduleMultipliers``, and ``MonthlyScheduleMultipliers`` inputs for :ref:`building_occupancy`.

- Weekday/weekend fractions are 24 comma-separated values, starting with the hour ending at 1 AM. They only define *when* energy (or hot water) is used during the day.
- Daily multipliers are 7 comma-separated values, starting with Sunday (i.e., Sun, Mon, Tue, Wed, Thu, Fri, Sat).
- Monthly multipliers are 12 comma-separated values, starting with January.

Daily and monthly multipliers are applied to the average daily use; if they do not average to 1, the annual energy (or hot water) use will be scaled accordingly (e.g., multipliers of 0.5 for every month result in half the annual use).

.. _schedules_detailed:

Detailed Schedule Inputs
~~~~~~~~~~~~~~~~~~~~~~~~

Detailed schedule inputs allow schedule values for every hour or timestep of the simulation.
They can be used to reflect real-world or stochastic occupancy.

Detailed schedule inputs are provided via one or more CSV file that should be referenced in the HPXML file as ``/HPXML/Building/BuildingDetails/BuildingSummary/extension/SchedulesFilePath`` elements.
The column names available in the schedule CSV files are:

  ================================  =======  ================================================================================================  ===============================
  Column Name                       Units    Notes                                                                                             Can Be Stochastically Generated [#schedcsv_stochgen]_
  ================================  =======  ================================================================================================  ===============================
  ``occupants``                     frac     Occupant heat gain schedule.                                                                      Yes
  ``lighting_interior``             frac     Interior lighting energy use schedule.                                                            Yes
  ``lighting_exterior``             frac     Exterior lighting energy use schedule.                                                            No
  ``lighting_garage``               frac     Garage lighting energy use schedule.                                                              Yes
  ``lighting_exterior_holiday``     frac     Exterior holiday lighting energy use schedule.                                                    No
  ``cooking_range``                 frac     Cooking range & oven energy use schedule.                                                         Yes
  ``refrigerator``                  frac     Primary refrigerator energy use schedule.                                                         No
  ``extra_refrigerator``            frac     Non-primary refrigerator energy use schedule.                                                     No
  ``freezer``                       frac     Freezer energy use schedule.                                                                      No
  ``dishwasher``                    frac     Dishwasher energy use schedule.                                                                   Yes
  ``clothes_washer``                frac     Clothes washer energy use schedule.                                                               Yes
  ``clothes_dryer``                 frac     Clothes dryer energy use schedule.                                                                Yes
  ``ceiling_fan``                   frac     Ceiling fan energy use schedule.                                                                  Yes
  ``plug_loads_other``              frac     Other plug load energy use schedule.                                                              Yes
  ``plug_loads_tv``                 frac     Television plug load energy use schedule.                                                         Yes
  ``plug_loads_vehicle``            frac     Electric vehicle plug load energy use schedule. [#schedcsv_plugveh]_                              No
  ``plug_loads_well_pump``          frac     Well pump plug load energy use schedule.                                                          No
  ``fuel_loads_grill``              frac     Grill fuel load energy use schedule.                                                              No
  ``fuel_loads_lighting``           frac     Lighting fuel load energy use schedule.                                                           No
  ``fuel_loads_fireplace``          frac     Fireplace fuel load energy use schedule.                                                          No
  ``pool_pump``                     frac     Pool pump energy use schedule.                                                                    No
  ``pool_heater``                   frac     Pool heater energy use schedule.                                                                  No
  ``permanent_spa_pump``            frac     Permanent spa pump energy use schedule.                                                           No
  ``permanent_spa_heater``          frac     Permanent spa heater energy use schedule.                                                         No
  ``hot_water_dishwasher``          frac     Dishwasher hot water use schedule.                                                                Yes
  ``hot_water_clothes_washer``      frac     Clothes washer hot water use schedule.                                                            Yes
  ``hot_water_fixtures``            frac     Fixtures (sinks, showers, baths) hot water use schedule.                                          Yes
  ``hot_water_recirculation_pump``  frac     Hot water recirculation pump schedule.                                                            No
  ``general_water_use``             frac     General water use internal gains.                                                                 No
  ``heating_setpoint``              F        Thermostat heating setpoint schedule.                                                             No
  ``cooling_setpoint``              F        Thermostat cooling setpoint schedule.                                                             No
  ``hvac_maximum_power_ratio``      frac     Variable speed system maximum power ratio schedule. [#schedcsv_maxpwr]_                           No
  ``water_heater_setpoint``         F        Water heater setpoint schedule.                                                                   No
  ``water_heater_operating_mode``   0/1      240V heat pump water heater operating mode schedule. 0=hybrid/auto, 1=heat pump only.             No
  ``battery``                       -1 to 1  Battery availability schedule. Positive for charging, negative for discharging.                   No
  ``electric_vehicle``              -1 to 1  Electric vehicle schedule. Positive for charging, negative for discharging. [#schedcsv_elecveh]_  Yes
  ================================  =======  ================================================================================================  ===============================

  .. [#schedcsv_stochgen] A detailed stochastic occupancy schedule CSV file can also be automatically generated for these columns; see the :ref:`usage_instructions` for the commands.
                          The stochastic occupancy schedules are generated using the methodology described in `Stochastic simulation of occupant-driven energy use in a bottom-up residential building stock model <https://www.sciencedirect.com/science/article/pii/S0306261922011540>`_.
                          Inputs for the stochastic schedule generator are entered in:

                          \- ``/HPXML/Building/BuildingDetails/BuildingSummary/BuildingOccupancy/NumberofResidents``

                          \- ``/HPXML/Building/Site/Address/StateCode`` (optional)

                          \- ``/HPXML/Building/Site/GeoLocation/Latitude`` (optional)

                          \- ``/HPXML/Building/Site/GeoLocation/Longitude`` (optional)

                          \- ``/HPXML/Building/Site/TimeZone/UTCOffset`` (optional)

                          See :ref:`building_occupancy` and :ref:`building_site` for more information.

  .. [#schedcsv_plugveh] For use with electric vehicles described using :ref:`plug_loads`.

  .. [#schedcsv_maxpwr] This feature is an advanced research capability. This schedule allows modeling shedding controls for variable speed HVAC systems (instead of setpoint changes) to limit the power of HVAC per `AHRI 1380 <https://www.ahrinet.org/search-standards/ahri-1380-i-p-demand-response-through-variable-capacity-hvac-systems-residential-and-small>`_.
                        While any fraction value can be entered, this is primarily intended to reflect the AHRI capabilities, which has two levels of load shed: "General Curtailment" and "Critical Curtailment".
                        A "General Curtailment" signal prevents the equipment from running at more than 70% of max power and "Critical Curtailment" limits it to 40% of max power until comfort constraints are violated (4F off the setpoint).
                        During the shedding events, the main heat pump is limited to running below the specified fraction of rated power, and the backup system is locked out.
                        When the comfort constraints are violated, both heat pump and backup systems are allowed to run at full load to recover the indoor temperature until reaching setpoint.

  .. [#schedcsv_elecveh] For use with electric vehicles described using :ref:`hpxml_vehicles`.
                         This schedule represents times in which EV charging is available or EV discharging occurs.
                         If a vehicle is fully charged during a scheduled charging event, there will be no charging load.
                         If a vehicle battery is fully depleted during a discharging event, there will be no further discharging energy and the vehicle will accumulate unmet EV driving hours (see :ref:`annual_unmet_hours`).

Columns with units of `frac` must be normalized to MAX=1; that is, these schedules only define *when* energy is used, not *how much* energy is used.
In other words, the amount of energy or hot water used in each simulation timestep is essentially the schedule value divided by the sum of all schedule values in the column, multiplied by the annual energy or hot water use.
Example schedule CSV files are provided in the ``HPXMLtoOpenStudio/resources/schedule_files`` directory.

The schedule file must have a full year of data even if the simulation is not an entire year.
Frequency of schedule values do not need to match the simulation timestep.
For example, hourly schedules can be used with a 10-minute simulation timestep, or 10-minute schedules can be used with an hourly simulation timestep.

.. warning::

  For simulations with daylight saving enabled (which is the default), EnergyPlus will skip forward an hour in the CSV on the "spring forward" day and repeat an hour on the "fall back" day.

.. _schedules_default:

Default Schedules
~~~~~~~~~~~~~~~~~

If neither simple nor detailed inputs are provided, then schedules are defaulted.
Default schedules are typically smooth, averaged schedules.
These default schedules (and data sources) are described in the table below (e.g., see "occupants" rows for the default occupant heat gain schedule).
They can also be found at ``HPXMLtoOpenStudio/resources/data/default_schedules.csv``.

.. csv-table::
   :file: ../../HPXMLtoOpenStudio/resources/data/default_schedules.csv
   :header-rows: 1

.. _hvac_sizing_control:

HPXML HVAC Sizing Control
*************************

HVAC equipment sizing controls are entered in ``/HPXML/Building/BuildingDetails/BuildingSummary/extension/HVACSizingControl``.
HVAC capacities that are not provided are autosized per ACCA Manual J/S based on heating/cooling design loads (for air-source heat pumps, see also HeatPumpSizingMethodology below).
Additional autosizing factor inputs are available at the system level, see :ref:`hvac_heating`, :ref:`hvac_cooling` and :ref:`hvac_heatpump`.

  ===================================  =======  =====  =======================  ========  =========  ============================================
  Element                              Type     Units  Constraints              Required  Default    Notes
  ===================================  =======  =====  =======================  ========  =========  ============================================
  ``HeatPumpSizingMethodology``        string          See [#sizing_hpsizing]_  No        HERS       Logic for autosized air-source heat pumps
  ``HeatPumpBackupSizingMethodology``  string          See [#sizing_bkupsize]_  No        emergency  Logic for autosized air-source heat pump backup
  ``AllowIncreasedFixedCapacities``    boolean                                  No        false      Logic for fixed capacity HVAC equipment [#sizing_allowincr]_
  ===================================  =======  =====  =======================  ========  =========  ============================================

  .. [#sizing_hpsizing] HeatPumpSizingMethodology choices are 'ACCA', 'HERS', or 'MaxLoad', and are described as follows:

                        \- **ACCA**: autosized heat pumps have their nominal capacity sized per ACCA Manual S 2014 based on cooling design loads, with some oversizing allowances for larger heating design loads.

                        \- **HERS**: same as **ACCA** except autosized heat pumps have their nominal capacity sized equal to at least the larger of heating and sensible cooling design loads.

                        \- **MaxLoad**: autosized heat pumps have their nominal capacity sized based on the larger of heating/cooling design loads, while taking into account the heat pump's reduced capacity at the design temperature, such that no backup heating should be necessary.

  .. [#sizing_bkupsize] HeatPumpBackupSizingMethodology choices are 'emergency' or 'supplemental', and are described as follows:

                        \- **emergency**: heat pump backup capacity will be autosized to meet the ACCA Manual J heating design load.

                        \- **supplemental**: heat pump backup capacity will be autosized to meet the remainder of the ACCA Manual J heating design load not met by the heat pump at the heating design temperature.

                        Heat pump backup capacity is often sized for emergency heat so that it can meet the entire design load if the heat pump fails.
                        Some contractors/homeowners may choose not to do so, perhaps due to insufficient panel/wiring capacity.
                        Note: If the minimum temperature for the heat pump's compressor (i.e., ``CompressorLockoutTemperature`` or ``BackupHeatingSwitchoverTemperature``) is above the heating design temperature, the two sizing methodologies will give identical results.
  .. [#sizing_allowincr] If AllowIncreasedFixedCapacities is true, the larger of user-specified fixed capacity and design load will be used (to reduce potential for unmet loads); otherwise user-specified fixed capacity is used.

Manual J Inputs
~~~~~~~~~~~~~~~

Additional inputs for ACCA Manual J design loads, used for sizing HVAC equipment, can be entered in ``/HPXML/Building/BuildingDetails/BuildingSummary/extension/HVACSizingControl/ManualJInputs``.

  ==============================  =======  ======  ====================  ========  =============================  ============================================
  Element                         Type     Units   Constraints           Required  Default                        Notes
  ==============================  =======  ======  ====================  ========  =============================  ============================================
  ``HeatingDesignTemperature``    double   F                             No        See [#mj_htgdsgn]_             Heating outdoor design temperature
  ``CoolingDesignTemperature``    double   F                             No        See [#mj_clgdsgn]_             Cooling outdoor design temperature
  ``DailyTemperatureRange``       string           See [#mj_dailyrng]_   No        See [#mj_dailyrng]_            Class based on average difference between daily high/low outdoor temperatures during the hottest month
  ``HeatingSetpoint``             double   F                             No        70                             Conditioned space heating setpoint [#mj_htgsetpt]_
  ``CoolingSetpoint``             double   F                             No        75                             Conditioned space cooling setpoint [#mj_clgsetpt]_
  ``HumiditySetpoint``            double   frac    > 0, < 1              No        0.45 if dry climate, else 0.5  Conditioned space relative humidity
  ``HumidityDifference``          double   grains                        No        See [#mj_humdiff]_             Difference between absolute humidity of the outdoor/indoor air during the summer
  ``InternalLoadsSensible``       double   Btu/hr  >= 0                  No        See [#mj_intsens]_             Sensible internal loads for cooling design load
  ``InternalLoadsLatent``         double   Btu/hr  >= 0                  No        See [#mj_intlat]_              Latent internal loads for cooling design load
  ``NumberofOccupants``           double           >= 0                  No        See [#mj_numocc]_              Number of occupants for cooling design load
  ``InfiltrationShieldingClass``  integer          >= 1, <= 5            No        See [#mj_shielding]_           Wind shielding class for infiltration design loads
  ``InfiltrationMethod``          string           See [#mj_infilmeth]_  No        See [#mj_infilmeth]_           Method to calculate infiltration design loads
  ==============================  =======  ======  ====================  ========  =============================  ============================================

  .. [#mj_htgdsgn] If HeatingDesignTemperature not provided, the 99% heating design temperature is obtained from the DESIGN CONDITIONS header section inside the EPW weather file.
                   If not available in the EPW header, it is calculated from the 8760 hourly temperatures in the EPW.
  .. [#mj_clgdsgn] If CoolingDesignTemperature not provided, the 1% cooling design temperature is obtained from the DESIGN CONDITIONS header section inside the EPW weather file.
                   If not available in the EPW header, it is calculated from the 8760 hourly temperatures in the EPW.
  .. [#mj_dailyrng] DailyTemperatureRange choices are "low", "medium", or "high".
                    If not provided, the cooling drybulb temperature range is obtained from the DESIGN CONDITIONS header section inside the EPW weather file.
                    If not available in the EPW header, it is calculated from the 8760 hourly temperatures in the EPW.
  .. [#mj_htgsetpt] According to Manual J, a heating setpoint of 70F is mandatory, unless superseded by a code, regulation, or documented health requirement.
  .. [#mj_clgsetpt] According to Manual J, a cooling setpoint of 75F is mandatory, unless superseded by a code, regulation, or documented health requirement.
  .. [#mj_humdiff] If HumidityDifference not provided, it is calculated from the other inputs/defaults and the cooling humidity ratio.
                   The cooling humidity ratio is calculated from the DESIGN CONDITIONS header section inside the EPW weather file or, if not available, the 8760 hourly temperatures in the EPW.
  .. [#mj_intsens] If InternalLoadsSensible not provided, defaults to the sum of conditioned spaces' InternalLoadsSensible values if provided (see :ref:`zones_spaces`).
                   Otherwise defaults to 2400 Btu/hr if the total number of refrigerators and freezers is at most one, or 3600 Btu/hr otherwise.
                   This default represents loads that normally occur during the early evening in mid-summer.
                   Additional adjustments or custom internal loads can instead be specified here.
  .. [#mj_intlat] If InternalLoadsLatent not provided, defaults to the sum of conditioned spaces' InternalLoadsLatent values if provided (see :ref:`zones_spaces`), otherwise 0 Btu/hr.
  .. [#mj_numocc] If NumberofOccupants not provided, defaults to the sum of conditioned spaces' NumberofOccupants values if provided (see :ref:`zones_spaces`).
                  Otherwise defaults to the larger of NumberofBedrooms+1 and NumberofResidents (if provided).
                  Each occupant produces an additional 230 Btu/hr sensible load and 200 Btu/hr latent load.
  .. [#mj_shielding] If InfiltrationShieldingClass not provided defaults to class 4 with these adjustments:
                     +1 if ShieldingofHome="well-shielded", -1 if ShieldingofHome="exposed", +1 if SiteType="urban", -1 if SiteType="rural".
  .. [#mj_infilmeth] InfiltrationMethod choices are "default infiltration table" or "blower door".
                     If not provided, defaults based on the current inputs in HPXML.
                     If :ref:`infil_leakiness_description` is the only air leakage type specified, defaults to "default infiltration table"; otherwise defaults to "blower door".

.. _shadingcontrol:

HPXML Shading Control
*********************

Shading controls for window and skylight summer/winter shading coefficients are entered in ``/HPXML/Building/BuildingDetails/BuildingSummary/extension/ShadingControl``.
If not provided, summer will be default based on the cooling season defined in the `2010 BAHSP <https://www1.eere.energy.gov/buildings/publications/pdfs/building_america/house_simulation.pdf>`_, using monthly average temperatures.
The remainder of the year is winter.

  =========================  =======  =====  ===========  ========  =======  =========================
  Element                    Type     Units  Constraints  Required  Default  Notes
  =========================  =======  =====  ===========  ========  =======  =========================
  ``SummerBeginMonth``       integer         >= 1, <= 12  Yes                Summer shading start date
  ``SummerBeginDayOfMonth``  integer         >= 1, <= 31  Yes                Summer shading start date
  ``SummerEndMonth``         integer         >= 1, <= 12  Yes                Summer shading end date
  ``SummerEndDayOfMonth``    integer         >= 1, <= 31  Yes                Summer shading end date
  =========================  =======  =====  ===========  ========  =======  =========================

.. _zones_spaces:

HPXML Zones/Spaces
------------------

Conditioned zones can be provided to produce :ref:`hvac_zone_design_loads` and :ref:`hvac_space_design_loads`.

.. note::

  The specification of conditioned zones does not currently affect the energy simulation as all conditioned space in a dwelling unit is currently modeled as a single EnergyPlus conditioned thermal zone.
  If multiple conditioned zones are specified, the HVAC systems attached to a given zone are assumed to fully condition it for the HVAC design load calculations.

One or more zones can be entered as a ``/HPXML/Building/BuildingDetails/Zones/Zone``.

  ====================  =======  =====  ======================  ========  =======  ==================================
  Element               Type     Units  Constraints             Required  Default  Notes
  ====================  =======  =====  ======================  ========  =======  ==================================
  ``SystemIdentifier``  id                                      Yes                Unique identifier
  ``ZoneType``          string          See [#zones_zonetype]_  Yes                Type of zone
  ``Spaces/Space``      element                                 Yes                One or more spaces within the zone
  ====================  =======  =====  ======================  ========  =======  ==================================

  .. [#zones_zonetype] ZoneType choices are "unconditioned" or "conditioned".

Each space within a conditioned zone can be entered as a ``/HPXML/Building/BuildingDetails/Zones/Zone[ZoneType="conditioned"]/Spaces/Space``.

  =====================================================  ======  ======  =====================  ====================  =====================  ==============================================
  Element                                                Type    Units   Constraints            Required              Default                Notes
  =====================================================  ======  ======  =====================  ====================  =====================  ==============================================
  ``SystemIdentifier``                                   id                                     Yes                                          Unique identifier
  ``FloorArea``                                          double  ft2     > 0                    Yes                                          Space floor area
  ``extension/ManualJInputs/InternalLoadsSensible``      double  Btu/hr  >= 0                   No [#zones_intsens]_  See [#zones_intsens]_  Conditioned space sensible internal loads for cooling design load
  ``extension/ManualJInputs/InternalLoadsLatent``        double  Btu/hr  >= 0                   No [#zones_intlat]_   See [#zones_intlat]_   Conditioned space latent internal loads for cooling design load
  ``extension/ManualJInputs/NumberofOccupants``          double          >= 0                   No [#zones_numocc]_   See [#zones_numocc]_   Conditioned space number of occupants for cooling design load
  ``extension/ManualJInputs/FenestrationLoadProcedure``  string          See [#zones_fenproc]_  No                    standard               Conditioned space fenestration load procedure
  =====================================================  ======  ======  =====================  ====================  =====================  ==============================================

  .. [#zones_intsens] InternalLoadsSensible must be provided for all spaces or no spaces.
                      If not provided for a conditioned space, the home's total internal sensible loads are apportioned to each space by floor area.
  .. [#zones_intlat] InternalLoadsLatent must be provided for all spaces or no spaces.
                     If not provided for a conditioned space, the home's total internal latent loads are apportioned to each space by floor area.
  .. [#zones_numocc] NumberofOccupants must be provided for all spaces or no spaces.
                     If not provided for a conditioned space, the home's total number of occupants are apportioned to each space by floor area.
  .. [#zones_fenproc] FenestrationLoadProcedure choices are "standard" or "peak".
                      The "standard" choice should be used for cooling individual rooms and spaces with a single-zone, central air system, where the local fenestration load equals the daily average fenestration load for the room/space plus the AED (Adequate Exposure Diversity) excursion value for the room/space.
                      The "peak" choice should be used for room and space cooling by any time of multi-zone system or local unitary equipment (in which the HVAC system has the ability to adjust cooling capacity on a room or zone basis), where the local fenestration load equals the peak value on the AED curve.
                      Consult ACCA Manual J for more information.

HPXML Climate Zones
-------------------

HPXML Climate Zone IECC
***********************

Climate zone information can be optionally entered as an ``/HPXML/Building/BuildingDetails/ClimateandRiskZones/ClimateZoneIECC``.

  ===============  =======  =====  =====================  ========  =======  =========
  Element          Type     Units  Constraints            Required  Default  Notes
  ===============  =======  =====  =====================  ========  =======  =========
  ``Year``         integer         See [#iecc_year]_      Yes                IECC year
  ``ClimateZone``  string          See [#iecc_climzone]_  Yes                IECC zone
  ===============  =======  =====  =====================  ========  =======  =========

  .. [#iecc_year] Year choices are 2003, 2006, 2009, 2012, 2015, 2018, 2021, or 2024.
  .. [#iecc_climzone] ClimateZone choices are "1A", "1B", "1C", "2A", "2B", "2C", "3A", "3B", "3C", "4A", "4B", "4C", "5A", "5B", "5C", "6A", "6B", "6C", "7", or "8".

If Climate zone information not provided, ClimateZone defaults based on the EPW weather station (WMO) according to the mapping found at ``HPXMLtoOpenStudio/resources/data/zipcode_weather_stations.csv``, and Year defaults to 2006.
If the weather station is not found in the mapping, no climate zone is defaulted.

.. _weather_station:

HPXML Weather Station
*********************

Weather information is entered in ``/HPXML/Building/BuildingDetails/ClimateandRiskZones/WeatherStation``.

  =========================  ======  =====  ===========  =======================  =======================  =========================================
  Element                    Type    Units  Constraints  Required                 Default                  Notes
  =========================  ======  =====  ===========  =======================  =======================  =========================================
  ``SystemIdentifier``       id                          Yes                                               Unique identifier
  ``Name``                   string                      Yes                                               Name of weather station
  ``extension/EPWFilePath``  string                      See [#weather_epwpath]_  See [#weather_epwpath]_  Path to the EnergyPlus weather file (EPW)
  =========================  ======  =====  ===========  =======================  =======================  =========================================

  .. [#weather_epwpath] Either EPWFilePath or Address/ZipCode (see :ref:`building_site`) must be provided.
                        If not provided, defaults based on the U.S. TMY3 weather station closest to the zip code centroid.
                        The mapping can be found at ``HPXMLtoOpenStudio/resources/data/zipcode_weather_stations.csv``.
                        The full set of U.S. TMY3 EPW weather files can be `downloaded here <https://data.nlr.gov/system/files/128/1774980365-USA-TMY3-EPW.zip>`_.

.. _enclosure:

HPXML Enclosure
---------------

The dwelling unit's enclosure is entered in ``/HPXML/Building/BuildingDetails/Enclosure``.

All surfaces that bound different space types of the dwelling unit (i.e., not just thermal boundary surfaces) must be specified in the HPXML file.
For example, an attached garage would generally be defined by walls adjacent to conditioned space, walls adjacent to outdoors, a slab, and a roof or ceiling.
For software tools that do not collect sufficient inputs for every required surface, the software developers will need to make assumptions about these surfaces or collect additional input.

Interior partition surfaces (e.g., walls between rooms inside conditioned space, or the floor between two conditioned stories) can be excluded.

For single-family attached (SFA) or multifamily (MF) buildings, surfaces between unconditioned space and the neighboring unit's same unconditioned space should set ``InteriorAdjacentTo`` and ``ExteriorAdjacentTo`` to the same value.
For example, a foundation wall between the unit's vented crawlspace and the neighboring unit's vented crawlspace would use ``InteriorAdjacentTo="crawlspace - vented"`` and ``ExteriorAdjacentTo="crawlspace - vented"``.

.. warning::

  It is the software tool's responsibility to provide the appropriate building surfaces.
  While some error-checking is in place, it is not possible to know whether some surfaces are incorrectly missing.

Also note that wall and roof surfaces do not require an azimuth/orientation to be specified.
Rather, only the windows/skylights themselves require an azimuth/orientation.
Thus, software tools can choose to use a single wall (or roof) surface to represent multiple wall (or roof) surfaces for the entire building if all their other properties (construction type, interior/exterior adjacency, etc.) are identical.

.. _air_infiltration:

HPXML Air Infiltration
**********************

Building air leakage is entered in ``/HPXML/Building/BuildingDetails/Enclosure/AirInfiltration/AirInfiltrationMeasurement``.

  =============================  ======  =====  ======================  ======================  ====================  ===============================================
  Element                        Type    Units  Constraints             Required                Default               Notes
  =============================  ======  =====  ======================  ======================  ====================  ===============================================
  ``SystemIdentifier``           id                                     Yes                                           Unique identifier
  ``TypeOfInfiltrationLeakage``  string         See [#infil_leaktype]_  See [#infil_leaktype]_                        Type of infiltration leakage
  ``InfiltrationVolume``         double  ft3    > 0                     No                      See [#infil_volume]_  Volume associated with infiltration measurement
  ``InfiltrationHeight``         double  ft     > 0                     No                      See [#infil_height]_  Height associated with infiltration measurement
  ``extension/Aext``             double  frac   > 0                     No                      See [#infil_aext]_    Exterior area ratio for SFA/MF dwelling units
  =============================  ======  =====  ======================  ======================  ====================  ===============================================

  .. [#infil_leaktype] TypeOfInfiltrationLeakage choices are "unit total" or "unit exterior only", and are described as follows:

                       \- **unit total**: the provided infiltration value represents the total infiltration to the dwelling unit, as measured by a compartmentalization test, in which case it will be adjusted by ``extension/Aext``.

                       \- **unit exterior only**: the provided infiltration value represents the infiltration to the dwelling unit from outside only, as measured by a guarded test.

                       It is required if single-family attached or apartment unit.

  .. [#infil_volume] InfiltrationVolume can be thought of as the volume of space most impacted by a blower door test.
                     Note that InfiltrationVolume can be larger than ConditionedBuildingVolume as it can include, e.g., attics or basements with access doors/hatches that are open during the blower door test.
                     If not provided, it is estimated from other inputs (e.g., ConditionedBuildingVolume, attics/foundations with WithinInfiltrationVolume=true, etc.).
  .. [#infil_height] InfiltrationHeight is defined as the vertical distance between the lowest and highest above-grade points within the pressure boundary, per ASHRAE 62.2.
                     It is used to calculate the wind speed for the infiltration and natural ventilation models.
                     If not provided, it is estimated from other inputs (e.g., AverageCeilingHeight, NumberofConditionedFloorsAboveGrade, attics/foundations with WithinInfiltrationVolume=true, etc.).
  .. [#infil_aext] If Aext not provided and TypeOfInfiltrationLeakage is "unit total", defaults for single-family attached and apartment units to the ratio of exterior (adjacent to outside) envelope surface area to total (adjacent to outside, garage, other dwelling units, or other MF spaces) envelope surface area, as defined by `ANSI/RESNET/ICC 301-2025 Table 402.2(1) note h <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2_Tbl402.2_1a_b1>`_.
                   Note that all attached surfaces, even adiabatic surfaces, must be defined in the HPXML file.
                   If single-family detached or TypeOfInfiltrationLeakage is "unit exterior only", Aext is 1.

In addition, one of the following air leakage types must also be defined:

- :ref:`infil_ach_cfm`
- :ref:`infil_natural_ach_cfm`
- :ref:`infil_ela`
- :ref:`infil_sla`
- :ref:`infil_leakiness_description`

.. note::

  Infiltration airflow rates are calculated using the `Alberta Air Infiltration Model (AIM-2) <https://www.aivc.org/sites/default/files/airbase_3705.pdf>`_ (also known as the ASHRAE Enhanced model).
  When there is a flue or chimney present (see :ref:`flueorchimney`) with combustion air from conditioned space, higher infiltration airflow rates are modeled because the flue leakage is at a different height for stack effect.

.. _infil_ach_cfm:

ACH or CFM
~~~~~~~~~~

If entering air leakage as ACH or CFM at a user-specific pressure, additional information is entered in ``/HPXML/Building/BuildingDetails/Enclosure/AirInfiltration/AirInfiltrationMeasurement``.
For example, ACH50 (ACH at 50 Pascals) is a commonly obtained value from a blower door measurement.

  ====================================  ======  =====  ======================  ========  =======  ===============================================
  Element                               Type    Units  Constraints             Required  Default  Notes
  ====================================  ======  =====  ======================  ========  =======  ===============================================
  ``HousePressure``                     double  Pa     > 0                     Yes                House pressure with respect to outside [#infilach_pressure]_
  ``BuildingAirLeakage/UnitofMeasure``  string         See [#infilach_units]_  Yes                Units for air leakage
  ``BuildingAirLeakage/AirLeakage``     double         > 0                     Yes                Value for air leakage
  ====================================  ======  =====  ======================  ========  =======  ===============================================

  .. [#infilach_pressure] HousePressure typical value is 50 Pa.
  .. [#infilach_units] UnitofMeasure choices are "ACH" or "CFM".

.. _infil_natural_ach_cfm:

Natural ACH or CFM
~~~~~~~~~~~~~~~~~~

If entering air leakage as natural ACH or CFM, additional information is entered in ``/HPXML/Building/BuildingDetails/Enclosure/AirInfiltration/AirInfiltrationMeasurement``.
Natural ACH or CFM represents the annual average infiltration that a building will see.

  ====================================  ======  =====  =======================  ========  =======  =====================
  Element                               Type    Units  Constraints              Required  Default  Notes
  ====================================  ======  =====  =======================  ========  =======  =====================
  ``BuildingAirLeakage/UnitofMeasure``  string         See [#infilnach_units]_  Yes                Units for air leakage
  ``BuildingAirLeakage/AirLeakage``     double         > 0                      Yes                Value for air leakage
  ====================================  ======  =====  =======================  ========  =======  =====================

  .. [#infilnach_units] UnitofMeasure choices are "ACHnatural" or "CFMnatural".

.. _infil_ela:

Effective Leakage Area
~~~~~~~~~~~~~~~~~~~~~~

If entering air leakage as Effective Leakage Area (ELA), additional information is entered in ``/HPXML/Building/BuildingDetails/Enclosure/AirInfiltration/AirInfiltrationMeasurement``.
Effective Leakage Area is defined as the area of a special nozzle-shaped hole (similar to the inlet of a blower door fan) that would leak the same amount of air as the building does at a pressure difference of 4 Pascals.
Note that ELA is different than Equivalent Leakage Area (EqLA), which involves a sharp-edged hole at a pressure difference of 10 Pascals.

  ========================  ======  =======  ===========  ========  =======  ============================
  Element                   Type    Units    Constraints  Required  Default  Notes
  ========================  ======  =======  ===========  ========  =======  ============================
  ``EffectiveLeakageArea``  double  sq. in.  > 0          Yes                Effective leakage area value
  ========================  ======  =======  ===========  ========  =======  ============================

.. _infil_sla:

Specific Leakage Area
~~~~~~~~~~~~~~~~~~~~~

If entering air leakage as Specific Leakage Area (SLA), additional information is entered in ``/HPXML/Building/BuildingDetails/Enclosure/AirInfiltration/AirInfiltrationMeasurement``.
Specific Leakage Area is the unitless ratio of Effective Leakage Area (ELA) divided by conditioned floor area, given in the same units of measure (e.g., sqft).

  =======================  ======  =====  ===========  ========  =======  ===========================
  Element                  Type    Units  Constraints  Required  Default  Notes
  =======================  ======  =====  ===========  ========  =======  ===========================
  ``SpecificLeakageArea``  double  frac   > 0          Yes                Specific leakage area value
  =======================  ======  =====  ===========  ========  =======  ===========================

.. _infil_leakiness_description:

Leakiness Description
~~~~~~~~~~~~~~~~~~~~~

If entering air leakage using the Leakiness Description, additional information is entered in ``/HPXML/Building/BuildingDetails/Enclosure/AirInfiltration/AirInfiltrationMeasurement``.

  ========================  ======  =====  ===========================  ========  =======  ====================================
  Element                   Type    Units  Constraints                  Required  Default  Notes
  ========================  ======  =====  ===========================  ========  =======  ====================================
  ``LeakinessDescription``  string         See [#infildesc_leakiness]_  Yes                Qualitative description of leakiness
  ========================  ======  =====  ===========================  ========  =======  ====================================

  .. [#infildesc_leakiness] LeakinessDescription choices are "very tight", "tight", "average", "leaky" or "very leaky".

When using the leakiness description, infiltration is estimated via an LBL regression of 134,000 homes as described in `Analysis of air leakage measurements of US homes <https://www.sciencedirect.com/science/article/pii/S0378778813004386?via%3Dihub>`_ that takes into account IECC climate zone, conditioned floor area, year built, foundation type, duct location, etc.
For the regression, the home is assumed to be professionally air sealed if the leakiness description is "very tight" or "tight".
Note that ``YearBuilt`` (see :ref:`bldg_constr`) is required when using the leakiness description.

.. _flueorchimney:

Flue or Chimney
~~~~~~~~~~~~~~~

The presence of a flue or chimney with combustion air from conditioned space can be entered in ``/HPXML/Building/BuildingDetails/Enclosure/AirInfiltration``.

  ================================================  =======  =====  ===========  ========  ======================  ===============================================
  Element                                           Type     Units  Constraints  Required  Default                 Notes
  ================================================  =======  =====  ===========  ========  ======================  ===============================================
  ``extension/HasFlueOrChimneyInConditionedSpace``  boolean                      No        See [#flue_condspace]_  Flue or chimney with combustion air from conditioned space
  ================================================  =======  =====  ===========  ========  ======================  ===============================================

  .. [#flue_condspace] If HasFlueOrChimneyInConditionedSpace not provided, defaults to true if any of the following conditions are met, otherwise false:

                       \- heating system is non-electric Furnace, Boiler, WallFurnace, FloorFurnace, Stove, or SpaceHeater located in conditioned space and AFUE/Percent is less than 0.89,

                       \- heating system is non-electric Fireplace located in conditioned space, or

                       \- water heater is non-electric with energy factor (or equivalent calculated from uniform energy factor) less than 0.63 and located in conditioned space.

HPXML Attics
************

If the dwelling unit has an unvented attic, additional information is entered in ``/HPXML/Building/BuildingDetails/Enclosure/Attics/Attic[AtticType/Attic[Vented="false"]]``.

  ============================  =======  =====  ======================  ========  =======  ===============================================
  Element                       Type     Units  Constraints             Required  Default  Notes
  ============================  =======  =====  ======================  ========  =======  ===============================================
  ``WithinInfiltrationVolume``  boolean         See [#attic_infilvol]_  No        false    Whether door/hatch to conditioned space open during blower door test
  ============================  =======  =====  ======================  ========  =======  ===============================================

  .. [#attic_infilvol] If there are multiple unvented attics, they must all have the same value.
                       See Infiltration Volume in `ANSI/RESNET/ICC 380-2025 Definitions <https://codes.iccsafe.org/content/RESNET3802025P1/chapter-3-definitions#RESNET3802025P1_Ch03_Sec301.1>`_ for more information.

If the dwelling unit has a vented attic, additional information is entered in ``/HPXML/Building/BuildingDetails/Enclosure/Attics/Attic[AtticType/Attic[Vented="true"]]/VentilationRate``.

  =================  ======  =====  ===================  ========  =====================  ==========================
  Element            Type    Units  Constraints          Required  Default                Notes
  =================  ======  =====  ===================  ========  =====================  ==========================
  ``UnitofMeasure``  string         See [#attic_units]_  No        SLA                    Units for ventilation rate
  ``Value``          double         > 0 [#attic_value]_  No        1/300 [#attic_value]_  Value for ventilation rate
  =================  ======  =====  ===================  ========  =====================  ==========================

  .. [#attic_units] UnitofMeasure choices are "SLA" (specific leakage area) or "ACHnatural" (natural air changes per hour).
  .. [#attic_value] If there are multiple vented attics, they must all have the same value.
                    Default based on `ANSI/RESNET/ICC 301-2025 Table 402.2(1) <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2_Tbl402.2_1>`_ for the Reference Home attic.

HPXML Foundations
*****************

If the dwelling unit has a conditioned basement, additional information is entered in ``/HPXML/Building/BuildingDetails/Enclosure/Foundations/Foundation[FoundationType/Basement[Conditioned='true']]``.

  ============================  =======  =====  ====================  ========  =======  ===============================================
  Element                       Type     Units  Constraints           Required  Default  Notes
  ============================  =======  =====  ====================  ========  =======  ===============================================
  ``WithinInfiltrationVolume``  boolean         See [#fnd_cbsmtvol]_  No        true     Whether door/hatch to conditioned space open during blower door test
  ============================  =======  =====  ====================  ========  =======  ===============================================

  .. [#fnd_cbsmtvol] If there are multiple conditioned basements, they must all have the same value.
                     See Infiltration Volume in `ANSI/RESNET/ICC 380-2025 Definitions <https://codes.iccsafe.org/content/RESNET3802025P1/chapter-3-definitions#RESNET3802025P1_Ch03_Sec301.1>`_ for more information.

If the dwelling unit has an unconditioned basement, additional information is entered in ``/HPXML/Building/BuildingDetails/Enclosure/Foundations/Foundation[FoundationType/Basement[Conditioned='false']]``.

  ============================  =======  =====  ====================  ========  =======  ===============================================
  Element                       Type     Units  Constraints           Required  Default  Notes
  ============================  =======  =====  ====================  ========  =======  ===============================================
  ``WithinInfiltrationVolume``  boolean         See [#fnd_ubsmtvol]_  No        false    Whether door/hatch to conditioned space open during blower door test
  ============================  =======  =====  ====================  ========  =======  ===============================================

  .. [#fnd_ubsmtvol] If there are multiple unconditioned basements, they must all have the same value.
                     See Infiltration Volume in `ANSI/RESNET/ICC 380-2025 Definitions <https://codes.iccsafe.org/content/RESNET3802025P1/chapter-3-definitions#RESNET3802025P1_Ch03_Sec301.1>`_ for more information.

If the dwelling unit has an unvented crawlspace, additional information is entered in ``/HPXML/Building/BuildingDetails/Enclosure/Foundations/Foundation[FoundationType/Crawlspace[Vented='false']]``.

  ============================  =======  =====  =====================  ========  =======  ===============================================
  Element                       Type     Units  Constraints            Required  Default  Notes
  ============================  =======  =====  =====================  ========  =======  ===============================================
  ``WithinInfiltrationVolume``  boolean         See [#fnd_ucrawlvol]_  No        false    Whether door/hatch to conditioned space open during blower door test
  ============================  =======  =====  =====================  ========  =======  ===============================================

  .. [#fnd_ucrawlvol] If there are multiple unvented crawlspaces, they must all have the same value.
                      See Infiltration Volume in `ANSI/RESNET/ICC 380-2025 Definitions <https://codes.iccsafe.org/content/RESNET3802025P1/chapter-3-definitions#RESNET3802025P1_Ch03_Sec301.1>`_ for more information.

If the dwelling unit has a vented crawlspace, additional information is entered in ``/HPXML/Building/BuildingDetails/Enclosure/Foundations/Foundation[FoundationType/Crawlspace[Vented="true"]]/VentilationRate``.

  =================  ======  =====  =================  ========  ===================  ==========================
  Element            Type    Units  Constraints        Required  Default              Notes
  =================  ======  =====  =================  ========  ===================  ==========================
  ``UnitofMeasure``  string         SLA                No        SLA                  Units for ventilation rate (specific leakage area)
  ``Value``          double         > 0 [#fnd_value]_  No        1/150 [#fnd_value]_  Value for ventilation rate
  =================  ======  =====  =================  ========  ===================  ==========================

  .. [#fnd_value] If there are multiple vented crawlspaces, they must all have the same value.
                  Default based on `ANSI/RESNET/ICC 301-2025 Table 402.2(1) <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2_Tbl402.2_1>`_ for the Reference Home crawlspace.

If the dwelling has a manufactured home belly-and-wing foundation, additional information is entered in ``/HPXML/Building/BuildingDetails/Enclosure/Foundations/Foundation/FoundationType/BellyAndWing``.

  ================  =======  =====  =================  ========  =======  =================
  Element           Type     Units  Constraints        Required  Default  Notes
  ================  =======  =====  =================  ========  =======  =================
  ``SkirtPresent``  boolean         See [#fnd_skirt]_  No        true     Presence of skirt
  ================  =======  =====  =================  ========  =======  =================

  .. [#fnd_skirt] If there are multiple manufactured home belly-and-wing foundations, they must all have the same value.
                  When a skirt is present, it is assumed that the foundation does not have exposure to wind.

HPXML Roofs
***********

Each pitched or flat roof surface that is exposed to ambient conditions is entered as a ``/HPXML/Building/BuildingDetails/Enclosure/Roofs/Roof``.

For a multifamily building where the dwelling unit has another dwelling unit above it, the surface between the two dwelling units should be considered a ``Floor`` and not a ``Roof``.

  ======================================  =================  ================  ====================================  ==================  ==============================  ==================================
  Element                                 Type               Units             Constraints                           Required            Default                         Notes
  ======================================  =================  ================  ====================================  ==================  ==============================  ==================================
  ``SystemIdentifier``                    id                                                                         Yes                                                 Unique identifier
  ``AttachedToSpace``                     idref                                ``Space`` (conditioned)               See [#roof_space]_                                  ID of attached space
  ``InteriorAdjacentTo``                  string                               See [#roof_intadj]_                   Yes                                                 Interior adjacent space type
  ``Area``                                double             ft2               > 0                                   Yes                                                 Gross area (including skylights)
  ``Azimuth`` or ``Orientation``          integer or string  deg or direction  >= 0, <= 359 or See [#roof_orient]_   No                  See [#roof_orient]_             Direction (clockwise from North)
  ``RoofType``                            string                               See [#roof_rooftype]_                 No                  asphalt or fiberglass shingles  Roof type
  ``CoolRoof``                            boolean                                                                    No                                                  Only used to default roof color
  ``RoofColor`` or ``SolarAbsorptance``   string or double                     See [#roof_roofcolor]_ or >= 0, <= 1  No                  medium (or white if cool roof)  Roof color or solar absorptance of outermost material
  ``Emittance``                           double                               >= 0, <= 1                            No                  0.90                            Emittance of outermost material
  ``InteriorFinish/Type``                 string                               See [#roof_finish]_                   No                  See [#roof_finish]_             Interior finish material
  ``InteriorFinish/Thickness``            double             in                >= 0                                  No                  0.5                             Interior finish thickness
  ``Pitch``                               double             ?/12              >= 0                                  Yes                                                 Pitch [#roof_pitch]_
  ``RadiantBarrier``                      boolean                                                                    No                  false                           Presence of radiant barrier [#roof_radbarr]_
  ``RadiantBarrierGrade``                 integer                              >= 1, <= 3                            No                  1                               Radiant barrier installation grade
  ``Insulation/SystemIdentifier``         id                                                                         Yes                                                 Unique identifier
  ``Insulation/AssemblyEffectiveRValue``  double             F-ft2-hr/Btu      > 0                                   Yes                                                 Assembly R-value [#roof_rvalue]_
  ======================================  =================  ================  ====================================  ==================  ==============================  ==================================

  .. [#roof_space] AttachedToSpace only required if conditioned zones are specified (see :ref:`zones_spaces`) and the surface is adjacent to conditioned space.
  .. [#roof_intadj] InteriorAdjacentTo choices are "attic - vented", "attic - unvented", "conditioned space", or "garage".
                    See :ref:`hpxml_locations` for descriptions.
  .. [#roof_orient] Orientation choices are "northeast", "east", "southeast", "south", "southwest", "west", "northwest", or "north".
                    If neither Azimuth nor Orientation provided, and it's a *pitched* roof, modeled as four surfaces of equal area facing every direction.
                    Azimuth/Orientation is irrelevant for *flat* roofs.
  .. [#roof_rooftype] RoofType choices are "asphalt or fiberglass shingles", "wood shingles or shakes", "shingles", "slate or tile shingles", "metal surfacing", "plastic/rubber/synthetic sheeting", "expanded polystyrene sheathing", or "concrete".
  .. [#roof_roofcolor] RoofColor choices are "dark", "medium dark", "medium", "medium light", "light", "white", or "reflective".
                       If SolarAbsorptance not provided, defaults based on RoofType and RoofColor:

                       \- **asphalt or fiberglass shingles**: dark=0.92, medium dark=0.89, medium=0.85, medium light=0.80, light=0.75, white=0.75, reflective=0.25

                       \- **wood shingles or shakes**: dark=0.92, medium dark=0.89, medium=0.85, medium light=0.80, light=0.75, white=0.75, reflective=0.25

                       \- **shingles**: dark=0.92, medium dark=0.89, medium=0.85, medium light=0.80, light=0.75, white=0.75, reflective=0.25

                       \- **slate or tile shingles**: dark=0.85, medium dark=0.80, medium=0.75, medium light=0.65, light=0.40, white=0.30, reflective=0.25

                       \- **metal surfacing**: dark=0.90, medium dark=0.80, medium=0.70, medium light=0.60, light=0.50, white=0.35, reflective=0.25

                       \- **plastic/rubber/synthetic sheeting**: dark=0.90, medium dark=0.78, medium=0.65, medium light=0.53, light=0.40, white=0.30, reflective=0.25

                       \- **expanded polystyrene sheathing**: dark=0.92, medium dark=0.89, medium=0.85, medium light=0.80, light=0.75, white=0.75, reflective=0.25

                       \- **concrete**: dark=0.85, medium dark=0.80, medium=0.75, medium light=0.65, light=0.40, white=0.30, reflective=0.25

  .. [#roof_finish] InteriorFinish/Type choices are "gypsum board", "gypsum composite board", "plaster", "wood", or "not present".
                    Defaults to "gypsum board" if adjacent to conditioned space, otherwise "not present".
  .. [#roof_pitch] Pitch is entered as vertical rise in inches for every 12 inches of horizontal run.
                   For example, 6.0 means a 6/12 roof, which has a 26.57-degree roof slope.
  .. [#roof_radbarr] RadiantBarrier intended for attic roofs. Model assumes an emittance of 0.05.
  .. [#roof_rvalue] AssemblyEffectiveRValue includes all material layers and interior/exterior air films.
                    It should also include the effects of insulation gaps (installation grading) and/or compressed insulation in cavities per `ANSI/RESNET/ICC 301-2025 Appendix A <https://codes.iccsafe.org/content/RESNET3012025V1.0/appendix-a-normative-inspection-procedures-for-insulation-grading-and-assessment>`_.

HPXML Rim Joists
****************

Each rim joist surface (i.e., the perimeter of floor joists typically found between stories of a building or on top of a foundation wall) is entered as a ``/HPXML/Building/BuildingDetails/Enclosure/RimJoists/RimJoist``.

  ======================================  =================  ================  ==================================  =================  ==================  ==============================
  Element                                 Type               Units             Constraints                         Required           Default             Notes
  ======================================  =================  ================  ==================================  =================  ==================  ==============================
  ``SystemIdentifier``                    id                                                                       Yes                                    Unique identifier
  ``AttachedToSpace``                     idref                                ``Space`` (conditioned)             See [#rim_space]_                      ID of attached space
  ``ExteriorAdjacentTo``                  string                               See [#rim_extadj]_                  Yes                                    Exterior adjacent space type
  ``InteriorAdjacentTo``                  string                               See [#rim_intadj]_                  Yes                                    Interior adjacent space type
  ``Area``                                double             ft2               > 0                                 Yes                                    Gross area
  ``Azimuth`` or ``Orientation``          integer or string  deg or direction  >= 0, <= 359 or See [#rim_orient]_  No                 See [#rim_orient]_  Direction (clockwise from North)
  ``Siding``                              string                               See [#rim_siding]_                  No                 wood siding         Siding material
  ``Color`` or ``SolarAbsorptance``       string or double                     See [#rim_color]_ or >= 0, <= 1     No                 medium              Color or solar absorptance of outermost material
  ``Emittance``                           double                               >= 0, <= 1                          No                 0.90                Emittance of outermost material
  ``Insulation/SystemIdentifier``         id                                                                       Yes                                    Unique identifier
  ``Insulation/AssemblyEffectiveRValue``  double             F-ft2-hr/Btu      > 0                                 Yes                                    Assembly R-value [#rim_rvalue]_
  ======================================  =================  ================  ==================================  =================  ==================  ==============================

  .. [#rim_space] AttachedToSpace only required if conditioned zones are specified (see :ref:`zones_spaces`) and the surface is adjacent to conditioned space (and not adiabatic).
  .. [#rim_extadj] ExteriorAdjacentTo choices are "outside", "attic - vented", "attic - unvented", "basement - conditioned", "basement - unconditioned", "crawlspace - vented", "crawlspace - unvented", "garage", "other housing unit", "other heated space", "other multifamily buffer space", or "other non-freezing space".
                   See :ref:`hpxml_locations` for descriptions.
  .. [#rim_intadj] InteriorAdjacentTo choices are "conditioned space", "attic - vented", "attic - unvented", "basement - conditioned", "basement - unconditioned", "crawlspace - vented", "crawlspace - unvented", or "garage".
                   See :ref:`hpxml_locations` for descriptions.
  .. [#rim_orient] Orientation choices are "northeast", "east", "southeast", "south", "southwest", "west", "northwest", or "north".
                   If neither Azimuth nor Orientation provided, and it's an *exterior* rim joist, modeled as four surfaces of equal area facing every direction.
                   Azimuth/Orientation is irrelevant for *interior* rim joists.
  .. [#rim_siding] Siding choices are "wood siding", "vinyl siding", "stucco", "fiber cement siding", "brick veneer", "stone veneer", "aluminum siding", "masonite siding", "composite shingle siding", "asbestos siding", "synthetic stucco", or "not present".
  .. [#rim_color] Color choices are "dark", "medium dark", "medium", "medium light", "light", "white", or "reflective".
                  If SolarAbsorptance not provided, defaults the same as :ref:`hpxml_walls`.
  .. [#rim_rvalue] AssemblyEffectiveRValue includes all material layers and interior/exterior air films.
                   It should also include the effects of insulation gaps (installation grading) and/or compressed insulation in cavities per `ANSI/RESNET/ICC 301-2025 Appendix A <https://codes.iccsafe.org/content/RESNET3012025V1.0/appendix-a-normative-inspection-procedures-for-insulation-grading-and-assessment>`_.

.. _hpxml_walls:

HPXML Walls
***********

Each wall surface is entered as a ``/HPXML/Building/BuildingDetails/Enclosure/Walls/Wall``.

  ======================================  =================  ================  ===================================  ==================  ===================  ====================================
  Element                                 Type               Units             Constraints                          Required            Default              Notes
  ======================================  =================  ================  ===================================  ==================  ===================  ====================================
  ``SystemIdentifier``                    id                                                                        Yes                                      Unique identifier
  ``AttachedToSpace``                     idref                                ``Space`` (conditioned)              See [#wall_space]_                       ID of attached space
  ``ExteriorAdjacentTo``                  string                               See [#wall_extadj]_                  Yes                                      Exterior adjacent space type
  ``InteriorAdjacentTo``                  string                               See [#wall_intadj]_                  Yes                                      Interior adjacent space type
  ``WallType``                            element                              See [#wall_walltype]_                Yes                                      Wall type (for thermal mass)
  ``Area``                                double             ft2               > 0                                  Yes                                      Gross area (including doors/windows)
  ``Azimuth`` or ``Orientation``          integer or string  deg or direction  >= 0, <= 359 or See [#wall_orient]_  No                  See [#wall_orient]_  Direction (clockwise from North)
  ``Siding``                              string                               See [#wall_siding]_                  No                  wood siding          Siding material
  ``Color`` or ``SolarAbsorptance``       string or double                     See [#wall_color]_ or >= 0, <= 1     No                  medium               Color or solar absorptance of outermost material
  ``Emittance``                           double                               >= 0, <= 1                           No                  0.90                 Emittance of outermost material
  ``InteriorFinish/Type``                 string                               See [#wall_finish]_                  No                  See [#wall_finish]_  Interior finish material
  ``InteriorFinish/Thickness``            double             in                >= 0                                 No                  0.5                  Interior finish thickness
  ``RadiantBarrier``                      boolean                                                                   No                  false                Presence of radiant barrier [#wall_radbarr]_
  ``RadiantBarrierGrade``                 integer                              >= 1, <= 3                           No                  1                    Radiant barrier installation grade
  ``Insulation/SystemIdentifier``         id                                                                        Yes                                      Unique identifier
  ``Insulation/AssemblyEffectiveRValue``  double             F-ft2-hr/Btu      > 0                                  Yes                                      Assembly R-value [#wall_rvalue]_
  ======================================  =================  ================  ===================================  ==================  ===================  ====================================

  .. [#wall_space] AttachedToSpace only required if conditioned zones are specified (see :ref:`zones_spaces`) and the surface is adjacent to conditioned space (and not adiabatic).
  .. [#wall_extadj] ExteriorAdjacentTo choices are "outside", "attic - vented", "attic - unvented", "basement - conditioned", "basement - unconditioned", "crawlspace - vented", "crawlspace - unvented", "garage", "other housing unit", "other heated space", "other multifamily buffer space", or "other non-freezing space".
                    See :ref:`hpxml_locations` for descriptions.
  .. [#wall_intadj] InteriorAdjacentTo choices are "conditioned space", "attic - vented", "attic - unvented", "basement - conditioned", "basement - unconditioned", "crawlspace - vented", "crawlspace - unvented", or "garage".
                    See :ref:`hpxml_locations` for descriptions.
  .. [#wall_walltype] WallType child element choices are ``WoodStud``, ``DoubleWoodStud``, ``ConcreteMasonryUnit``, ``StructuralInsulatedPanel``, ``InsulatedConcreteForms``, ``SteelFrame``, ``SolidConcrete``, ``StructuralBrick``, ``StrawBale``, ``Stone``, ``LogWall``, or ``Adobe``.
  .. [#wall_orient] Orientation choices are "northeast", "east", "southeast", "south", "southwest", "west", "northwest", or "north".
                    If neither Azimuth nor Orientation provided, and it's an *exterior* wall, modeled as four surfaces of equal area facing every direction.
                    Azimuth/Orientation is irrelevant for *interior* walls (e.g., between conditioned space and garage).
  .. [#wall_siding] Siding choices are "wood siding", "vinyl siding", "stucco", "fiber cement siding", "brick veneer", "stone veneer", "aluminum siding", "masonite siding", "composite shingle siding", "asbestos siding", "synthetic stucco", or "not present".
  .. [#wall_color] Color choices are "dark", "medium dark", "medium", "medium light", "light", "white", or "reflective".
                   If SolarAbsorptance not provided, defaults based on Color: dark=0.90, medium dark=0.80, medium=0.70, medium light=0.63, light=0.55, white=0.35, reflective=0.25.
  .. [#wall_finish] InteriorFinish/Type choices are "gypsum board", "gypsum composite board", "plaster", "wood", or "not present".
                    Defaults to "gypsum board" if adjacent to conditioned space, otherwise "not present".
  .. [#wall_radbarr] RadiantBarrier intended for attic gable walls. Model assumes an emittance of 0.05.
  .. [#wall_rvalue] AssemblyEffectiveRValue includes all material layers and interior/exterior air films.
                    It should also include the effects of insulation gaps (installation grading) and/or compressed insulation in cavities per `ANSI/RESNET/ICC 301-2025 Appendix A <https://codes.iccsafe.org/content/RESNET3012025V1.0/appendix-a-normative-inspection-procedures-for-insulation-grading-and-assessment>`_.

HPXML Foundation Walls
**********************

Each foundation wall surface is entered as a ``/HPXML/Building/BuildingDetails/Enclosure/FoundationWalls/FoundationWall``.
Any wall surface in contact with the ground is considered a foundation wall.

  ==============================================================  =================  ================  ====================================  ====================  ====================  ====================================
  Element                                                         Type               Units             Constraints                           Required              Default               Notes
  ==============================================================  =================  ================  ====================================  ====================  ====================  ====================================
  ``SystemIdentifier``                                            id                                                                         Yes                                         Unique identifier
  ``AttachedToSpace``                                             idref                                ``Space`` (conditioned)               See [#fwall_space]_                         ID of attached space
  ``ExteriorAdjacentTo``                                          string                               See [#fwall_extadj]_                  Yes                                         Exterior adjacent space type
  ``InteriorAdjacentTo``                                          string                               See [#fwall_intadj]_                  Yes                                         Interior adjacent space type
  ``Type``                                                        string                               See [#fwall_type]_                    No                    solid concrete        Type of material
  ``Height``                                                      double             ft                > 0                                   Yes                                         Total height
  ``Area`` or ``Length``                                          double             ft2 or ft         > 0                                   Yes                                         Gross area (including doors/windows) or length
  ``Azimuth`` or ``Orientation``                                  integer or string  deg or direction  >= 0, <= 359 or See [#fwall_orient]_  No                    See [#fwall_orient]_  Direction (clockwise from North)
  ``Thickness``                                                   double             in                > 0                                   No                    8.0                   Thickness excluding interior framing
  ``DepthBelowGrade``                                             double             ft                >= 0, <= Height                       Yes                                         Depth below grade [#fwall_depth]_
  ``InteriorFinish/Type``                                         string                               See [#fwall_finish]_                  No                    See [#fwall_finish]_  Interior finish material
  ``InteriorFinish/Thickness``                                    double             in                >= 0                                  No                    0.5                   Interior finish thickness
  ``Insulation/SystemIdentifier``                                 id                                                                         Yes                                         Unique identifier
  ``Insulation/Layer[InstallationType="continuous - interior"]``  element                                                                    See [#fwall_layer]_                         Interior insulation layer
  ``Insulation/Layer[InstallationType="continuous - exterior"]``  element                                                                    See [#fwall_layer]_                         Exterior insulation layer
  ``Insulation/AssemblyEffectiveRValue``                          double             F-ft2-hr/Btu      > 0                                   See [#fwall_rvalue]_                        Assembly R-value
  ==============================================================  =================  ================  ====================================  ====================  ====================  ====================================

  .. [#fwall_space] AttachedToSpace only required if conditioned zones are specified (see :ref:`zones_spaces`) and the surface is adjacent to conditioned space (and not adiabatic).
  .. [#fwall_extadj] ExteriorAdjacentTo choices are "ground", "basement - conditioned", "basement - unconditioned", "crawlspace - vented", "crawlspace - unvented", "garage", "other housing unit", "other heated space", "other multifamily buffer space", or "other non-freezing space".
                     See :ref:`hpxml_locations` for descriptions.
                     Interior foundation walls (e.g., between basement and crawlspace) should **not** use "ground" even if the foundation wall has some contact with the ground due to the difference in below-grade depths of the two adjacent spaces.
  .. [#fwall_intadj] InteriorAdjacentTo choices are "basement - conditioned", "basement - unconditioned", "crawlspace - vented", "crawlspace - unvented", or "garage".
                     See :ref:`hpxml_locations` for descriptions.
  .. [#fwall_type] Type choices are "solid concrete", "concrete block", "concrete block foam core", "concrete block vermiculite core", "concrete block perlite core", "concrete block solid core", "double brick", or "wood".
  .. [#fwall_orient] Orientation choices are "northeast", "east", "southeast", "south", "southwest", "west", "northwest", or "north".
                     If neither Azimuth nor Orientation provided, and it's an *exterior* foundation wall, modeled as four surfaces of equal area facing every direction.
                     Azimuth/Orientation is irrelevant for *interior* foundation walls (e.g., between basement and garage).
  .. [#fwall_depth] For exterior foundation walls, depth below grade is relative to the ground plane.
                    For interior foundation walls, depth below grade is the vertical span of foundation wall in contact with the ground.
                    For example, an interior foundation wall between an 8 ft conditioned basement and a 3 ft crawlspace has a height of 8 ft and a depth below grade of 5 ft.
                    Alternatively, an interior foundation wall between an 8 ft conditioned basement and an 8 ft unconditioned basement has a height of 8 ft and a depth below grade of 0 ft.
  .. [#fwall_finish] InteriorFinish/Type choices are "gypsum board", "gypsum composite board", "plaster", "wood", or "not present".
                     Defaults to "gypsum board" if adjacent to conditioned space, otherwise "not present".
  .. [#fwall_layer] Layer only required if AssemblyEffectiveRValue is not provided.
  .. [#fwall_rvalue] AssemblyEffectiveRValue only required if Layer elements are not provided.
                     It includes all material layers and the interior air film; it should **not** include the exterior air film (for any above-grade exposure) or any soil thermal resistance.
                     It should also include the effects of insulation gaps (installation grading) and/or compressed insulation in cavities per `ANSI/RESNET/ICC 301-2025 Appendix A <https://codes.iccsafe.org/content/RESNET3012025V1.0/appendix-a-normative-inspection-procedures-for-insulation-grading-and-assessment>`_.

If insulation layers are provided, additional information is entered in each ``FoundationWall/Insulation/Layer``.

  ================================  ======  ============  ======================  ========  =======  =====================================================================
  Element                           Type    Units         Constraints             Required  Default  Notes
  ================================  ======  ============  ======================  ========  =======  =====================================================================
  ``NominalRValue``                 double  F-ft2-hr/Btu  >= 0                    Yes                R-value of the foundation wall insulation; use zero if no insulation
  ``DistanceToTopOfInsulation``     double  ft            >= 0                    No        0        Vertical distance from top of foundation wall to top of insulation
  ``DistanceToBottomOfInsulation``  double  ft            See [#fwall_insulbot]_  No        Height   Vertical distance from top of foundation wall to bottom of insulation
  ================================  ======  ============  ======================  ========  =======  =====================================================================

  .. [#fwall_insulbot] DistanceToBottomOfInsulation must be greater than or equal to DistanceToTopOfInsulation and less than or equal to FoundationWall/Height.

HPXML Floors
************

Each floor/ceiling surface that is not in contact with the ground (Slab) nor adjacent to ambient conditions above (Roof) is entered as a ``/HPXML/Building/BuildingDetails/Enclosure/Floors/Floor``.

  ======================================  =======  ============  =======================  =======================  ====================  ============================
  Element                                 Type     Units         Constraints              Required                 Default               Notes
  ======================================  =======  ============  =======================  =======================  ====================  ============================
  ``SystemIdentifier``                    id                                              Yes                                            Unique identifier
  ``AttachedToSpace``                     idref                  ``Space`` (conditioned)  See [#floor_space]_                            ID of attached space
  ``ExteriorAdjacentTo``                  string                 See [#floor_extadj]_     Yes                                            Exterior adjacent space type
  ``InteriorAdjacentTo``                  string                 See [#floor_intadj]_     Yes                                            Interior adjacent space type
  ``FloorOrCeiling``                      string                 See [#floor_floorceil]_  See [#floor_floorceil]_                        Floor or ceiling from the perspective of the conditioned space
  ``FloorType``                           element                See [#floor_floortype]_  Yes                                            Floor type (for thermal mass)
  ``Area``                                double   ft2           > 0                      Yes                                            Gross area (including skylights for ceilings)
  ``InteriorFinish/Type``                 string                 See [#floor_finish]_     No                       See [#floor_finish]_  Interior finish material
  ``InteriorFinish/Thickness``            double   in            >= 0                     No                       0.5                   Interior finish thickness
  ``RadiantBarrier``                      boolean                                         No                       false                 Presence of radiant barrier [#floor_radbarr]_
  ``RadiantBarrierGrade``                 integer                >= 1, <= 3               No                       1                     Radiant barrier installation grade
  ``Insulation/SystemIdentifier``         id                                              Yes                                            Unique identifier
  ``Insulation/AssemblyEffectiveRValue``  double   F-ft2-hr/Btu  > 0                      Yes                                            Assembly R-value [#floor_rvalue]_
  ======================================  =======  ============  =======================  =======================  ====================  ============================

  .. [#floor_space] AttachedToSpace only required if conditioned zones are specified (see :ref:`zones_spaces`) and the surface is adjacent to conditioned space (and not adiabatic).
  .. [#floor_extadj] ExteriorAdjacentTo choices are "outside", "attic - vented", "attic - unvented", "basement - conditioned", "basement - unconditioned", "crawlspace - vented", "crawlspace - unvented", "garage", "other housing unit", "other heated space", "other multifamily buffer space", "other non-freezing space", or "manufactured home underbelly".
                     See :ref:`hpxml_locations` for descriptions.
  .. [#floor_intadj] InteriorAdjacentTo choices are "conditioned space", "attic - vented", "attic - unvented", "basement - conditioned", "basement - unconditioned", "crawlspace - vented", "crawlspace - unvented", or "garage".
                     See :ref:`hpxml_locations` for descriptions.
  .. [#floor_floorceil] FloorOrCeiling choices are "floor" or "ceiling".
                        Only required for floors adjacent to "other housing unit", "other heated space", "other multifamily buffer space", or "other non-freezing space".
  .. [#floor_floortype] FloorType child element choices are ``WoodFrame``, ``StructuralInsulatedPanel``, ``SteelFrame``, or ``SolidConcrete``.
  .. [#floor_finish] InteriorFinish/Type choices are "gypsum board", "gypsum composite board", "plaster", "wood", or "not present".
                     Defaults to "gypsum board" if adjacent to conditioned space and the surface is a ceiling, otherwise "not present".
  .. [#floor_radbarr] RadiantBarrier intended for attic floors. Model assumes an emittance of 0.5 (reduced effectiveness due to accumulation of dust) per `an ORNL article on radiant barriers <https://web.ornl.gov/sci/buildings/tools/radiant/rb2/>`_.
  .. [#floor_rvalue] AssemblyEffectiveRValue includes all material layers and interior/exterior air films.
                     It should also include the effects of insulation gaps (installation grading), compressed insulation in cavities, and/or reduced attic floor insulation thickness at the eaves per `ANSI/RESNET/ICC 301-2025 Appendix A <https://codes.iccsafe.org/content/RESNET3012025V1.0/appendix-a-normative-inspection-procedures-for-insulation-grading-and-assessment>`_ and `ANSI/RESNET/ICC 301-2025 Section 402.2.2 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2.2>`_.
                     For a manufactured home belly where the area of the belly wrap is different and usually greater than the floor area, the AssemblyEffectiveRValue should be adjusted to account for the surface area of the belly wrap and insulation.

HPXML Slabs
***********

Each space type that borders the ground (i.e., basement, crawlspace, garage, and slab-on-grade foundation) should have a slab entered as an ``/HPXML/Building/BuildingDetails/Enclosure/Slabs/Slab``.

  ================================================================  =======  ============  =======================  ======================  ======================  ===============================================================
  Element                                                           Type     Units         Constraints              Required                Default                 Notes
  ================================================================  =======  ============  =======================  ======================  ======================  ===============================================================
  ``SystemIdentifier``                                              id                                              Yes                                             Unique identifier
  ``AttachedToSpace``                                               idref                  ``Space`` (conditioned)  See [#slab_space]_                              ID of attached space
  ``InteriorAdjacentTo``                                            string                 See [#slab_intadj]_      Yes                                             Interior adjacent space type
  ``Area``                                                          double   ft2           > 0                      Yes                                             Gross area
  ``Thickness``                                                     double   in            >= 0                     No                      See [#slab_thickness]_  Thickness
  ``ExposedPerimeter``                                              double   ft            >= 0                     Yes                                             Perimeter exposed to ambient conditions [#slab_perimeter]_
  ``DepthBelowGrade``                                               double   ft            >= 0                     No                      See [#slab_depth]_      Depth from the top of the slab surface to grade
  ``PerimeterInsulation/SystemIdentifier``                          id                                              Yes                                             Unique identifier
  ``PerimeterInsulation/Layer/NominalRValue``                       double   F-ft2-hr/Btu  >= 0                     Yes                                             R-value of vertical insulation (see figure below)
  ``PerimeterInsulation/Layer/InsulationDepth``                     double   ft            >= 0                     Yes                                             Depth from top of slab to bottom of vertical insulation
  ``ExteriorHorizontalInsulation/SystemIdentifier``                 id                                              See [#slab_systemid]_                           Unique identifier
  ``ExteriorHorizontalInsulation/Layer/NominalRValue``              double   F-ft2-hr/Btu  >= 0                     No                      0                       R-value of exterior horizontal insulation (see figure below) [#slab_nomrvalue]_
  ``ExteriorHorizontalInsulation/Layer/InsulationWidth``            double   ft            >= 0                     No                      0                       Width of exterior horizontal insulation from slab edge outward
  ``ExteriorHorizontalInsulation/Layer/InsulationDepthBelowGrade``  double   ft            >= 0                     No                      0                       Depth from grade to the top of exterior horizontal insulation
  ``UnderSlabInsulation/SystemIdentifier``                          id                                              Yes                                             Unique identifier
  ``UnderSlabInsulation/Layer/NominalRValue``                       double   F-ft2-hr/Btu  >= 0                     Yes                                             R-value of horizontal insulation (see figure below)
  ``UnderSlabInsulation/Layer/InsulationWidth``                     double   ft            >= 0                     See [#slab_insulwid]_                           Width from slab edge inward of horizontal insulation
  ``UnderSlabInsulation/Layer/InsulationSpansEntireSlab``           boolean                                         See [#slab_insulspan]_                          Whether horizontal insulation spans entire slab
  ``extension/GapInsulationRValue``                                 double   F-ft2-hr/Btu  >= 0                     No                      See [#slab_gaprvalue]_  R-value of gap insulation (see figure below)
  ``extension/CarpetFraction``                                      double   frac          >= 0, <= 1               No                      See [#slab_carpfrac]_   Fraction of slab covered by carpet
  ``extension/CarpetRValue``                                        double   F-ft2-hr/Btu  >= 0                     No                      See [#slab_carprval]_   Carpet R-value
  ================================================================  =======  ============  =======================  ======================  ======================  ===============================================================

  .. [#slab_space] AttachedToSpace only required if conditioned zones are specified (see :ref:`zones_spaces`) and the surface is adjacent to conditioned space.
  .. [#slab_intadj] InteriorAdjacentTo choices are "conditioned space", "basement - conditioned", "basement - unconditioned", "crawlspace - vented", "crawlspace - unvented", or "garage".
                    See :ref:`hpxml_locations` for descriptions.
  .. [#slab_thickness] If Thickness not provided, defaults to 0 when adjacent to crawlspace and 4 inches for all other cases.
                       For a crawlspace with a dirt floor, enter a thickness of zero.
  .. [#slab_perimeter] ExposedPerimeter includes any slab length that falls along the perimeter of the building's footprint (i.e., is exposed to ground or outdoor air conditions).
                       See the figure below for an example of calculating slab exposed perimeter.
  .. [#slab_depth] If DepthBelowGrade not provided, defaults to zero for foundation types without walls.
                   For foundation types with walls, DepthBelowGrade is ignored as the slab's position relative to grade is determined by the ``FoundationWall/DepthBelowGrade`` value(s).
  .. [#slab_systemid] SystemIdentifier only required if ExteriorHorizontalInsulation is provided.
  .. [#slab_nomrvalue] Exterior horizontal insulation (sometimes called wing or skirt insulation) is typically used `in colder regions with frost-susceptible soils to prevent the slab from heaving <https://framebuildingnews.com/below-grade-insulation-part-1/>`_.
  .. [#slab_insulwid] InsulationWidth only required if InsulationSpansEntireSlab=true is not provided.
  .. [#slab_insulspan] InsulationSpansEntireSlab=true only required if InsulationWidth is not provided.
  .. [#slab_gaprvalue] If GapInsulationRValue not provided, defaults to 5.0 if there is under slab (horizontal) insulation, otherwise 0.0.
  .. [#slab_carpfrac] If CarpetFraction not provided, defaults to 0.8 when adjacent to conditioned space, otherwise 0.0.
  .. [#slab_carprval] If CarpetRValue not provided, defaults to 2.0 when adjacent to conditioned space, otherwise 0.0.

An example of calculating slab exposed perimeter is shown below:

.. image:: images/slab_exposed_perimeter.png
   :align: center

As illustrated above, basement slab edge adjacent to a garage slab or crawlspace is not considered exposed perimeter.
It is quite uncommon for a slab to have an exposed perimeter of zero.
Heat transfer is only calculated for the length of exposed perimeter; the rest of the perimeter is assumed to have minimal heat transfer.

Slab insulation locations can be visualized in the figure below:

.. image:: images/slab.png
   :align: center

.. _windowinputs:

HPXML Windows
*************

Each window or glass door area is entered as a ``/HPXML/Building/BuildingDetails/Enclosure/Windows/Window``.

  ==================================  =================  ================  ==================================  ========  =========  =============================================================
  Element                             Type               Units             Constraints                         Required  Default    Notes
  ==================================  =================  ================  ==================================  ========  =========  =============================================================
  ``SystemIdentifier``                id                                                                       Yes                  Unique identifier
  ``Area``                            double             ft2               > 0                                 Yes                  Total area [#win_area]_
  ``Azimuth`` or ``Orientation``      integer or string  deg or direction  >= 0, <= 359 or See [#win_orient]_  Yes                  Direction (clockwise from North)
  ``UFactor`` and/or ``GlassLayers``  double or string   Btu/F-ft2-hr      > 0 or See [#win_ufactor]_          Yes                  Full-assembly NFRC U-factor or glass layers description
  ``SHGC`` and/or ``GlassLayers``     double or string                     > 0, < 1                            Yes                  Full-assembly NFRC solar heat gain coefficient or glass layers description
  ``ExteriorShading``                 element                                                                  No        <none>     Presence of :ref:`exterior shading <window_exterior_shading>`
  ``InteriorShading``                 element                                                                  No        <present>  Presence of :ref:`interior shading <window_interior_shading>`
  ``InsectScreen``                    element                                                                  No        <none>     Presence of :ref:`insect screen <window_insect_screen>`
  ``StormWindow``                     element                                                                  No        <none>     Presence of :ref:`storm window <window_storm>`
  ``Overhangs``                       element                                                                  No        <none>     Presence of :ref:`overhangs <window_overhangs>` (including roof eaves)
  ``FractionOperable``                double             frac              >= 0, <= 1                          No        0.67       Operable fraction [#win_operable]_
  ``AttachedToWall``                  idref                                ``Wall`` or ``FoundationWall``      Yes                  ID of attached wall
  ==================================  =================  ================  ==================================  ========  =========  =============================================================

  .. [#win_area] For bay or garden windows, this should represent the *total* area, not just the primary flat exposure.
                 The ratio of total area to primary flat exposure is typically around 1.15 for bay windows and 2.0 for garden windows.
  .. [#win_orient] Orientation choices are "northeast", "east", "southeast", "south", "southwest", "west", "northwest", or "north".
  .. [#win_ufactor] GlassLayers choices are "single-pane", "double-pane", "triple-pane", or "glass block".
                    If provided, additional inputs are described in :ref:`window_lookup`.
  .. [#win_operable] FractionOperable reflects whether the windows are operable (can be opened), not how they are used by the occupants.
                     If a ``Window`` represents a single window, the value should be 0 or 1.
                     If a ``Window`` represents multiple windows, the value is calculated as the total window area for any operable windows divided by the total window area.
                     The total open window area for natural ventilation is calculated using A) the operable fraction, B) the assumption that 50% of the area of operable windows can be open, and C) the assumption that 20% of that openable area is actually opened by occupants whenever outdoor conditions are favorable for cooling.
                     See additional inputs in :ref:`natural_ventilation`.

.. _window_lookup:

UFactor/SHGC Lookup
~~~~~~~~~~~~~~~~~~~

If UFactor and/or SHGC are not provided and GlassLayers is not "glass block", additional information is entered in ``Window``.

  ============================  =======  =====  ===========================  ========  ==========================  =======================================================
  Element                       Type     Units  Constraints                  Required  Default                     Notes
  ============================  =======  =====  ===========================  ========  ==========================  =======================================================
  ``FrameType``                 element         See [#winlookup_frametype]_  Yes                                   Type of frame
  ``FrameType/*/ThermalBreak``  boolean         See [#winlookup_thermbrk]_   No        See [#winlookup_thermbrk]_  Whether the Aluminum or Metal frame has a thermal break
  ``GlassType``                 string          See [#winlookup_glasstype]_  No        clear                       Type of glass
  ``GasFill``                   string          See [#winlookup_gasfill]_    No        See [#winlookup_gasfill]_   Type of gas inside double/triple-pane windows
  ============================  =======  =====  ===========================  ========  ==========================  =======================================================

  .. [#winlookup_frametype] FrameType child element choices are ``Aluminum``, ``Fiberglass``, ``Metal``, ``Vinyl``, or ``Wood``.
  .. [#winlookup_thermbrk] ThermalBreak is only valid if FrameType is ``Aluminum`` or ``Metal``.
                           If not provided, defaults to false for single-pane and true for double-pane.
  .. [#winlookup_glasstype] GlassType choices are "clear", "low-e", "low-e, high-solar-gain", "low-e, low-solar-gain", "tinted", "tinted/reflective", or "reflective".
  .. [#winlookup_gasfill] GasFill choices are "air", "argon", "krypton", "xenon", "nitrogen", or "other".
                          If not provided, defaults to "air" for double-pane, non-low-e windows and "argon" for double-pane, low-e or triple-pane windows.

If UFactor and/or SHGC are not provided, they are defaulted as follows:

  ===========  =======================  ============  =================================  =============  =======  ====
  GlassLayers  FrameType                ThermalBreak  GlassType                          GasFill        UFactor  SHGC
  ===========  =======================  ============  =================================  =============  =======  ====
  single-pane  Aluminum, Metal          false         "clear", "reflective"              --             1.27     0.75
  single-pane  Fiberglass, Vinyl, Wood  --            "clear", "reflective"              --             0.89     0.64
  single-pane  Aluminum, Metal          false         "tinted", "tinted/reflective"      --             1.27     0.64
  single-pane  Fiberglass, Vinyl, Wood  --            "tinted", "tinted/reflective"      --             0.89     0.54
  double-pane  Aluminum, Metal          false         "clear", "reflective"              air            0.81     0.67
  double-pane  Aluminum, Metal          true          "clear", "reflective"              air            0.60     0.67
  double-pane  Fiberglass, Vinyl, Wood  --            "clear", "reflective"              air            0.51     0.56
  double-pane  Aluminum, Metal          false         "tinted", "tinted/reflective"      air            0.81     0.55
  double-pane  Aluminum, Metal          true          "tinted", "tinted/reflective"      air            0.60     0.55
  double-pane  Fiberglass, Vinyl, Wood  --            "tinted", "tinted/reflective"      air            0.51     0.46
  double-pane  Fiberglass, Vinyl, Wood  --            "low-e", "low-e, high-solar-gain"  air            0.42     0.52
  double-pane  Aluminum, Metal          true          "low-e", "low-e, high-solar-gain"  <any but air>  0.47     0.62
  double-pane  Fiberglass, Vinyl, Wood  --            "low-e", "low-e, high-solar-gain"  <any but air>  0.39     0.52
  double-pane  Aluminum, Metal          false         "low-e, low-solar-gain"            air            0.67     0.37
  double-pane  Aluminum, Metal          true          "low-e, low-solar-gain"            air            0.47     0.37
  double-pane  Fiberglass, Vinyl, Wood  --            "low-e, low-solar-gain"            air            0.39     0.31
  double-pane  Fiberglass, Vinyl, Wood  --            "low-e, low-solar-gain"            <any but air>  0.36     0.31
  triple-pane  Fiberglass, Vinyl, Wood  --            "low-e", "low-e, high-solar-gain"  <any but air>  0.27     0.31
  glass block  --                       --            --                                 --             0.60     0.60
  ===========  =======================  ============  =================================  =============  =======  ====

.. warning::

  OpenStudio-HPXML will return an error if the combination of window properties is not in the above table.

.. _window_exterior_shading:

HPXML Exterior Shading
~~~~~~~~~~~~~~~~~~~~~~

If exterior shading is specified, additional information is entered in ``ExteriorShading``.
Either winter/summer shading coefficients can be directly provided, or they can be defaulted from the other inputs.

  ============================  ======  =====  ======================  ========  ==========================  =============================================================
  Element                       Type    Units  Constraints             Required  Default                     Notes
  ============================  ======  =====  ======================  ========  ==========================  =============================================================
  ``SystemIdentifier``          id                                     Yes                                   Unique identifier
  ``Type``                      string         See [#winextshd_type]_  No        See [#winextshd_type]_      Shading type
  ``SummerFractionCovered``     double  frac   >= 0, <= 1              No        See [#winextshd_sumfrac]_   Fraction of window area covered by shading in summer
  ``WinterFractionCovered``     double  frac   >= 0, <= 1              No        See [#winextshd_wintfrac]_  Fraction of window area covered by shading in winter
  ``SummerShadingCoefficient``  double  frac   >= 0, <= 1              No        See [#winextshd_sumcoef]_   Total summer shading coefficient for modeling (1=transparent, 0=opaque)
  ``WinterShadingCoefficient``  double  frac   >= 0, <= 1              No        See [#winextshd_wintcoef]_  Total winter shading coefficient for modeling (1=transparent, 0=opaque)
  ============================  ======  =====  ======================  ========  ==========================  =============================================================

  .. [#winextshd_type] Type choices are "external overhangs", "awnings", "solar screens", "solar film", "deciduous tree", "evergreen tree", "building", "other", "unknown", or "not present". "unknown" is treated as "not present".
                       If Type not provided, and either SummerShadingCoefficient or WinterShadingCoefficient not provided, defaults to "not present".
  .. [#winextshd_sumfrac] If SummerFractionCovered not provided, defaults to 1.0 for solar screens/solar film/overhangs/awnings and 0.5 for trees/other/building.
  .. [#winextshd_wintfrac] If WinterFractionCovered not provided, defaults to 1.0 for solar screens/solar film/overhangs/awnings, 0.5 for evergreen tree/other/building, and 0.25 for deciduous tree.
  .. [#winextshd_sumcoef] If SummerShadingCoefficient not provided, defaults to 1.0 if Type="not present" or "unknown", otherwise calculated as follows:

                          SummerShadingCoefficient = SummerFractionCovered * C1 + (1 - SummerFractionCovered) * 1.0

                          \- **external overhangs** or **awnings**: C1=0.0 (unless :ref:`window_overhangs` are specified, in which case geometric shading is explicitly modeled)

                          \- **solar screens**: C1=0.3 (Based on Table A.3.4 of `MulTEA Engineering Manual Version 1 <https://weatherization.ornl.gov/wp-content/uploads/2018/08/MulTEAEngineeringManualORNLTM2018-813.pdf>`_)

                          \- **solar film**: C1=0.7 (Based on Table A.3.4 of `MulTEA Engineering Manual Version 1 <https://weatherization.ornl.gov/wp-content/uploads/2018/08/MulTEAEngineeringManualORNLTM2018-813.pdf>`_)

                          \- **deciduous tree** or **evergreen tree**: C1=0.0

                          \- **building**: C1=0.0 (unless :ref:`neighbor_buildings` are specified, in which case geometric shading is explicitly modeled)

                          \- **other**: C1=0.5

  .. [#winextshd_wintcoef] If WinterShadingCoefficient not provided, defaults to 1.0 if Type="not present" or "unknown", otherwise calculated using same approach as SummerShadingCoefficient.

.. note::

  OpenStudio-HPXML directly uses only the ``SummerShadingCoefficient`` and ``WinterShadingCoefficient`` values (user provided or defaulted) in the energy model.
  Summer vs winter shading seasons are determined per :ref:`shadingcontrol`.

.. _window_interior_shading:

HPXML Interior Shading
~~~~~~~~~~~~~~~~~~~~~~

If interior shading is specified, additional information is entered in ``InteriorShading``.
Either winter/summer shading coefficients can be directly provided, or they can be defaulted from the other inputs.

  ============================  ======  =====  ===========================  ========  ==========================  =============================================================
  Element                       Type    Units  Constraints                  Required  Default                     Notes
  ============================  ======  =====  ===========================  ========  ==========================  =============================================================
  ``SystemIdentifier``          id                                          Yes                                   Unique identifier
  ``Type``                      string         See [#winintshd_type]_       No        See [#winintshd_type]_      Shading type
  ``BlindsSummerClosedOrOpen``  string         See [#winintshd_sumblind]_   No        half open                   Blinds position in summer (only used if shading type is blinds)
  ``BlindsWinterClosedOrOpen``  string         See [#winintshd_wintblind]_  No        half open                   Blinds position in winter (only used if shading type is blinds)
  ``SummerFractionCovered``     double  frac   >= 0, <= 1                   No        See [#winintshd_sumfrac]_   Fraction of window area covered by shading in summer
  ``WinterFractionCovered``     double  frac   >= 0, <= 1                   No        See [#winintshd_wintfrac]_  Fraction of window area covered by shading in winter
  ``SummerShadingCoefficient``  double  frac   >= 0, <= 1                   No        See [#winintshd_sumcoef]_   Total summer shading coefficient for modeling (1=transparent, 0=opaque)
  ``WinterShadingCoefficient``  double  frac   >= 0, <= 1                   No        See [#winintshd_wintcoef]_  Total winter shading coefficient for modeling (1=transparent, 0=opaque)
  ============================  ======  =====  ===========================  ========  ==========================  =============================================================

  .. [#winintshd_type] Type choices are "light blinds", "medium blinds", "dark blinds", "light shades", "medium shades", "dark shades", "light curtains", "medium curtains", "dark curtains", "other", "unknown", or "not present". "unknown" is treated as "not present".
                       If not provided, defaults to "light curtains" if not glass block windows and "not present" for glass block windows.
  .. [#winintshd_sumblind] BlindsSummerClosedOrOpen choices are "closed", "open", or "half open".
  .. [#winintshd_wintblind] BlindsWinterClosedOrOpen choices are "closed", "open", or "half open".
  .. [#winintshd_sumfrac] If SummerFractionCovered not provided, defaults to 1.0 for blinds and 0.5 for shades/curtains/other.
  .. [#winintshd_wintfrac] If WinterFractionCovered not provided, defaults to 1.0 for blinds and 0.5 for shades/curtains/other.
  .. [#winintshd_sumcoef] If SummerShadingCoefficient not provided, defaults to 1.0 if Type="not present" or "unknown", otherwise calculated based on Chapter 15 Table 14 of `ASHRAE 2021 Handbook of Fundamentals <https://www.ashrae.org/technical-resources/ashrae-handbook/description-2021-ashrae-handbook-fundamentals>`_:

                          SummerShadingCoefficient = SummerFractionCovered * (C1 - (C2 * WindowSHGC)) + (1 - SummerFractionCovered) * 1.0

                          where:

                          \- **dark curtains**: C1=0.98, C2=0.25

                          \- **medium curtains**: C1=0.94, C2=0.37

                          \- **light curtains**: C1=0.84, C2=0.42

                          \- **dark shades**: C1=0.98, C2=0.33

                          \- **medium shades**: C1=0.9, C2=0.38

                          \- **light shades**: C1=0.82, C2=0.42

                          \- **dark blinds, closed**: C1=0.98, C2=0.25

                          \- **medium blinds, closed**: C1=0.90, C2=0.41

                          \- **light blinds, closed**: C1=0.78, C2=0.47

                          \- **dark blinds, half open**: C1=1.0, C2=0.19

                          \- **medium blinds, half open**: C1=0.95, C2=0.26

                          \- **light blinds, half open**: C1=0.93, C2=0.38

                          \- **dark blinds, open**: C1=0.99, C2=0.0

                          \- **medium blinds, open**: C1=0.98, C2=0.0

                          \- **light blinds, open**: C1=0.98, C2=0.0

                          \- **other**: C1=0.5, C2=0.0

  .. [#winintshd_wintcoef] If WinterShadingCoefficient not provided, defaults to 1.0 if Type="not present" or "unknown", otherwise calculated using same approach as SummerShadingCoefficient.

.. note::

  OpenStudio-HPXML directly uses only the ``SummerShadingCoefficient`` and ``WinterShadingCoefficient`` values (user provided or defaulted) in the energy model.
  Summer vs winter shading seasons are determined per :ref:`shadingcontrol`.

.. _window_insect_screen:

HPXML Insect Screen
~~~~~~~~~~~~~~~~~~~

If an insect screen is specified, additional information is entered in ``InsectScreen``.
Either winter/summer shading coefficients can be directly provided, or they can be defaulted from the other inputs.

  ============================  ======  =====  =====================  ========  ==========================  ========================================================
  Element                       Type    Units  Constraints            Required  Default                     Notes
  ============================  ======  =====  =====================  ========  ==========================  ========================================================
  ``SystemIdentifier``          id                                    Yes                                   Unique identifier
  ``Location``                  string         See [#winscreen_loc]_  No        exterior                    Whether the screen is on the interior or exterior of the glass
  ``SummerFractionCovered``     double  frac   >= 0, <= 1             No        See [#winscreen_sumfrac]_   Fraction of window area covered in the summer
  ``WinterFractionCovered``     double  frac   >= 0, <= 1             No        See [#winscreen_wintfrac]_  Fraction of window area covered in the winter
  ``SummerShadingCoefficient``  double  frac   >= 0, <= 1             No        See [#winscreen_sumcoef]_   Insect screen summer shading coefficient for modeling (1=transparent, 0=opaque)
  ``WinterShadingCoefficient``  double  frac   >= 0, <= 1             No        See [#winscreen_wintcoef]_  Insect screen winter shading coefficient for modeling (1=transparent, 0=opaque)
  ============================  ======  =====  =====================  ========  ==========================  ========================================================

  .. [#winscreen_loc] Location choices are "interior" or "exterior".
  .. [#winscreen_sumfrac] If SummerFractionCovered not provided, defaults to the same value as FractionOperable.
  .. [#winscreen_wintfrac] If WinterFractionCovered not provided, defaults to the same value as FractionOperable.
  .. [#winscreen_sumcoef] If SummerShadingCoefficient not provided, calculated based on Chapter 15 Table 14 of `ASHRAE 2021 Handbook of Fundamentals <https://www.ashrae.org/technical-resources/ashrae-handbook/description-2021-ashrae-handbook-fundamentals>`_:

                          SummerShadingCoefficient = SummerFractionCovered * (C1 - (C2 * WindowSHGC)) + (1 - SummerFractionCovered) * 1.0

                          where:

                          \- **exterior**: C1=0.64, C2=0.0

                          \- **interior**: C1=0.99, C2=0.1

  .. [#winscreen_wintcoef] If WinterShadingCoefficient not provided, calculated using same approach as SummerShadingCoefficient.

.. note::

  OpenStudio-HPXML directly uses only the ``SummerShadingCoefficient`` and ``WinterShadingCoefficient`` values (user provided or defaulted) in the energy model.
  Summer vs winter shading seasons are determined per :ref:`shadingcontrol`.

.. _window_storm:

HPXML Storm Window
~~~~~~~~~~~~~~~~~~

If a storm window is specified, additional information is entered in ``StormWindow``.

  ====================  ======  =====  ==========================  ========  =======  ==========================
  Element               Type    Units  Constraints                 Required  Default  Notes
  ====================  ======  =====  ==========================  ========  =======  ==========================
  ``SystemIdentifier``  id                                         Yes                Unique identifier
  ``GlassType``         string         See [#winstorm_glasstype]_  No        <none>   Type of storm window glass
  ====================  ======  =====  ==========================  ========  =======  ==========================

  .. [#winstorm_glasstype] GlassType choices are "clear" or "low-e".
                           The ``UFactor`` and ``SHGC`` of the window will be adjusted depending on the ``GlassType``, based on correlations derived using `data reported by PNNL <https://www.pnnl.gov/main/publications/external/technical_reports/PNNL-24444.pdf>`_.
                           Note that the correlations may not be accurate for base windows with U-factors below 0.3 due to extrapolation.

                           \- **clear storm windows**: U-factor = U-factor of base window - (0.6435 * U-factor of base window - 0.1533); SHGC = 0.9 * SHGC of base window

                           \- **low-e storm windows**: U-factor = U-factor of base window - (0.766 * U-factor of base window - 0.1532); SHGC = 0.8 * SHGC of base window

.. _window_overhangs:

HPXML Overhangs
~~~~~~~~~~~~~~~

If overhangs are specified, additional information is entered in ``Overhangs``.

  ============================  ======  =====  ========================  ========================  =======  ===================================================
  Element                       Type    Units  Constraints               Required                  Default  Notes
  ============================  ======  =====  ========================  ========================  =======  ===================================================
  ``Depth``                     double  ft     >= 0                      Yes                                Depth of overhang
  ``DistanceToTopOfWindow``     double  ft     >= 0                      See [#overhang_disttop]_           Vertical distance from overhang to top of window
  ``DistanceToBottomOfWindow``  double  ft     See [#overhang_distbot]_  See [#overhang_distbot]_           Vertical distance from overhang to bottom of window
  ============================  ======  =====  ========================  ========================  =======  ===================================================

  .. [#overhang_disttop] DistanceToTopOfWindow only required if Depth is non-zero.
  .. [#overhang_distbot] When Depth is non-zero, DistanceToBottomOfWindow must be greater than DistanceToTopOfWindow.
                         DistanceToBottomOfWindow only required if Depth is non-zero.
                         The difference between DistanceToBottomOfWindow and DistanceToTopOfWindow defines the height of the window.

.. _natural_ventilation:

Natural Ventilation
~~~~~~~~~~~~~~~~~~~

If operable windows are defined, the availability of natural ventilation is entered in ``/HPXML/Building/BuildingDetails/BuildingSummary/extension``.

  =============================================  =======  =========  ===========  ========  =======================  ========================================================
  Element                                        Type     Units      Constraints  Required  Default                  Notes
  =============================================  =======  =========  ===========  ========  =======================  ========================================================
  ``NaturalVentilationAvailabilityDaysperWeek``  integer  days/week  >= 0, <= 7   No        3 [#natvent_availdays]_  How often windows can be opened by occupants for natural ventilation
  =============================================  =======  =========  ===========  ========  =======================  ========================================================

  .. [#natvent_availdays] Default of 3 days per week (Monday/Wednesday/Friday) is based on `2010 BAHSP <https://www1.eere.energy.gov/buildings/publications/pdfs/building_america/house_simulation.pdf>`_.

HPXML Skylights
***************

Each skylight is entered as a ``/HPXML/Building/BuildingDetails/Enclosure/Skylights/Skylight``.

  ==================================  =================  ================  ==================================  =================  =======  =============================================================
  Element                             Type               Units             Constraints                         Required           Default  Notes
  ==================================  =================  ================  ==================================  =================  =======  =============================================================
  ``SystemIdentifier``                id                                                                       Yes                         Unique identifier
  ``Area``                            double             ft2               > 0                                 Yes                         Total area [#sky_area]_
  ``Azimuth`` or ``Orientation``      integer or string  deg or direction  >= 0, <= 359 or See [#sky_orient]_  Yes                         Direction (clockwise from North)
  ``UFactor`` and/or ``GlassLayers``  double or string   Btu/F-ft2-hr      > 0 or See [#sky_ufactor]_          Yes                         Full-assembly NFRC U-factor or glass layers description
  ``SHGC`` and/or ``GlassLayers``     double or string                     > 0, < 1                            Yes                         Full-assembly NFRC solar heat gain coefficient or glass layers description
  ``ExteriorShading``                 element                                                                  No                 <none>   Presence of :ref:`exterior shading <skylight_exterior_shading>`
  ``InteriorShading``                 element                                                                  No                 <none>   Presence of :ref:`interior shading <skylight_interior_shading>`
  ``StormWindow``                     element                                                                  No                 <none>   Presence of :ref:`storm window <skylight_storm>`
  ``AttachedToRoof``                  idref                                ``Roof``                            Yes                         ID of attached roof
  ``AttachedToFloor``                 idref                                ``Floor``                           See [#sky_floor]_           ID of attached attic floor
  ``extension/Curb``                  element                                                                  No                 <none>   Presence of :ref:`curb <skylight_curb>` (skylight wall above the roof deck)
  ``extension/Shaft``                 element                                                                  No                 <none>   Presence of shaft (skylight wall below the roof deck) [#sky_shaft]_
  ==================================  =================  ================  ==================================  =================  =======  =============================================================

  .. [#sky_area] For dome skylights, this should represent the *total* area, not just the primary flat exposure.
                 The ratio of total area to primary flat exposure is typically around 1.25 for dome skylights.
  .. [#sky_orient] Orientation choices are "northeast", "east", "southeast", "south", "southwest", "west", "northwest", or "north"
  .. [#sky_ufactor] GlassLayers choices are "single-pane", "double-pane", "triple-pane", or "glass block".
                    If provided, additional inputs are described in :ref:`skylight_lookup`.
  .. [#sky_floor] AttachedToFloor is required if the attached roof is not adjacent to conditioned space (i.e., there is a skylight shaft).
  .. [#sky_shaft] If extension/Shaft is provided, additional inputs are described in :ref:`skylight_shaft`.
                  The skylight shaft will be modeled similar to an attic knee wall.

.. _skylight_lookup:

UFactor/SHGC Lookup
~~~~~~~~~~~~~~~~~~~

If UFactor and/or SHGC are not provided and GlassLayers is not "glass block", additional information is entered in ``Skylight``.

  ============================  =======  =====  ===========================  ========  ==========================  =======================================================
  Element                       Type     Units  Constraints                  Required  Default                     Notes
  ============================  =======  =====  ===========================  ========  ==========================  =======================================================
  ``FrameType``                 element         See [#skylookup_frametype]_  Yes                                   Type of frame
  ``FrameType/*/ThermalBreak``  boolean         See [#skylookup_thermbrk]_   No        See [#skylookup_thermbrk]_  Whether the Aluminum or Metal frame has a thermal break
  ``GlassType``                 string          See [#skylookup_glasstype]_  No        clear                       Type of glass
  ``GasFill``                   string          See [#skylookup_gasfill]_    No        See [#skylookup_gasfill]_   Type of gas inside double/triple-pane skylights
  ============================  =======  =====  ===========================  ========  ==========================  =======================================================

  .. [#skylookup_frametype] FrameType child element choices are ``Aluminum``, ``Fiberglass``, ``Metal``, ``Vinyl``, or ``Wood``.
  .. [#skylookup_thermbrk] ThermalBreak is only valid if FrameType is ``Aluminum`` or ``Metal``.
                           If not provided, defaults to false for single-pane and true for double-pane.
  .. [#skylookup_glasstype] GlassType choices are "clear", "low-e", "low-e, high-solar-gain", "low-e, low-solar-gain", "tinted", "tinted/reflective", or "reflective".
  .. [#skylookup_gasfill] GasFill choices are "air", "argon", "krypton", "xenon", "nitrogen", or "other".
                          If not provided, defaults to "air" for double-pane, non-low-e skylights and "argon" for double-pane, low-e or triple-pane skylights.

If UFactor and/or SHGC are not provided, they are defaulted as follows:

  ===========  =======================  ============  =================================  =============  =======  ====
  GlassLayers  FrameType                ThermalBreak  GlassType                          GasFill        UFactor  SHGC
  ===========  =======================  ============  =================================  =============  =======  ====
  single-pane  Aluminum, Metal          false         "clear", "reflective"              --             1.98     0.75
  single-pane  Fiberglass, Vinyl, Wood  --            "clear", "reflective"              --             1.47     0.64
  single-pane  Aluminum, Metal          false         "tinted", "tinted/reflective"      --             1.98     0.64
  single-pane  Fiberglass, Vinyl, Wood  --            "tinted", "tinted/reflective"      --             1.47     0.54
  double-pane  Aluminum, Metal          false         "clear", "reflective"              air            1.30     0.67
  double-pane  Aluminum, Metal          true          "clear", "reflective"              air            1.10     0.67
  double-pane  Fiberglass, Vinyl, Wood  --            "clear", "reflective"              air            0.84     0.56
  double-pane  Aluminum, Metal          false         "tinted", "tinted/reflective"      air            1.30     0.55
  double-pane  Aluminum, Metal          true          "tinted", "tinted/reflective"      air            1.10     0.55
  double-pane  Fiberglass, Vinyl, Wood  --            "tinted", "tinted/reflective"      air            0.84     0.46
  double-pane  Fiberglass, Vinyl, Wood  --            "low-e", "low-e, high-solar-gain"  air            0.74     0.52
  double-pane  Aluminum, Metal          true          "low-e", "low-e, high-solar-gain"  <any but air>  0.95     0.62
  double-pane  Fiberglass, Vinyl, Wood  --            "low-e", "low-e, high-solar-gain"  <any but air>  0.68     0.52
  double-pane  Aluminum, Metal          false         "low-e, low-solar-gain"            air            1.17     0.37
  double-pane  Aluminum, Metal          true          "low-e, low-solar-gain"            air            0.98     0.37
  double-pane  Fiberglass, Vinyl, Wood  --            "low-e, low-solar-gain"            air            0.71     0.31
  double-pane  Fiberglass, Vinyl, Wood  --            "low-e, low-solar-gain"            <any but air>  0.65     0.31
  triple-pane  Fiberglass, Vinyl, Wood  --            "low-e", "low-e, high-solar-gain"  <any but air>  0.47     0.31
  glass block  --                       --            --                                 --             0.60     0.60
  ===========  =======================  ============  =================================  =============  =======  ====

.. warning::

  OpenStudio-HPXML will return an error if the combination of skylight properties is not in the above table.

.. _skylight_exterior_shading:

HPXML Exterior Shading
~~~~~~~~~~~~~~~~~~~~~~

If exterior shading is present, additional information is entered in ``ExteriorShading``.

  ============================  ======  =====  ===========  ========  =======  =============================================================
  Element                       Type    Units  Constraints  Required  Default  Notes
  ============================  ======  =====  ===========  ========  =======  =============================================================
  ``SystemIdentifier``          id                          Yes                Unique identifier
  ``SummerShadingCoefficient``  double  frac   >= 0, <= 1   No        1.0      Exterior summer shading coefficient (1=transparent, 0=opaque)
  ``WinterShadingCoefficient``  double  frac   >= 0, <= 1   No        1.0      Exterior winter shading coefficient (1=transparent, 0=opaque)
  ============================  ======  =====  ===========  ========  =======  =============================================================

.. note::

  Summer vs winter shading seasons are determined per :ref:`shadingcontrol`.

.. _skylight_interior_shading:

HPXML Interior Shading
~~~~~~~~~~~~~~~~~~~~~~

If interior shading is present, additional information is entered in ``InteriorShading``.

  ============================  ======  =====  ===========  ========  =======  =============================================================
  Element                       Type    Units  Constraints  Required  Default  Notes
  ============================  ======  =====  ===========  ========  =======  =============================================================
  ``SystemIdentifier``          id                          Yes                Unique identifier
  ``SummerShadingCoefficient``  double  frac   >= 0, <= 1   No        1.0      Interior summer shading coefficient (1=transparent, 0=opaque)
  ``WinterShadingCoefficient``  double  frac   >= 0, <= 1   No        1.0      Interior winter shading coefficient (1=transparent, 0=opaque)
  ============================  ======  =====  ===========  ========  =======  =============================================================

.. note::

  Summer vs winter shading seasons are determined per :ref:`shadingcontrol`.

.. _skylight_storm:

HPXML Storm Window
~~~~~~~~~~~~~~~~~~

If a storm window is specified, additional information is entered in ``StormWindow``.

  ====================  ======  =====  ==========================  ========  =======  ==========================
  Element               Type    Units  Constraints                 Required  Default  Notes
  ====================  ======  =====  ==========================  ========  =======  ==========================
  ``SystemIdentifier``  id                                         Yes                Unique identifier
  ``GlassType``         string         See [#skystorm_glasstype]_  No        <none>   Type of storm window glass
  ====================  ======  =====  ==========================  ========  =======  ==========================

  .. [#skystorm_glasstype] GlassType choices are "clear" or "low-e".
                           The ``UFactor`` and ``SHGC`` of the skylight will be adjusted depending on the ``GlassType``, based on correlations derived using `data reported by PNNL <https://www.pnnl.gov/main/publications/external/technical_reports/PNNL-24444.pdf>`_.
                           Note that the correlations may not be accurate for base windows with U-factors below 0.3 due to extrapolation.

                           \- **clear storm windows**: U-factor = U-factor of base window - (0.6435 * U-factor of base window - 0.1533); SHGC = 0.9 * SHGC of base window

                           \- **low-e storm windows**: U-factor = U-factor of base window - (0.766 * U-factor of base window - 0.1532); SHGC = 0.8 * SHGC of base window

.. _skylight_curb:

Skylight Curb
~~~~~~~~~~~~~

If the skylight has a curb, additional information is entered in ``Skylight``.

  ==========================================  ======  ============  ===========  ========  =======  ===================================
  Element                                     Type    Units         Constraints  Required  Default  Notes
  ==========================================  ======  ============  ===========  ========  =======  ===================================
  ``extension/Curb/Area``                     double  ft2           > 0          Yes                Total area including all sides
  ``extension/Curb/AssemblyEffectiveRValue``  double  F-ft2-hr/Btu  > 0          Yes                Assembly R-value [#skycurb_rvalue]_
  ==========================================  ======  ============  ===========  ========  =======  ===================================

  .. [#skycurb_rvalue] AssemblyEffectiveRValue includes all material layers and interior/exterior air films.

.. _skylight_shaft:

Skylight Shaft
~~~~~~~~~~~~~~

If the skylight has a shaft, additional information is entered in ``Skylight``.

  ===========================================  ======  ============  ===========  ========  =======  ====================================
  Element                                      Type    Units         Constraints  Required  Default  Notes
  ===========================================  ======  ============  ===========  ========  =======  ====================================
  ``extension/Shaft/Area``                     double  ft2           > 0          Yes                Total area including all sides
  ``extension/Shaft/AssemblyEffectiveRValue``  double  F-ft2-hr/Btu  > 0          Yes                Assembly R-value [#skyshaft_rvalue]_
  ===========================================  ======  ============  ===========  ========  =======  ====================================

  .. [#skyshaft_rvalue] AssemblyEffectiveRValue includes all material layers and interior/exterior air films.

HPXML Doors
***********

Each door with opaque area is entered as a ``/HPXML/Building/BuildingDetails/Enclosure/Doors/Door``.

  ==============================  =================  ================  ===================================  ========  ===================  ==============================
  Element                         Type               Units             Constraints                          Required  Default              Notes
  ==============================  =================  ================  ===================================  ========  ===================  ==============================
  ``SystemIdentifier``            id                                                                        Yes                            Unique identifier
  ``AttachedToWall``              idref                                ``Wall`` or ``FoundationWall``       Yes                            ID of attached wall
  ``Area``                        double             ft2               > 0                                  Yes                            Total opaque area [#door_area]_
  ``Azimuth`` or ``Orientation``  integer or string  deg or direction  >= 0, <= 359 or See [#door_orient]_  No        See [#door_orient]_  Direction (clockwise from North)
  ``RValue``                      double             F-ft2-hr/Btu      > 0                                  Yes                            R-value [#door_rvalue]_
  ==============================  =================  ================  ===================================  ========  ===================  ==============================

  .. [#door_area] Any *glass* area in the door should be modeled using :ref:`windowinputs`.
                  For example, if a 30 ft2 door has 10 ft2 of glass, the door area should be entered as 20 ft2 (with a separate ``Window`` for the remaining 10 ft2).
  .. [#door_orient] Orientation choices are "northeast", "east", "southeast", "south", "southwest", "west", "northwest", or "north".
                    If neither Azimuth nor Orientation nor AttachedToWall azimuth provided, defaults to the azimuth with the largest surface area defined in the HPXML file.
  .. [#door_rvalue] RValue includes interior/exterior air films and presence of any storm door.

HPXML Partition Wall Mass
*************************

Partition wall mass in the conditioned space is entered as ``/HPXML/Building/BuildingDetails/Enclosure/extension/PartitionWallMass``.

  ============================  ======  =====  ========================  ========  ============  =================================================
  Element                       Type    Units  Constraints               Required  Default       Notes
  ============================  ======  =====  ========================  ========  ============  =================================================
  ``AreaFraction``              double  frac   >= 0                      No        1.0           Fraction of both sides of wall area to conditioned floor area
  ``InteriorFinish/Type``       string         See [#partition_finish]_  No        gypsum board  Interior finish material
  ``InteriorFinish/Thickness``  double  in     >= 0                      No        0.5           Interior finish thickness
  ============================  ======  =====  ========================  ========  ============  =================================================

  .. [#partition_finish] InteriorFinish/Type choices are "gypsum board", "gypsum composite board", "plaster", "wood", or "not present".

HPXML Furniture Mass
********************

Furniture mass in the conditioned space is entered as ``/HPXML/Building/BuildingDetails/Enclosure/extension/FurnitureMass``.

  ================  ======  =====  ======================  ========  ============  =================================================
  Element           Type    Units  Constraints             Required  Default       Notes
  ================  ======  =====  ======================  ========  ============  =================================================
  ``AreaFraction``  double  frac   >= 0                    No        0.4           Fraction of conditioned floor area covered by furniture
  ``Type``          string         See [#furniture_type]_  No        light-weight  Type of furniture
  ================  ======  =====  ======================  ========  ============  =================================================

  .. [#furniture_type] Type choices are "light-weight" and "heavy-weight".

.. note::

  Light-weight furniture is modeled with a weight of 8 lb/ft2 of floor area and a density of 40 lb/ft3 while heavy-weight furniture is modeled with a weight of 16 lb/ft2 of floor area and a density of 80 lb/ft3.

HPXML Systems
-------------

The dwelling unit's systems are entered in ``/HPXML/Building/BuildingDetails/Systems``.

.. _hvac_heating:

HPXML Heating Systems
*********************

The following heating system types can be modeled:

- :ref:`hvac_heating_elec_resistance`
- :ref:`hvac_heating_furnace`
- :ref:`hvac_heating_wall_furnace`
- :ref:`hvac_heating_floor_furnace`
- :ref:`hvac_heating_boiler`
- :ref:`hvac_heating_shared_boiler`
- :ref:`hvac_heating_stove`
- :ref:`hvac_heating_space_heater`
- :ref:`hvac_heating_fireplace`

.. _hvac_heating_elec_resistance:

Electric Resistance
~~~~~~~~~~~~~~~~~~~

Each electric resistance heating system is entered as a ``/HPXML/Building/BuildingDetails/Systems/HVAC/HVACPlant/HeatingSystem``.

  =============================================================  =======  ======  ===============================  ========================  ======================================  ==========
  Element                                                        Type     Units   Constraints                      Required                  Default                                 Notes
  =============================================================  =======  ======  ===============================  ========================  ======================================  ==========
  ``SystemIdentifier``                                           id                                                Yes                                                               Unique identifier
  ``AttachedToZone``                                             idref            ``Zone`` (conditioned)           See [#elecres_zone]_                                              ID of attached zone
  ``HeatingSystemType/ElectricResistance``                       element                                           Yes                                                               Type of heating system
  ``HeatingSystemType/ElectricResistance/ElectricDistribution``  string           See [#elecres_elecdist]_         No                        baseboard                               Type of electric resistance distribution
  ``HeatingSystemFuel``                                          string           electricity                      Yes                                                               Fuel type
  ``HeatingCapacity``                                            double   Btu/hr  >= 0                             No                        :ref:`autosized <hvac_sizing_control>`  Heating output capacity
  ``AnnualHeatingEfficiency[Units="Percent"]/Value``             double   frac    > 0, <= 1                        Yes                                                               Heating efficiency
  ``FractionHeatLoadServed``                                     double   frac    >= 0, <= 1 [#elecres_fracheat]_  See [#elecres_fracheat]_                                          Fraction of heating load served
  ``extension/HeatingAutosizingFactor``                          double   frac    > 0                              No                        1.0                                     Heating autosizing capacity multiplier
  ``extension/HeatingAutosizingLimit``                           double   Btu/hr  > 0                              No                        <none>                                  Heating autosizing capacity limit
  =============================================================  =======  ======  ===============================  ========================  ======================================  ==========

  .. [#elecres_zone] AttachedToZone only required if conditioned zones are specified (see :ref:`zones_spaces`).
  .. [#elecres_elecdist] ElectricDistribution choices are "baseboard", "radiant floor", or "radiant ceiling".
  .. [#elecres_fracheat] The sum of all ``FractionHeatLoadServed`` (across all HVAC systems) must be less than or equal to 1.
                         FractionHeatLoadServed is required unless the heating system is a heat pump backup system (i.e., referenced by a ``HeatPump[BackupType="separate"]/BackupSystem``; see :ref:`hvac_heatpump`), in which case it is not allowed.
                         Heat pump backup will only operate during colder temperatures when the heat pump runs out of heating capacity or is disabled due to a switchover/lockout temperature.

.. _hvac_heating_furnace:

Furnace
~~~~~~~

Each central furnace is entered as a ``/HPXML/Building/BuildingDetails/Systems/HVAC/HVACPlant/HeatingSystem``.

  ============================================================  =======  ======  =====================================  =====================  ======================================  ================================================
  Element                                                       Type     Units   Constraints                            Required               Default                                 Notes
  ============================================================  =======  ======  =====================================  =====================  ======================================  ================================================
  ``SystemIdentifier``                                          id                                                      Yes                                                            Unique identifier
  ``AttachedToZone``                                            idref            ``Zone`` (conditioned)                 See [#furn_zone]_                                              ID of attached zone
  ``UnitLocation``                                              string           See [#furn_unitloc]_                   No                     See [#furn_unitloc]_                    Location of air handler
  ``DistributionSystem``                                        idref            ``HVACDistribution`` [#furn_distsys]_  Yes                                                            ID of attached distribution system
  ``HeatingSystemType/Furnace``                                 element                                                 Yes                                                            Type of heating system
  ``HeatingSystemType/Furnace/PilotLight``                      boolean                                                 No                     false                                   Presence of standing pilot light (older, non-electric systems)
  ``HeatingSystemType/Furnace/extension/PilotLightBtuh``        double   Btu/hr  >= 0                                   No                     500                                     Pilot light burn rate
  ``HeatingSystemFuel``                                         string           See [#furn_fuel]_                      Yes                                                            Fuel type
  ``HeatingCapacity``                                           double   Btu/hr  >= 0                                   No                     :ref:`autosized <hvac_sizing_control>`  Heating output capacity
  ``AnnualHeatingEfficiency[Units="AFUE" or "Percent"]/Value``  double   frac    > 0, <= 1                              Yes                                                            Rated heating efficiency
  ``FractionHeatLoadServed``                                    double   frac    >= 0, <= 1 [#furn_fracheat]_           See [#furn_fracheat]_                                          Fraction of heating load served
  ``extension/FanMotorType``                                    string           See [#furn_fanmotor]_                  No                     See [#furn_fanmotor]_                   Blower fan model type
  ``extension/FanPowerWattsPerCFM``                             double   W/cfm   >= 0 [#furn_fanpower]_                 No                     See [#furn_fanpower]_                   Blower fan efficiency at maximum fan speed
  ``extension/HeatingDesignAirflowCFM``                         double   cfm     >= 0                                   No                     240 cfm/ton                             Blower fan heating design airflow rate
  ``extension/AirflowDefectRatio``                              double   frac    >= -0.9, <= 9                          No                     0.0                                     Deviation between design/installed airflow rates [#furn_airdefect]_
  ``extension/HeatingAutosizingFactor``                         double   frac    > 0                                    No                     1.0                                     Heating autosizing capacity multiplier
  ``extension/HeatingAutosizingLimit``                          double   Btu/hr  > 0                                    No                     <none>                                  Heating autosizing capacity limit
  ============================================================  =======  ======  =====================================  =====================  ======================================  ================================================

  .. [#furn_zone] AttachedToZone only required if conditioned zones are specified (see :ref:`zones_spaces`).
  .. [#furn_unitloc] UnitLocation choices are "conditioned space", "basement - unconditioned", "basement - conditioned", "attic - unvented", "attic - vented", "garage", "crawlspace - unvented", "crawlspace - vented", "other exterior", "other housing unit", "other heated space", "other multifamily buffer space", "other non-freezing space", "roof deck", "manufactured home belly", or "unconditioned space".
                     If not provided, defaults based on the distribution system:

                     \- **Air**: supply duct location with the largest area, otherwise "conditioned space"

                     \- **DSE**: "conditioned space" if ``AnnualHeatingDistributionSystemEfficiency`` is 1, otherwise "unconditioned space"

  .. [#furn_distsys] HVACDistribution type must be :ref:`hvac_distribution_air` (type: "regular velocity" or "gravity") or :ref:`hvac_distribution_dse`.
  .. [#furn_fuel] HeatingSystemFuel choices are "electricity", "natural gas", "fuel oil", "fuel oil 1", "fuel oil 2", "fuel oil 4", "fuel oil 5/6", "diesel", "propane", "kerosene", "coal", "coke", "bituminous coal", "wood", or "wood pellets".
  .. [#furn_fracheat] The sum of all ``FractionHeatLoadServed`` (across all HVAC systems) must be less than or equal to 1.
                      FractionHeatLoadServed is required unless the heating system is a heat pump backup system (i.e., referenced by a ``HeatPump[BackupType="separate"]/BackupSystem``; see :ref:`hvac_heatpump`), in which case it is not allowed.
                      Heat pump backup will only operate during colder temperatures when the heat pump runs out of heating capacity or is disabled due to a switchover/lockout temperature.
  .. [#furn_fanmotor] FanMotorType choices are "PSC" (Permanent Split Capacitor) and "BPM" (Brushless Permanent Magnet).
                      If there is a cooling system attached to the DistributionSystem, the heating and cooling systems cannot have different values for FanMotorType.
                      If not provided and there is a cooling system attached to the DistributionSystem, defaults to "PSC" if the attached cooling system CompressorType is "single stage", else "BPM"; if there's no cooling system attached, defaults to "PSC" if AFUE <= 0.9, else "BPM".
  .. [#furn_fanpower] If there is a cooling system attached to the DistributionSystem, the heating and cooling systems cannot have different values for FanPowerWattsPerCFM.
                      If not provided, defaults to using attached central air conditioner W/cfm if available, else 0 W/cfm if gravity distribution system, else 0.5 W/cfm if FanMotorType is "PSC", else 0.375 W/cfm if FanMotorType is "BPM".
  .. [#furn_airdefect] AirflowDefectRatio is defined as (InstalledAirflow - DesignAirflow) / DesignAirflow; a value of zero means no airflow defect.
                       See `ANSI/RESNET/ACCA 310-2025 <https://codes.iccsafe.org/content/ICC3102025P1>`_ for more information.

.. _hvac_heating_wall_furnace:

Wall Furnace
~~~~~~~~~~~~

Each wall furnace is entered as a ``/HPXML/Building/BuildingDetails/Systems/HVAC/HVACPlant/HeatingSystem``.

  ============================================================  =======  ======  ================================  =========================  ======================================  ================
  Element                                                       Type     Units   Constraints                       Required                   Default                                 Notes
  ============================================================  =======  ======  ================================  =========================  ======================================  ================
  ``SystemIdentifier``                                          id                                                 Yes                                                                Unique identifier
  ``AttachedToZone``                                            idref            ``Zone`` (conditioned)            See [#wallfurn_zone]_                                              ID of attached zone
  ``HeatingSystemType/WallFurnace``                             element                                            Yes                                                                Type of heating system
  ``HeatingSystemType/WallFurnace/PilotLight``                  boolean                                            No                         false                                   Presence of standing pilot light (older, non-electric systems)
  ``HeatingSystemType/WallFurnace/extension/PilotLightBtuh``    double   Btu/hr  >= 0                              No                         500                                     Pilot light burn rate
  ``HeatingSystemFuel``                                         string           See [#wallfurn_fuel]_             Yes                                                                Fuel type
  ``HeatingCapacity``                                           double   Btu/hr  >= 0                              No                         :ref:`autosized <hvac_sizing_control>`  Heating output capacity
  ``AnnualHeatingEfficiency[Units="AFUE" or "Percent"]/Value``  double   frac    > 0, <= 1                         Yes                                                                Rated heating efficiency
  ``FractionHeatLoadServed``                                    double   frac    >= 0, <= 1 [#wallfurn_fracheat]_  See [#wallfurn_fracheat]_                                          Fraction of heating load served
  ``extension/FanPowerWatts``                                   double   W       >= 0                              No                         0                                       Fan power
  ``extension/HeatingAutosizingFactor``                         double   frac    > 0                               No                         1.0                                     Heating autosizing capacity multiplier
  ``extension/HeatingAutosizingLimit``                          double   Btu/hr  > 0                               No                         <none>                                  Heating autosizing capacity limit
  ============================================================  =======  ======  ================================  =========================  ======================================  ================

  .. [#wallfurn_zone] AttachedToZone only required if conditioned zones are specified (see :ref:`zones_spaces`).
  .. [#wallfurn_fuel] HeatingSystemFuel choices are "electricity", "natural gas", "fuel oil", "fuel oil 1", "fuel oil 2", "fuel oil 4", "fuel oil 5/6", "diesel", "propane", "kerosene", "coal", "coke", "bituminous coal", "wood", or "wood pellets".
  .. [#wallfurn_fracheat] The sum of all ``FractionHeatLoadServed`` (across all HVAC systems) must be less than or equal to 1.
                          FractionHeatLoadServed is required unless the heating system is a heat pump backup system (i.e., referenced by a ``HeatPump[BackupType="separate"]/BackupSystem``; see :ref:`hvac_heatpump`), in which case it is not allowed.
                          Heat pump backup will only operate during colder temperatures when the heat pump runs out of heating capacity or is disabled due to a switchover/lockout temperature.

.. _hvac_heating_floor_furnace:

Floor Furnace
~~~~~~~~~~~~~

Each floor furnace is entered as a ``/HPXML/Building/BuildingDetails/Systems/HVAC/HVACPlant/HeatingSystem``.

  ============================================================  =======  ======  =================================  ==========================  ======================================  ================
  Element                                                       Type     Units   Constraints                        Required                    Default                                 Notes
  ============================================================  =======  ======  =================================  ==========================  ======================================  ================
  ``SystemIdentifier``                                          id                                                  Yes                                                                 Unique identifier
  ``AttachedToZone``                                            idref            ``Zone`` (conditioned)             See [#floorfurn_zone]_                                              ID of attached zone
  ``HeatingSystemType/FloorFurnace``                            element                                             Yes                                                                 Type of heating system
  ``HeatingSystemType/FloorFurnace/PilotLight``                 boolean                                             No                          false                                   Presence of standing pilot light (older, non-electric systems)
  ``HeatingSystemType/FloorFurnace/extension/PilotLightBtuh``   double   Btu/hr  >= 0                               No                          500                                     Pilot light burn rate
  ``HeatingSystemFuel``                                         string           See [#floorfurn_fuel]_             Yes                                                                 Fuel type
  ``HeatingCapacity``                                           double   Btu/hr  >= 0                               No                          :ref:`autosized <hvac_sizing_control>`  Heating output capacity
  ``AnnualHeatingEfficiency[Units="AFUE" or "Percent"]/Value``  double   frac    > 0, <= 1                          Yes                                                                 Rated heating efficiency
  ``FractionHeatLoadServed``                                    double   frac    >= 0, <= 1 [#floorfurn_fracheat]_  See [#floorfurn_fracheat]_                                          Fraction of heating load served
  ``extension/FanPowerWatts``                                   double   W       >= 0                               No                          0                                       Fan power
  ``extension/HeatingAutosizingFactor``                         double   frac    > 0                                No                          1.0                                     Heating autosizing capacity multiplier
  ``extension/HeatingAutosizingLimit``                          double   Btu/hr  > 0                                No                          <none>                                  Heating autosizing capacity limit
  ============================================================  =======  ======  =================================  ==========================  ======================================  ================

  .. [#floorfurn_zone] AttachedToZone only required if conditioned zones are specified (see :ref:`zones_spaces`).
  .. [#floorfurn_fuel] HeatingSystemFuel choices are "electricity", "natural gas", "fuel oil", "fuel oil 1", "fuel oil 2", "fuel oil 4", "fuel oil 5/6", "diesel", "propane", "kerosene", "coal", "coke", "bituminous coal", "wood", or "wood pellets".
  .. [#floorfurn_fracheat] The sum of all ``FractionHeatLoadServed`` (across all HVAC systems) must be less than or equal to 1.
                           FractionHeatLoadServed is required unless the heating system is a heat pump backup system (i.e., referenced by a ``HeatPump[BackupType="separate"]/BackupSystem``; see :ref:`hvac_heatpump`), in which case it is not allowed.
                           Heat pump backup will only operate during colder temperatures when the heat pump runs out of heating capacity or is disabled due to a switchover/lockout temperature.

.. _hvac_heating_boiler:

Boiler (In-Unit)
~~~~~~~~~~~~~~~~

Each in-unit boiler is entered as a ``/HPXML/Building/BuildingDetails/Systems/HVAC/HVACPlant/HeatingSystem``.

  ============================================================  =======  ======  =======================================  =======================  ======================================  =========================================
  Element                                                       Type     Units   Constraints                              Required                 Default                                 Notes
  ============================================================  =======  ======  =======================================  =======================  ======================================  =========================================
  ``SystemIdentifier``                                          id                                                        Yes                                                              Unique identifier
  ``AttachedToZone``                                            idref            ``Zone`` (conditioned)                   See [#boiler_zone]_                                              ID of attached zone
  ``UnitLocation``                                              string           See [#boiler_unitloc]_                   No                       See [#boiler_unitloc]_                  Location of boiler
  ``DistributionSystem``                                        idref            ``HVACDistribution`` [#boiler_distsys]_  Yes                                                              ID of attached distribution system
  ``HeatingSystemType/Boiler``                                  element                                                   Yes                                                              Type of heating system
  ``HeatingSystemType/Boiler/PilotLight``                       boolean                                                   No                       false                                   Presence of standing pilot light (older, non-electric systems)
  ``HeatingSystemType/Boiler/extension/PilotLightBtuh``         double   Btu/hr  >= 0                                     No                       500                                     Pilot light burn rate
  ``HeatingSystemFuel``                                         string           See [#boiler_fuel]_                      Yes                                                              Fuel type
  ``HeatingCapacity``                                           double   Btu/hr  >= 0                                     No                       :ref:`autosized <hvac_sizing_control>`  Heating output capacity
  ``AnnualHeatingEfficiency[Units="AFUE" or "Percent"]/Value``  double   frac    > 0, <= 1                                Yes                                                              Rated heating efficiency
  ``FractionHeatLoadServed``                                    double   frac    >= 0, <= 1 [#boiler_fracheat]_           See [#boiler_fracheat]_                                          Fraction of heating load served
  ``ElectricAuxiliaryEnergy``                                   double   kWh/yr  >= 0                                     No                       See [#boiler_elecaux]_                  Electric auxiliary energy
  ``extension/HeatingAutosizingFactor``                         double   frac    > 0                                      No                       1.0                                     Heating autosizing capacity multiplier
  ``extension/HeatingAutosizingLimit``                          double   Btu/hr  > 0                                      No                       <none>                                  Heating autosizing capacity limit
  ============================================================  =======  ======  =======================================  =======================  ======================================  =========================================

  .. [#boiler_zone] AttachedToZone only required if conditioned zones are specified (see :ref:`zones_spaces`).
  .. [#boiler_unitloc] UnitLocation choices are "conditioned space", "basement - unconditioned", "basement - conditioned", "attic - unvented", "attic - vented", "garage", "crawlspace - unvented", "crawlspace - vented", "other exterior", "other housing unit", "other heated space", "other multifamily buffer space", "other non-freezing space", "roof deck", "manufactured home belly", or "unconditioned space".
                       If not provided, defaults based on the distribution system:

                       \- **Hydronic**: same default logic as :ref:`waterheatingsystems`

                       \- **DSE**: "conditioned space" if ``AnnualHeatingDistributionSystemEfficiency`` is 1, otherwise "unconditioned space"

  .. [#boiler_distsys] HVACDistribution type must be :ref:`hvac_distribution_hydronic` (type: "radiator", "baseboard", "radiant floor", or "radiant ceiling") or :ref:`hvac_distribution_dse`.
                       Note: The choice of hydronic distribution type does not currently affect simulation results.
  .. [#boiler_fuel] HeatingSystemFuel choices are "electricity", "natural gas", "fuel oil", "fuel oil 1", "fuel oil 2", "fuel oil 4", "fuel oil 5/6", "diesel", "propane", "kerosene", "coal", "coke", "bituminous coal", "wood", or "wood pellets".
  .. [#boiler_fracheat] The sum of all ``FractionHeatLoadServed`` (across all HVAC systems) must be less than or equal to 1.
                        FractionHeatLoadServed is required unless the heating system is a heat pump backup system (i.e., referenced by a ``HeatPump[BackupType="separate"]/BackupSystem``; see :ref:`hvac_heatpump`), in which case it is not allowed.
                        Heat pump backup will only operate during colder temperatures when the heat pump runs out of heating capacity or is disabled due to a switchover/lockout temperature.
  .. [#boiler_elecaux] If ElectricAuxiliaryEnergy not provided, defaults as follows per `ANSI/RESNET/ICC 301-2025 Table 402.2.7 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2.7_Tbl402.2.7>`_:

                       \- **Oil boiler**: 330 kWh/yr

                       \- **Gas boiler**: 170 kWh/yr

.. _hvac_heating_shared_boiler:

Boiler (Shared)
~~~~~~~~~~~~~~~

Each shared boiler (serving multiple dwelling units) is entered as a ``/HPXML/Building/BuildingDetails/Systems/HVAC/HVACPlant/HeatingSystem``.
Shared boilers are only allowed if ``ResidentialFacilityType`` is "single-family attached" or "apartment unit".

  ============================================================  =======  ===========  =========================================  =========================  ========================  =========================================
  Element                                                       Type     Units        Constraints                                Required                   Default                   Notes
  ============================================================  =======  ===========  =========================================  =========================  ========================  =========================================
  ``SystemIdentifier``                                          id                                                               Yes                                                  Unique identifier
  ``AttachedToZone``                                            idref                 ``Zone`` (conditioned)                     See [#shboiler_zone]_                                ID of attached zone
  ``UnitLocation``                                              string                See [#shboiler_unitloc]_                   No                         other heated space        Location of boiler
  ``DistributionSystem``                                        idref                 ``HVACDistribution`` [#shboiler_distsys]_  Yes                                                  ID of attached distribution system
  ``IsSharedSystem``                                            boolean               true                                       Yes                                                  Whether it serves multiple dwelling units
  ``NumberofUnitsServed``                                       integer               > 1                                        Yes                                                  Number of dwelling units served
  ``HeatingSystemType/Boiler``                                  element                                                          Yes                                                  Type of heating system
  ``HeatingSystemType/Boiler/PilotLight``                       boolean                                                          No                         false                     Presence of standing pilot light (older, non-electric systems)
  ``HeatingSystemType/Boiler/extension/PilotLightBtuh``         double   Btu/hr       >= 0                                       No                         500                       Pilot light burn rate
  ``HeatingSystemFuel``                                         string                See [#shboiler_fuel]_                      Yes                                                  Fuel type
  ``AnnualHeatingEfficiency[Units="AFUE" or "Percent"]/Value``  double   frac         > 0, <= 1                                  Yes                                                  Rated heating efficiency
  ``FractionHeatLoadServed``                                    double   frac         >= 0, <= 1 [#shboiler_fracheat]_           See [#shboiler_fracheat]_                            Fraction of heating load served
  ``ElectricAuxiliaryEnergy`` or ``extension/SharedLoopWatts``  double   kWh/yr or W  >= 0                                       No                         See [#shboiler_loopaux]_  Electric auxiliary energy or shared loop power
  ``ElectricAuxiliaryEnergy`` or ``extension/FanCoilWatts``     double   kWh/yr or W  >= 0                                       No [#shboiler_fcaux]_                                Electric auxiliary energy or fan coil power
  ``extension/HeatingAutosizingFactor``                         double   frac         > 0                                        No                         1.0                       Heating autosizing capacity multiplier
  ``extension/HeatingAutosizingLimit``                          double   Btu/hr       > 0                                        No                         <none>                    Heating autosizing capacity limit
  ============================================================  =======  ===========  =========================================  =========================  ========================  =========================================

  .. [#shboiler_zone] AttachedToZone only required if conditioned zones are specified (see :ref:`zones_spaces`).
  .. [#shboiler_unitloc] UnitLocation choices are "conditioned space", "basement - unconditioned", "basement - conditioned", "attic - unvented", "attic - vented", "garage", "crawlspace - unvented", "crawlspace - vented", "other exterior", "other housing unit", "other heated space", "other multifamily buffer space", "other non-freezing space", "roof deck", "manufactured home belly", or "unconditioned space".
  .. [#shboiler_distsys] HVACDistribution type must be :ref:`hvac_distribution_hydronic` (type: "radiator", "baseboard", "radiant floor", "radiant ceiling", or "water loop") or :ref:`hvac_distribution_air` (type: "fan coil").
                         If the shared boiler has "water loop" distribution, a :ref:`hvac_hp_water_loop` must also be specified.
                         Note: The choice of hydronic distribution type does not currently affect simulation results; it is currently only used to know if there's an attached water loop heat pump or not.
  .. [#shboiler_fuel] HeatingSystemFuel choices are "electricity", "natural gas", "fuel oil", "fuel oil 1", "fuel oil 2", "fuel oil 4", "fuel oil 5/6", "diesel", "propane", "kerosene", "coal", "coke", "bituminous coal", "wood", or "wood pellets".
  .. [#shboiler_fracheat] The sum of all ``FractionHeatLoadServed`` (across all HVAC systems) must be less than or equal to 1.
                          FractionHeatLoadServed is required unless the heating system is a heat pump backup system (i.e., referenced by a ``HeatPump[BackupType="separate"]/BackupSystem``; see :ref:`hvac_heatpump`), in which case it is not allowed.
                          Heat pump backup will only operate during colder temperatures when the heat pump runs out of heating capacity or is disabled due to a switchover/lockout temperature.
  .. [#shboiler_loopaux] If SharedLoopWatts provided, ElectricAuxiliaryEnergy is calculated per `ANSI/RESNET/ICC 301-2025 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures>`_ Equation 4-66 as (SharedLoopWatts / NumberofUnitsServed + FanCoilWatts) * 2080 / 1000 kWh/yr, where FanCoilWatts is only used for fan coil distribution.
                         If neither ElectricAuxiliaryEnergy nor SharedLoopWatts provided, defaults as follows per `ANSI/RESNET/ICC 301-2019 Table 4.5.2(5) <https://codes.iccsafe.org/content/RESNET3012019P1/4-energy-rating-calculation-procedures-#RESNET3012019P1_Ch04_Sec4.5.2_Tbl4.5.2_5>`_:

                         \- **Shared boiler w/ baseboard**: 220 kWh/yr

                         \- **Shared boiler w/ water loop heat pump**: 265 kWh/yr

                         \- **Shared boiler w/ fan coil**: 438 kWh/yr

  .. [#shboiler_fcaux] FanCoilWatts only used if boiler connected to fan coil and SharedLoopWatts provided.

.. _hvac_heating_stove:

Stove
~~~~~

Each stove is entered as a ``/HPXML/Building/BuildingDetails/Systems/HVAC/HVACPlant/HeatingSystem``.

  ====================================================  =======  ======  =============================  ======================  ======================================  ===================
  Element                                               Type     Units   Constraints                    Required                Default                                 Notes
  ====================================================  =======  ======  =============================  ======================  ======================================  ===================
  ``SystemIdentifier``                                  id                                              Yes                                                             Unique identifier
  ``AttachedToZone``                                    idref            ``Zone`` (conditioned)         See [#stove_zone]_                                              ID of attached zone
  ``HeatingSystemType/Stove``                           element                                         Yes                                                             Type of heating system
  ``HeatingSystemType/Stove/PilotLight``                boolean                                         No                      false                                   Presence of standing pilot light (older, non-electric systems)
  ``HeatingSystemType/Stove/extension/PilotLightBtuh``  double   Btu/hr  >= 0                           No                      500                                     Pilot light burn rate
  ``HeatingSystemFuel``                                 string           See [#stove_fuel]_             Yes                                                             Fuel type
  ``HeatingCapacity``                                   double   Btu/hr  >= 0                           No                      :ref:`autosized <hvac_sizing_control>`  Heating output capacity
  ``AnnualHeatingEfficiency[Units="Percent"]/Value``    double   frac    > 0, <= 1                      Yes                                                             Heating efficiency
  ``FractionHeatLoadServed``                            double   frac    >= 0, <= 1 [#stove_fracheat]_  See [#stove_fracheat]_                                          Fraction of heating load served
  ``extension/FanPowerWatts``                           double   W       >= 0                           No                      40                                      Fan power
  ``extension/HeatingAutosizingFactor``                 double   frac    > 0                            No                      1.0                                     Heating autosizing capacity multiplier
  ``extension/HeatingAutosizingLimit``                  double   Btu/hr  > 0                            No                      <none>                                  Heating autosizing capacity limit
  ====================================================  =======  ======  =============================  ======================  ======================================  ===================

  .. [#stove_zone] AttachedToZone only required if conditioned zones are specified (see :ref:`zones_spaces`).
  .. [#stove_fuel] HeatingSystemFuel choices are "electricity", "natural gas", "fuel oil", "fuel oil 1", "fuel oil 2", "fuel oil 4", "fuel oil 5/6", "diesel", "propane", "kerosene", "coal", "coke", "bituminous coal", "wood", or "wood pellets".
  .. [#stove_fracheat] The sum of all ``FractionHeatLoadServed`` (across all HVAC systems) must be less than or equal to 1.
                       FractionHeatLoadServed is required unless the heating system is a heat pump backup system (i.e., referenced by a ``HeatPump[BackupType="separate"]/BackupSystem``; see :ref:`hvac_heatpump`), in which case it is not allowed.
                       Heat pump backup will only operate during colder temperatures when the heat pump runs out of heating capacity or is disabled due to a switchover/lockout temperature.

.. _hvac_heating_space_heater:

Space Heater
~~~~~~~~~~~~

Each space heater is entered as a ``/HPXML/Building/BuildingDetails/Systems/HVAC/HVACPlant/HeatingSystem``.

  ==========================================================  =======  ======  ================================  =========================  ======================================  ===================
  Element                                                     Type     Units   Constraints                       Required                   Default                                 Notes
  ==========================================================  =======  ======  ================================  =========================  ======================================  ===================
  ``SystemIdentifier``                                        id                                                 Yes                                                                Unique identifier
  ``AttachedToZone``                                          idref            ``Zone`` (conditioned)            See [#spacehtr_zone]_                                              ID of attached zone
  ``HeatingSystemType/SpaceHeater``                           element                                            Yes                                                                Type of heating system
  ``HeatingSystemType/SpaceHeater/PilotLight``                boolean                                            No                         false                                   Presence of standing pilot light (older, non-electric systems)
  ``HeatingSystemType/SpaceHeater/extension/PilotLightBtuh``  double   Btu/hr  >= 0                              No                         500                                     Pilot light burn rate
  ``HeatingSystemFuel``                                       string           See [#spacehtr_fuel]_             Yes                                                                Fuel type
  ``HeatingCapacity``                                         double   Btu/hr  >= 0                              No                         :ref:`autosized <hvac_sizing_control>`  Heating output capacity
  ``AnnualHeatingEfficiency[Units="Percent"]/Value``          double   frac    > 0, <= 1                         Yes                                                                Heating efficiency
  ``FractionHeatLoadServed``                                  double   frac    >= 0, <= 1 [#spacehtr_fracheat]_  See [#spacehtr_fracheat]_                                          Fraction of heating load served
  ``extension/FanPowerWatts``                                 double   W       >= 0                              No                         0                                       Fan power
  ``extension/HeatingAutosizingFactor``                       double   frac    > 0                               No                         1.0                                     Heating autosizing capacity multiplier
  ``extension/HeatingAutosizingLimit``                        double   Btu/hr  > 0                               No                         <none>                                  Heating autosizing capacity limit
  ==========================================================  =======  ======  ================================  =========================  ======================================  ===================

  .. [#spacehtr_zone] AttachedToZone only required if conditioned zones are specified (see :ref:`zones_spaces`).
  .. [#spacehtr_fuel] HeatingSystemFuel choices are "electricity", "natural gas", "fuel oil", "fuel oil 1", "fuel oil 2", "fuel oil 4", "fuel oil 5/6", "diesel", "propane", "kerosene", "coal", "coke", "bituminous coal", "wood", or "wood pellets".
  .. [#spacehtr_fracheat] The sum of all ``FractionHeatLoadServed`` (across all HVAC systems) must be less than or equal to 1.
                          FractionHeatLoadServed is required unless the heating system is a heat pump backup system (i.e., referenced by a ``HeatPump[BackupType="separate"]/BackupSystem``; see :ref:`hvac_heatpump`), in which case it is not allowed.
                          Heat pump backup will only operate during colder temperatures when the heat pump runs out of heating capacity or is disabled due to a switchover/lockout temperature.

.. _hvac_heating_fireplace:

Fireplace
~~~~~~~~~

Each fireplace is entered as a ``/HPXML/Building/BuildingDetails/Systems/HVAC/HVACPlant/HeatingSystem``.
Instead of modeling fireplaces as serving a fraction of the heating load, fireplaces can be assigned a therm/year usage using :ref:`fuel_loads`.

  ========================================================  =======  ======  =================================  ==========================  ======================================  ===================
  Element                                                   Type     Units   Constraints                        Required                    Default                                 Notes
  ========================================================  =======  ======  =================================  ==========================  ======================================  ===================
  ``SystemIdentifier``                                      id                                                  Yes                                                                 Unique identifier
  ``AttachedToZone``                                        idref            ``Zone`` (conditioned)             See [#fireplace_zone]_                                              ID of attached zone
  ``HeatingSystemType/Fireplace``                           element                                             Yes                                                                 Type of heating system
  ``HeatingSystemType/Fireplace/PilotLight``                boolean                                             No                          false                                   Presence of standing pilot light (older, non-electric systems)
  ``HeatingSystemType/Fireplace/extension/PilotLightBtuh``  double   Btu/hr  >= 0                               No                          500                                     Pilot light burn rate
  ``HeatingSystemFuel``                                     string           See [#fireplace_fuel]_             Yes                                                                 Fuel type
  ``HeatingCapacity``                                       double   Btu/hr  >= 0                               No                          :ref:`autosized <hvac_sizing_control>`  Heating output capacity
  ``AnnualHeatingEfficiency[Units="Percent"]/Value``        double   frac    > 0, <= 1                          Yes                                                                 Heating efficiency
  ``FractionHeatLoadServed``                                double   frac    >= 0, <= 1 [#fireplace_fracheat]_  See [#fireplace_fracheat]_                                          Fraction of heating load served
  ``extension/FanPowerWatts``                               double   W       >= 0                               No                          0                                       Fan power
  ``extension/HeatingAutosizingFactor``                     double   frac    > 0                                No                          1.0                                     Heating autosizing capacity multiplier
  ``extension/HeatingAutosizingLimit``                      double   Btu/hr  > 0                                No                          <none>                                  Heating autosizing capacity limit
  ========================================================  =======  ======  =================================  ==========================  ======================================  ===================

  .. [#fireplace_zone] AttachedToZone only required if conditioned zones are specified (see :ref:`zones_spaces`).
  .. [#fireplace_fuel] HeatingSystemFuel choices are "electricity", "natural gas", "fuel oil", "fuel oil 1", "fuel oil 2", "fuel oil 4", "fuel oil 5/6", "diesel", "propane", "kerosene", "coal", "coke", "bituminous coal", "wood", or "wood pellets".
  .. [#fireplace_fracheat] The sum of all ``FractionHeatLoadServed`` (across all HVAC systems) must be less than or equal to 1.
                           FractionHeatLoadServed is required unless the heating system is a heat pump backup system (i.e., referenced by a ``HeatPump[BackupType="separate"]/BackupSystem``; see :ref:`hvac_heatpump`), in which case it is not allowed.
                           Heat pump backup will only operate during colder temperatures when the heat pump runs out of heating capacity or is disabled due to a switchover/lockout temperature.

.. _hvac_cooling:

HPXML Cooling Systems
*********************

The following cooling system types can be modeled:

- :ref:`hvac_cooling_central_ac`
- :ref:`hvac_cooling_room_ac`
- :ref:`hvac_cooling_ptac`
- :ref:`hvac_cooling_evap_cooler`
- :ref:`hvac_cooling_minisplit_ac`
- :ref:`hvac_cooling_shared_chiller`
- :ref:`hvac_cooling_shared_tower`

.. _hvac_cooling_central_ac:

Central Air Conditioner
~~~~~~~~~~~~~~~~~~~~~~~

Each central air conditioner is entered as a ``/HPXML/Building/BuildingDetails/Systems/HVAC/HVACPlant/CoolingSystem``.

  ==========================================================  =======  ======  ====================================  ================  ======================================  ===========================================================
  Element                                                     Type     Units   Constraints                           Required          Default                                 Notes
  ==========================================================  =======  ======  ====================================  ================  ======================================  ===========================================================
  ``SystemIdentifier``                                        id                                                     Yes                                                       Unique identifier
  ``AttachedToZone``                                          idref            ``Zone`` (conditioned)                See [#cac_zone]_                                          ID of attached zone
  ``UnitLocation``                                            string           See [#cac_unitloc]_                   No                See [#cac_unitloc]_                     Location of air handler
  ``DistributionSystem``                                      idref            ``HVACDistribution`` [#cac_distsys]_  Yes                                                       ID of attached distribution system
  ``CoolingSystemType``                                       string           central air conditioner               Yes                                                       Type of cooling system
  ``CoolingSystemFuel``                                       string           electricity                           Yes                                                       Fuel type
  ``CoolingCapacity``                                         double   Btu/hr  >= 0                                  No                :ref:`autosized <hvac_sizing_control>`  Cooling output capacity at 95F
  ``CompressorType``                                          string           See [#cac_comptype]_                  Yes                                                       Type of compressor
  ``FractionCoolLoadServed``                                  double   frac    >= 0, <= 1 [#cac_fraccool]_           Yes                                                       Fraction of cooling load served
  ``AnnualCoolingEfficiency[Units="SEER2" or "SEER"]/Value``  double   Btu/Wh  > 0                                   Yes                                                       Rated cooling efficiency [#cac_seer]_
  ``AnnualCoolingEfficiency[Units="EER2" or "EER"]/Value``    double   Btu/Wh  > 0 [#cac_eer]_                       No                See [#cac_eer]_                         Rated cooling efficiency
  ``CoolingDetailedPerformanceData``                          element                                                No                <none>                                  Presence of :ref:`cooling detailed performance data <clg_detailed_perf_data>`
  ``extension/FanMotorType``                                  string           See [#cac_fanmotor]_                  No                See [#cac_fanmotor]_                    Blower fan model type
  ``extension/FanPowerWattsPerCFM``                           double   W/cfm   >= 0 [#cac_fanpower]_                 No                See [#cac_fanpower]_                    Blower fan efficiency at maximum fan speed
  ``extension/CoolingDesignAirflowCFM``                       double   cfm     >= 0                                  No                360 cfm/ton                             Blower fan cooling design airflow rate
  ``extension/AirflowDefectRatio``                            double   frac    >= -0.9, <= 9                         No                0.0                                     Deviation between design/installed airflow rates [#cac_airdefect]_
  ``extension/ChargeDefectRatio``                             double   frac    >= -0.9, <= 9                         No                0.0                                     Deviation between design/installed refrigerant charges [#cac_chgdefect]_
  ``extension/CrankcaseHeaterPowerWatts``                     double   W       >= 0                                  No                See [#cac_crankcase]_                   Crankcase heater power
  ``extension/CoolingAutosizingFactor``                       double   frac    > 0                                   No                1.0                                     Cooling autosizing capacity multiplier
  ``extension/CoolingAutosizingLimit``                        double   Btu/hr  > 0                                   No                <none>                                  Cooling autosizing capacity limit
  ``extension/EquipmentType``                                 string           See [#cac_equiptype]_                 No                split system                            Used for SEER2 and EER2 conversions
  ==========================================================  =======  ======  ====================================  ================  ======================================  ===========================================================

  .. [#cac_zone] AttachedToZone only required if conditioned zones are specified (see :ref:`zones_spaces`).
  .. [#cac_unitloc] UnitLocation choices are "conditioned space", "basement - unconditioned", "basement - conditioned", "attic - unvented", "attic - vented", "garage", "crawlspace - unvented", "crawlspace - vented", "other exterior", "other housing unit", "other heated space", "other multifamily buffer space", "other non-freezing space", "roof deck", "manufactured home belly", or "unconditioned space".
                    If not provided, defaults based on the distribution system:

                    \- **Air**: supply duct location with the largest area, otherwise "conditioned space"

                    \- **DSE**: "conditioned space" if ``AnnualCoolingDistributionSystemEfficiency`` is 1, otherwise "unconditioned space"

  .. [#cac_distsys] HVACDistribution type must be :ref:`hvac_distribution_air` (type: "regular velocity") or :ref:`hvac_distribution_dse`.
  .. [#cac_comptype] CompressorType choices are "single stage", "two stage", or "variable speed".
  .. [#cac_fraccool] The sum of all ``FractionCoolLoadServed`` (across all HVAC systems) must be less than or equal to 1.
  .. [#cac_seer] If SEER provided, converted to SEER2 using `ANSI/RESNET/ICC 301-2025 Table 404.1.4.1 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec404.1.4.1_Tbl404.1.4.1>`_. For example, SEER2 = SEER * 0.95 if EquipmentType is "split system".
  .. [#cac_eer] EER2 must also be <= SEER2; EER must also be < SEER.
                If neither EER2 nor EER provided, EER2 defaults to (0.73 * SEER2 + 1.47) for single stage, (0.63 * SEER2 + 2.34) for two stage, and (0.31 * SEER2 + 6.45) for variable speed, based on a regression analysis of `ENERGY STAR products <https://www.energystar.gov/products>`_.
                If EER provided, converted to EER2 using `ANSI/RESNET/ICC 301-2025 Table 404.1.4.1 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec404.1.4.1_Tbl404.1.4.1>`_. For example, EER2 = EER * 0.95 if EquipmentType is "split system".
  .. [#cac_fanmotor] FanMotorType choices are "PSC" (Permanent Split Capacitor) and "BPM" (Brushless Permanent Magnet).
                     If there is a heating system attached to the DistributionSystem, the heating and cooling systems cannot have different values for FanMotorType.
                     If not provided, defaults to using attached furnace FanMotorType if available, else "PSC" if CompressorType is "single stage", else "BPM".
  .. [#cac_fanpower] If there is a heating system attached to the DistributionSystem, the heating and cooling systems cannot have different values for FanPowerWattsPerCFM.
                     If not provided, defaults to using attached furnace W/cfm if available, else 0.5 W/cfm if FanMotorType is "PSC", else 0.375 W/cfm if FanMotorType is "BPM".
  .. [#cac_airdefect] AirflowDefectRatio is defined as (InstalledAirflow - DesignAirflow) / DesignAirflow; a value of zero means no airflow defect.
                      See `ANSI/RESNET/ACCA 310-2025 <https://codes.iccsafe.org/content/ICC3102025P1>`_ for more information.
  .. [#cac_chgdefect] ChargeDefectRatio is defined as (InstalledCharge - DesignCharge) / DesignCharge; a value of zero means no refrigerant charge defect.
                      A non-zero charge defect should typically only be applied for systems that are charged on site, not for systems that have pre-charged line sets.
                      See `ANSI/RESNET/ACCA 310-2025 <https://codes.iccsafe.org/content/ICC3102025P1>`_ for more information.
  .. [#cac_crankcase] If CrankcaseHeaterPowerWatts not provided, defaults to 10 W per ton of rated cooling capacity per `RESNET HERS Addendum 82 <https://www.resnet.us/wp-content/uploads/Addendum-82-HPAC-Modeling.pdf>`_.
  .. [#cac_equiptype] EquipmentType choices are "split system", "packaged system", "small duct high velocity system", or "space constrained system".

.. _hvac_cooling_room_ac:

Room Air Conditioner
~~~~~~~~~~~~~~~~~~~~

Each room air conditioner is entered as a ``/HPXML/Building/BuildingDetails/Systems/HVAC/HVACPlant/CoolingSystem``.

  ========================================================  ======  ======  =======================================  ===================  ======================================  ======================================
  Element                                                   Type    Units   Constraints                              Required             Default                                 Notes
  ========================================================  ======  ======  =======================================  ===================  ======================================  ======================================
  ``SystemIdentifier``                                      id                                                       Yes                                                          Unique identifier
  ``AttachedToZone``                                        idref           ``Zone`` (conditioned)                   See [#roomac_zone]_                                          ID of attached zone
  ``DistributionSystem``                                    idref           ``HVACDistribution`` [#roomac_distsys]_  No                                                           ID of attached distribution system
  ``CoolingSystemType``                                     string          room air conditioner                     Yes                                                          Type of cooling system
  ``CoolingSystemFuel``                                     string          electricity                              Yes                                                          Fuel type
  ``CoolingCapacity``                                       double  Btu/hr  >= 0                                     No                   :ref:`autosized <hvac_sizing_control>`  Cooling output capacity
  ``FractionCoolLoadServed``                                double  frac    >= 0, <= 1 [#roomac_fraccool]_           Yes                                                          Fraction of cooling load served
  ``AnnualCoolingEfficiency[Units="CEER" or "EER"]/Value``  double  Btu/Wh  > 0                                      Yes                                                          Rated cooling efficiency
  ``IntegratedHeatingSystemFuel``                           string          See [#roomac_integfuel]_                 No                   <none>                                  Fuel type of integrated heater
  ``extension/CrankcaseHeaterPowerWatts``                   double  W       >= 0                                     No                   0.0                                     Crankcase heater power
  ``extension/CoolingAutosizingFactor``                     double  frac    > 0                                      No                   1.0                                     Cooling autosizing capacity multiplier
  ``extension/CoolingAutosizingLimit``                      double  Btu/hr  > 0                                      No                   <none>                                  Cooling autosizing capacity limit
  ========================================================  ======  ======  =======================================  ===================  ======================================  ======================================

  .. [#roomac_zone] AttachedToZone only required if conditioned zones are specified (see :ref:`zones_spaces`).
  .. [#roomac_distsys] DistributionSystem is only allowed to accommodate attaching a :ref:`vent_fan_cfis` mechanical ventilation system to the ductless HVAC system.
                       If DistributionSystem provided, HVACDistribution type must be :ref:`hvac_distribution_dse` with a DSE of 1.
  .. [#roomac_fraccool] The sum of all ``FractionCoolLoadServed`` (across all HVAC systems) must be less than or equal to 1.
  .. [#roomac_integfuel] IntegratedHeatingSystemFuel choices are "electricity", "natural gas", "fuel oil", "fuel oil 1", "fuel oil 2", "fuel oil 4", "fuel oil 5/6", "diesel", "propane", "kerosene", "coal", "coke", "bituminous coal", "wood", or "wood pellets".

If the room air conditioner has integrated heating, additional information is entered in ``CoolingSystem``.
Note that a room air conditioner with reverse cycle heating should be entered as a heat pump; see :ref:`hvac_hp_room_ac_reverse_cycle`.

  ==================================================================  ======  ======  ==============================  ========  ======================================  ============================================
  Element                                                             Type    Units   Constraints                     Required  Default                                 Notes
  ==================================================================  ======  ======  ==============================  ========  ======================================  ============================================
  ``IntegratedHeatingSystemCapacity``                                 double  Btu/hr  >= 0                            No        :ref:`autosized <hvac_sizing_control>`  Heating output capacity of integrated heater
  ``IntegratedHeatingSystemAnnualEfficiency[Units="Percent"]/Value``  double  frac    > 0, <= 1                       Yes                                               Efficiency of integrated heater
  ``IntegratedHeatingSystemFractionHeatLoadServed``                   double  frac    >= 0, <= 1 [#roomac_fracheat]_  Yes                                               Fraction of heating load served
  ==================================================================  ======  ======  ==============================  ========  ======================================  ============================================

  .. [#roomac_fracheat] The sum of all ``FractionHeatLoadServed`` (across all HVAC systems) must be less than or equal to 1.

.. _hvac_cooling_ptac:

Packaged Terminal Air Conditioner
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

Each packaged terminal air conditioner (PTAC) is entered as a ``/HPXML/Building/BuildingDetails/Systems/HVAC/HVACPlant/CoolingSystem``.

  ========================================================  ======  ======  =====================================  =================  ======================================  ======================================
  Element                                                   Type    Units   Constraints                            Required           Default                                 Notes
  ========================================================  ======  ======  =====================================  =================  ======================================  ======================================
  ``SystemIdentifier``                                      id                                                     Yes                                                        Unique identifier
  ``AttachedToZone``                                        idref           ``Zone`` (conditioned)                 See [#ptac_zone]_                                          ID of attached zone
  ``DistributionSystem``                                    idref           ``HVACDistribution`` [#ptac_distsys]_  No                                                         ID of attached distribution system
  ``CoolingSystemType``                                     string          packaged terminal air conditioner      Yes                                                        Type of cooling system
  ``CoolingSystemFuel``                                     string          electricity                            Yes                                                        Fuel type
  ``CoolingCapacity``                                       double  Btu/hr  >= 0                                   No                 :ref:`autosized <hvac_sizing_control>`  Cooling output capacity
  ``FractionCoolLoadServed``                                double  frac    >= 0, <= 1 [#ptac_fraccool]_           Yes                                                        Fraction of cooling load served
  ``AnnualCoolingEfficiency[Units="CEER" or "EER"]/Value``  double  Btu/Wh  > 0                                    Yes                                                        Rated cooling efficiency
  ``IntegratedHeatingSystemFuel``                           string          See [#ptac_integfuel]_                 No                 <none>                                  Fuel type of integrated heater
  ``extension/CrankcaseHeaterPowerWatts``                   double  W       >= 0                                   No                 0.0                                     Crankcase heater power
  ``extension/CoolingAutosizingFactor``                     double  frac    > 0                                    No                 1.0                                     Cooling autosizing capacity multiplier
  ``extension/CoolingAutosizingLimit``                      double  Btu/hr  > 0                                    No                 <none>                                  Cooling autosizing capacity limit
  ========================================================  ======  ======  =====================================  =================  ======================================  ======================================

  .. [#ptac_zone] AttachedToZone only required if conditioned zones are specified (see :ref:`zones_spaces`).
  .. [#ptac_distsys] DistributionSystem is only allowed to accommodate attaching a :ref:`vent_fan_cfis` mechanical ventilation system to the ductless HVAC system.
                     If DistributionSystem provided, HVACDistribution type must be :ref:`hvac_distribution_dse` with a DSE of 1.
  .. [#ptac_fraccool] The sum of all ``FractionCoolLoadServed`` (across all HVAC systems) must be less than or equal to 1.
  .. [#ptac_integfuel] IntegratedHeatingSystemFuel choices are "electricity", "natural gas", "fuel oil", "fuel oil 1", "fuel oil 2", "fuel oil 4", "fuel oil 5/6", "diesel", "propane", "kerosene", "coal", "coke", "bituminous coal", "wood", or "wood pellets".

If the PTAC has integrated heating, additional information is entered in ``CoolingSystem``.
Note that a packaged terminal heat pump should be entered as a heat pump; see :ref:`hvac_hp_pthp`.

  ==================================================================  ======  ======  ============================  ========  ======================================  ============================================
  Element                                                             Type    Units   Constraints                   Required  Default                                 Notes
  ==================================================================  ======  ======  ============================  ========  ======================================  ============================================
  ``IntegratedHeatingSystemCapacity``                                 double  Btu/hr  >= 0                          No        :ref:`autosized <hvac_sizing_control>`  Heating output capacity of integrated heater
  ``IntegratedHeatingSystemAnnualEfficiency[Units="Percent"]/Value``  double  frac    > 0, <= 1                     Yes                                               Efficiency of integrated heater
  ``IntegratedHeatingSystemFractionHeatLoadServed``                   double  frac    >= 0, <= 1 [#ptac_fracheat]_  Yes                                               Fraction of heating load served
  ==================================================================  ======  ======  ============================  ========  ======================================  ============================================

  .. [#ptac_fracheat] The sum of all ``FractionHeatLoadServed`` (across all HVAC systems) must be less than or equal to 1.

.. _hvac_cooling_evap_cooler:

Evaporative Cooler
~~~~~~~~~~~~~~~~~~

Each evaporative cooler is entered as a ``/HPXML/Building/BuildingDetails/Systems/HVAC/HVACPlant/CoolingSystem``.

  =====================================  ======  ======  =====================================  =================  ======================================  ==================================
  Element                                Type    Units   Constraints                            Required           Default                                 Notes
  =====================================  ======  ======  =====================================  =================  ======================================  ==================================
  ``SystemIdentifier``                   id                                                     Yes                                                        Unique identifier
  ``AttachedToZone``                     idref           ``Zone`` (conditioned)                 See [#evap_zone]_                                          ID of attached zone
  ``DistributionSystem``                 idref           ``HVACDistribution`` [#evap_distsys]_  No                                                         ID of attached distribution system
  ``CoolingSystemType``                  string          evaporative cooler                     Yes                                                        Type of cooling system
  ``CoolingSystemFuel``                  string          electricity                            Yes                                                        Fuel type
  ``CoolingCapacity``                    double  Btu/hr  >= 0                                   No                 :ref:`autosized <hvac_sizing_control>`  Cooling output capacity
  ``FractionCoolLoadServed``             double  frac    >= 0, <= 1 [#evap_fraccool]_           Yes                                                        Fraction of cooling load served
  ``extension/CoolingAutosizingFactor``  double  frac    > 0                                    No                 1.0                                     Cooling autosizing capacity multiplier
  ``extension/CoolingAutosizingLimit``   double  Btu/hr  > 0                                    No                 <none>                                  Cooling autosizing capacity limit
  =====================================  ======  ======  =====================================  =================  ======================================  ==================================

  .. [#evap_zone] AttachedToZone only required if conditioned zones are specified (see :ref:`zones_spaces`).
  .. [#evap_distsys] If DistributionSystem provided, HVACDistribution type must be :ref:`hvac_distribution_air` (type: "regular velocity") or :ref:`hvac_distribution_dse`.
  .. [#evap_fraccool] The sum of all ``FractionCoolLoadServed`` (across all HVAC systems) must be less than or equal to 1.

.. _hvac_cooling_minisplit_ac:

Mini-Split Air Conditioner
~~~~~~~~~~~~~~~~~~~~~~~~~~

Each mini-split air conditioner is entered as a ``/HPXML/Building/BuildingDetails/Systems/HVAC/HVACPlant/CoolingSystem``.

  ==========================================================  =======  ======  =====================================  =================  ======================================  ===========================================================
  Element                                                     Type     Units   Constraints                            Required           Default                                 Notes
  ==========================================================  =======  ======  =====================================  =================  ======================================  ===========================================================
  ``SystemIdentifier``                                        id                                                      Yes                                                        Unique identifier
  ``AttachedToZone``                                          idref            ``Zone`` (conditioned)                 See [#msac_zone]_                                          ID of attached zone
  ``UnitLocation``                                            string           See [#msac_unitloc]_                   No                 See [#msac_unitloc]_                    Location of air handler
  ``DistributionSystem``                                      idref            ``HVACDistribution`` [#msac_distsys]_  No                                                         ID of attached distribution system
  ``CoolingSystemType``                                       string           mini-split                             Yes                                                        Type of cooling system
  ``CoolingSystemFuel``                                       string           electricity                            Yes                                                        Fuel type
  ``CoolingCapacity``                                         double   Btu/hr  >= 0                                   No                 :ref:`autosized <hvac_sizing_control>`  Cooling output capacity at 95F
  ``CompressorType``                                          string           variable speed                         Yes                                                        Type of compressor
  ``FractionCoolLoadServed``                                  double   frac    >= 0, <= 1 [#msac_fraccool]_           Yes                                                        Fraction of cooling load served
  ``AnnualCoolingEfficiency[Units="SEER2" or "SEER"]/Value``  double   Btu/Wh  > 0                                    Yes                                                        Rated cooling efficiency [#msac_seer]_
  ``AnnualCoolingEfficiency[Units="EER2" or "EER"]/Value``    double   Btu/Wh  > 0 [#msac_eer]_                       No                 See [#msac_eer]_                        Rated cooling efficiency
  ``CoolingDetailedPerformanceData``                          element                                                 No                 <none>                                  Presence of :ref:`cooling detailed performance data <clg_detailed_perf_data>`
  ``extension/FanMotorType``                                  string           See [#msac_fanmotor]_                  No                 BPM                                     Blower fan model type
  ``extension/FanPowerWattsPerCFM``                           double   W/cfm   >= 0 [#msac_fanpower]_                 No                 See [#msac_fanpower]_                   Blower fan efficiency at maximum fan speed
  ``extension/CoolingDesignAirflowCFM``                       double   cfm     >= 0                                   No                 360 cfm/ton                             Blower fan cooling design airflow rate
  ``extension/AirflowDefectRatio``                            double   frac    >= -0.9, <= 9                          No                 0.0                                     Deviation between design/installed airflow rates [#msac_airdefect]_
  ``extension/ChargeDefectRatio``                             double   frac    >= -0.9, <= 9                          No                 0.0                                     Deviation between design/installed refrigerant charges [#msac_chgdefect]_
  ``extension/CrankcaseHeaterPowerWatts``                     double   W       >= 0                                   No                 See [#msac_crankcase]_                  Crankcase heater power
  ``extension/CoolingAutosizingFactor``                       double   frac    > 0                                    No                 1.0                                     Cooling autosizing capacity multiplier
  ``extension/CoolingAutosizingLimit``                        double   Btu/hr  > 0                                    No                 <none>                                  Cooling autosizing capacity limit
  ==========================================================  =======  ======  =====================================  =================  ======================================  ===========================================================

  .. [#msac_zone] AttachedToZone only required if conditioned zones are specified (see :ref:`zones_spaces`).
  .. [#msac_unitloc] UnitLocation choices are "conditioned space", "basement - unconditioned", "basement - conditioned", "attic - unvented", "attic - vented", "garage", "crawlspace - unvented", "crawlspace - vented", "other exterior", "other housing unit", "other heated space", "other multifamily buffer space", "other non-freezing space", "roof deck", "manufactured home belly", or "unconditioned space".
                     If not provided, defaults based on the distribution system:

                     \- **Air**: supply duct location with the largest area, otherwise "conditioned space"

                     \- **DSE**: "conditioned space" if ``AnnualCoolingDistributionSystemEfficiency`` is 1, otherwise "unconditioned space"

                     \- **None (ductless)**: "conditioned space"

  .. [#msac_distsys] If DistributionSystem provided, HVACDistribution type must be :ref:`hvac_distribution_air` (type: "regular velocity") or :ref:`hvac_distribution_dse`.
  .. [#msac_fraccool] The sum of all ``FractionCoolLoadServed`` (across all HVAC systems) must be less than or equal to 1.
  .. [#msac_seer] If SEER provided, converted to SEER2 using `ANSI/RESNET/ICC 301-2025 Table 404.1.4.1 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec404.1.4.1_Tbl404.1.4.1>`_, where SEER2 = SEER * 0.95 if ducted and SEER2 = SEER if ductless.
  .. [#msac_eer] EER2 must also be <= SEER2; EER must also be < SEER.
                 If neither EER2 nor EER provided, EER2 defaults to (0.73 * SEER2 + 1.47) for single stage, (0.63 * SEER2 + 2.34) for two stage, and (0.31 * SEER2 + 6.45) for variable speed, based on a regression analysis of `ENERGY STAR products <https://www.energystar.gov/products>`_.
                 If EER provided, converted to EER2 using `ANSI/RESNET/ICC 301-2025 Table 404.1.4.1 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec404.1.4.1_Tbl404.1.4.1>`_, where EER2 = EER * 0.95 if ducted and EER2 = EER if ductless.
  .. [#msac_fanmotor] FanMotorType choices are "PSC" (Permanent Split Capacitor) and "BPM" (Brushless Permanent Magnet).
                      If there is a heating system attached to the DistributionSystem, the heating and cooling systems cannot have different values for FanMotorType.
  .. [#msac_fanpower] If there is a heating system attached to the DistributionSystem, the heating and cooling systems cannot have different values for FanPowerWattsPerCFM.
                      If not provided, defaults to 0.07 W/cfm for ductless systems and 0.18 W/cfm for ducted systems.
  .. [#msac_airdefect] AirflowDefectRatio is defined as (InstalledAirflow - DesignAirflow) / DesignAirflow; a value of zero means no airflow defect.
                       A non-zero airflow defect can only be applied for systems attached to a distribution system.
                       See `ANSI/RESNET/ACCA 310-2025 <https://codes.iccsafe.org/content/ICC3102025P1>`_ for more information.
  .. [#msac_chgdefect] ChargeDefectRatio is defined as (InstalledCharge - DesignCharge) / DesignCharge; a value of zero means no refrigerant charge defect.
                       A non-zero charge defect should typically only be applied for systems that are charged on site, not for systems that have pre-charged line sets.
                       See `ANSI/RESNET/ACCA 310-2025 <https://codes.iccsafe.org/content/ICC3102025P1>`_ for more information.
  .. [#msac_crankcase] If CrankcaseHeaterPowerWatts not provided, defaults to 10 W per ton of rated cooling capacity per `RESNET HERS Addendum 82 <https://www.resnet.us/wp-content/uploads/Addendum-82-HPAC-Modeling.pdf>`_.

.. _hvac_cooling_shared_chiller:

Chiller (Shared)
~~~~~~~~~~~~~~~~

Each shared chiller (serving multiple dwelling units) is entered as a ``/HPXML/Building/BuildingDetails/Systems/HVAC/HVACPlant/CoolingSystem``.
Shared chillers are only allowed if ``ResidentialFacilityType`` is "single-family attached" or "apartment unit".

  =================================================  =======  ======  ========================================  ========================  =======  =========================================
  Element                                            Type     Units   Constraints                               Required                  Default  Notes
  =================================================  =======  ======  ========================================  ========================  =======  =========================================
  ``SystemIdentifier``                               id                                                         Yes                                Unique identifier
  ``AttachedToZone``                                 idref            ``Zone`` (conditioned)                    See [#chiller_zone]_               ID of attached zone
  ``DistributionSystem``                             idref            ``HVACDistribution`` [#chiller_distsys]_  Yes                                ID of attached distribution system
  ``IsSharedSystem``                                 boolean          true                                      Yes                                Whether it serves multiple dwelling units
  ``NumberofUnitsServed``                            integer          > 1                                       Yes                                Number of dwelling units served
  ``CoolingSystemType``                              string           chiller                                   Yes                                Type of cooling system
  ``CoolingSystemFuel``                              string           electricity                               Yes                                Fuel type
  ``CoolingCapacity``                                double   Btu/hr  >= 0                                      Yes                                Total cooling output capacity
  ``FractionCoolLoadServed``                         double   frac    >= 0, <= 1 [#chiller_fraccool]_           Yes                                Fraction of cooling load served
  ``AnnualCoolingEfficiency[Units="kW/ton"]/Value``  double   kW/ton  > 0                                       Yes                                Rated cooling efficiency
  ``extension/SharedLoopWatts``                      double   W       >= 0                                      Yes                                Pumping and fan power serving the system
  ``extension/FanCoilWatts``                         double   W       >= 0                                      See [#chiller_fancoilw]_           Fan coil power
  ``extension/CoolingAutosizingFactor``              double   frac    > 0                                       No                        1.0      Cooling autosizing capacity multiplier
  ``extension/CoolingAutosizingLimit``               double   Btu/hr  > 0                                       No                        <none>   Cooling autosizing capacity limit
  =================================================  =======  ======  ========================================  ========================  =======  =========================================

  .. [#chiller_zone] AttachedToZone only required if conditioned zones are specified (see :ref:`zones_spaces`).
  .. [#chiller_distsys] HVACDistribution type must be :ref:`hvac_distribution_hydronic` (type: "radiator", "baseboard", "radiant floor", "radiant ceiling", or "water loop") or :ref:`hvac_distribution_air` (type: "fan coil").
                        If the chiller has "water loop" distribution, a :ref:`hvac_hp_water_loop` must also be specified.
  .. [#chiller_fraccool] The sum of all ``FractionCoolLoadServed`` (across all HVAC systems) must be less than or equal to 1.
  .. [#chiller_fancoilw] FanCoilWatts only required if chiller connected to fan coil.

.. note::

  Chillers are modeled as central air conditioners with a SEER equivalent based on `ANSI/RESNET/ICC 301-2025 Section 404.1.4.2 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec404.1.4.2>`_.

.. _hvac_cooling_shared_tower:

Cooling Tower (Shared)
~~~~~~~~~~~~~~~~~~~~~~

Each shared cooling tower (serving multiple dwelling units) is entered as a ``/HPXML/Building/BuildingDetails/Systems/HVAC/HVACPlant/CoolingSystem``.
Shared cooling towers are only allowed if ``ResidentialFacilityType`` is "single-family attached" or "apartment unit".

  =====================================  =======  ======  ======================================  ==================  =======  =========================================
  Element                                Type     Units   Constraints                             Required            Default  Notes
  =====================================  =======  ======  ======================================  ==================  =======  =========================================
  ``SystemIdentifier``                   id                                                       Yes                          Unique identifier
  ``AttachedToZone``                     idref            ``Zone`` (conditioned)                  See [#tower_zone]_           ID of attached zone
  ``DistributionSystem``                 idref            ``HVACDistribution`` [#tower_distsys]_  Yes                          ID of attached distribution system
  ``IsSharedSystem``                     boolean          true                                    Yes                          Whether it serves multiple dwelling units
  ``NumberofUnitsServed``                integer          > 1                                     Yes                          Number of dwelling units served
  ``CoolingSystemType``                  string           cooling tower                           Yes                          Type of cooling system
  ``CoolingSystemFuel``                  string           electricity                             Yes                          Fuel type
  ``FractionCoolLoadServed``             double   frac    >= 0, <= 1 [#tower_fraccool]_           Yes                          Fraction of cooling load served
  ``extension/SharedLoopWatts``          double   W       >= 0                                    Yes                          Pumping and fan power serving the system
  ``extension/CoolingAutosizingFactor``  double   frac    > 0                                     No                  1.0      Cooling autosizing capacity multiplier
  ``extension/CoolingAutosizingLimit``   double   Btu/hr  > 0                                     No                  <none>   Cooling autosizing capacity limit
  =====================================  =======  ======  ======================================  ==================  =======  =========================================

  .. [#tower_zone] AttachedToZone only required if conditioned zones are specified (see :ref:`zones_spaces`).
  .. [#tower_distsys] HVACDistribution type must be :ref:`hvac_distribution_hydronic` (type: "water loop").
                      A :ref:`hvac_hp_water_loop` must also be specified.
  .. [#tower_fraccool] The sum of all ``FractionCoolLoadServed`` (across all HVAC systems) must be less than or equal to 1.

.. note::

  Cooling towers w/ water loop heat pumps are modeled as central air conditioners with a SEER equivalent based on `ANSI/RESNET/ICC 301-2025 Section 404.1.4.3 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec404.1.4.3>`_.

.. _hvac_heatpump:

HPXML Heat Pumps
****************

The following heat pump types can be modeled:

- :ref:`hvac_hp_air_to_air`
- :ref:`hvac_hp_mini_split`
- :ref:`hvac_hp_pthp`
- :ref:`hvac_hp_room_ac_reverse_cycle`
- :ref:`hvac_hp_ground_to_air`
- :ref:`hvac_hp_water_loop`

.. _hvac_hp_air_to_air:

Air-to-Air Heat Pump
~~~~~~~~~~~~~~~~~~~~

Each air-to-air heat pump is entered as a ``/HPXML/Building/BuildingDetails/Systems/HVAC/HVACPlant/HeatPump``.

  ==================================================================  =======  ==============  =====================================  =================  ======================================  =================================================
  Element                                                             Type     Units           Constraints                            Required           Default                                 Notes
  ==================================================================  =======  ==============  =====================================  =================  ======================================  =================================================
  ``SystemIdentifier``                                                id                                                              Yes                                                        Unique identifier
  ``AttachedToZone``                                                  idref                    ``Zone`` (conditioned)                 See [#ashp_zone]_                                          ID of attached zone
  ``UnitLocation``                                                    string                   See [#ashp_unitloc]_                   No                 See [#ashp_unitloc]_                    Location of air handler
  ``DistributionSystem``                                              idref                    ``HVACDistribution`` [#ashp_distsys]_  Yes                                                        ID of attached distribution system
  ``HeatPumpType``                                                    string                   air-to-air                             Yes                                                        Type of heat pump
  ``HeatPumpFuel``                                                    string                   electricity                            Yes                                                        Fuel type
  ``HeatingCapacity``                                                 double   Btu/hr          >= 0                                   No                 :ref:`autosized <hvac_sizing_control>`  Heating output capacity at 47F
  ``HeatingCapacity17F`` or ``extension/HeatingCapacityFraction17F``  double   Btu/hr or frac  >= 0, <= HeatingCapacity or < 1        No                 See [#ashp_htgcap17f]_                  Heating output capacity at 17F
  ``CoolingCapacity``                                                 double   Btu/hr          >= 0                                   No                 :ref:`autosized <hvac_sizing_control>`  Cooling output capacity at 95F
  ``CompressorType``                                                  string                   See [#ashp_comptype]_                  Yes                                                        Type of compressor
  ``CompressorLockoutTemperature``                                    double   F                                                      No                 See [#ashp_complock]_                   Minimum outdoor temperature for compressor operation
  ``BackupType``                                                      string                   See [#ashp_bkuptype]_                  No                 <none>                                  Type of backup heating
  ``FractionHeatLoadServed``                                          double   frac            >= 0, <= 1 [#ashp_fracheat]_           Yes                                                        Fraction of heating load served
  ``FractionCoolLoadServed``                                          double   frac            >= 0, <= 1 [#ashp_fraccool]_           Yes                                                        Fraction of cooling load served
  ``AnnualCoolingEfficiency[Units="SEER2" or "SEER"]/Value``          double   Btu/Wh          > 0                                    See [#ashp_seer]_                                          Rated cooling efficiency
  ``AnnualCoolingEfficiency[Units="EER2" or "EER"]/Value``            double   Btu/Wh          > 0 [#ashp_eer]_                       No                 See [#ashp_eer]_                        Rated cooling efficiency
  ``AnnualHeatingEfficiency[Units="HSPF2" or "HSPF"]/Value``          double   Btu/Wh          > 0                                    See [#ashp_hspf]_                                          Rated heating efficiency
  ``CoolingDetailedPerformanceData``                                  element                                                         No                 <none>                                  Presence of :ref:`cooling detailed performance data <clg_detailed_perf_data>`
  ``HeatingDetailedPerformanceData``                                  element                                                         No                 <none>                                  Presence of :ref:`heating detailed performance data <htg_detailed_perf_data>`
  ``extension/FanMotorType``                                          string                   See [#ashp_fanmotor]_                  No                 See [#ashp_fanmotor]_                   Blower fan model type
  ``extension/FanPowerWattsPerCFM``                                   double   W/cfm           >= 0                                   No                 See [#ashp_fanpower]_                   Blower fan efficiency at maximum fan speed
  ``extension/HeatingDesignAirflowCFM``                               double   cfm             >= 0                                   No                 See [#ashp_htgcfm]_                     Blower fan heating design airflow rate
  ``extension/CoolingDesignAirflowCFM``                               double   cfm             >= 0                                   No                 See [#ashp_clgcfm]_                     Blower fan cooling design airflow rate
  ``extension/AirflowDefectRatio``                                    double   frac            >= -0.9, <= 9                          No                 0.0                                     Deviation between design/installed airflow rates [#ashp_airdefect]_
  ``extension/ChargeDefectRatio``                                     double   frac            >= -0.9, <= 9                          No                 0.0                                     Deviation between design/installed refrigerant charges [#ashp_chgdefect]_
  ``extension/CrankcaseHeaterPowerWatts``                             double   W               >= 0                                   No                 See [#ashp_crankcase]_                  Crankcase heater power
  ``extension/PanHeaterPowerWatts``                                   double   W               >= 0                                   No                 150.0                                   Pan heater power
  ``extension/PanHeaterControlType``                                  string                   See [#ashp_panheater]_                 No                 continuous                              Pan heater control type
  ``extension/BackupHeatingActiveDuringDefrost``                      boolean                                                         No                 See [#ashp_defrost]_                    Whether integrated backup heat is used during defrost
  ``extension/CoolingAutosizingFactor``                               double   frac            > 0                                    No                 1.0                                     Cooling autosizing capacity multiplier
  ``extension/HeatingAutosizingFactor``                               double   frac            > 0                                    No                 1.0                                     Heating autosizing capacity multiplier
  ``extension/CoolingAutosizingLimit``                                double   Btu/hr          > 0                                    No                 <none>                                  Cooling autosizing capacity limit
  ``extension/HeatingAutosizingLimit``                                double   Btu/hr          > 0                                    No                 <none>                                  Heating autosizing capacity limit
  ``extension/EquipmentType``                                         string                   See [#ashp_equiptype]_                 No                 split system                            Used for SEER2, EER2, and HSPF2 conversions
  ==================================================================  =======  ==============  =====================================  =================  ======================================  =================================================

  .. [#ashp_zone] AttachedToZone only required if conditioned zones are specified (see :ref:`zones_spaces`).
  .. [#ashp_unitloc] UnitLocation choices are "conditioned space", "basement - unconditioned", "basement - conditioned", "attic - unvented", "attic - vented", "garage", "crawlspace - unvented", "crawlspace - vented", "other exterior", "other housing unit", "other heated space", "other multifamily buffer space", "other non-freezing space", "roof deck", "manufactured home belly", or "unconditioned space".
                     If not provided, defaults based on the distribution system:

                     \- **Air**: supply duct location with the largest area, otherwise "conditioned space"

                     \- **DSE**: "conditioned space" if ``AnnualHeatingDistributionSystemEfficiency``/``AnnualCoolingDistributionSystemEfficiency`` are 1, otherwise "unconditioned space"

  .. [#ashp_distsys] HVACDistribution type must be :ref:`hvac_distribution_air` (type: "regular velocity") or :ref:`hvac_distribution_dse`.
  .. [#ashp_htgcap17f] If neither HeatingCapacity17F nor extension/HeatingCapacityFraction17F nor HeatingDetailedPerformanceData provided, heating capacity fraction at 17F defaults to 0.626 for single/two stage and 0.69 for variable speed.
                       The extension/HeatingCapacityFraction17F input is a more flexible alternative to HeatingCapacity17F, as it can apply to autosized systems.
                       Either input approach can be used, but not both.
                       HeatingCapacityFraction17F is defined as the heating output capacity at 17F divided by the heating output capacity at 47F.
  .. [#ashp_comptype] CompressorType choices are "single stage", "two stage", or "variable speed".
  .. [#ashp_complock] If neither CompressorLockoutTemperature nor BackupHeatingSwitchoverTemperature provided, CompressorLockoutTemperature defaults to 40F if fossil fuel backup otherwise -20F if CompressorType is "variable speed" otherwise 0F.
  .. [#ashp_bkuptype] BackupType choices are "integrated" or "separate".
                      Heat pump backup will only operate during colder temperatures when the heat pump runs out of heating capacity or is disabled due to a switchover/lockout temperature.
                      Use "integrated" if the heat pump's distribution system and blower fan power applies to the backup heating (e.g., built-in electric strip heat or an integrated backup furnace, i.e., a dual-fuel heat pump).
                      Use "separate" if the backup system has its own distribution system (e.g., electric baseboard or a boiler).
                      Additional backup inputs are described in :ref:`hvac_hp_backup`.
  .. [#ashp_fracheat] The sum of all ``FractionHeatLoadServed`` (across all HVAC systems) must be less than or equal to 1.
  .. [#ashp_fraccool] The sum of all ``FractionCoolLoadServed`` (across all HVAC systems) must be less than or equal to 1.
  .. [#ashp_seer] AnnualCoolingEfficiency is required unless the heat pump only provides heating (i.e., FractionCoolLoadServed = 0).
                  If SEER provided, converted to SEER2 using `ANSI/RESNET/ICC 301-2025 Table 404.1.4.1 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec404.1.4.1_Tbl404.1.4.1>`_. For example, SEER2 = SEER * 0.95 if EquipmentType is "split system".
  .. [#ashp_eer] EER2 must also be <= SEER2; EER must also be < SEER.
                 If neither EER2 nor EER provided, EER2 defaults to (0.73 * SEER2 + 1.47) for single stage, (0.63 * SEER2 + 2.34) for two stage, and (0.31 * SEER2 + 6.45) for variable speed, based on a regression analysis of `ENERGY STAR products <https://www.energystar.gov/products>`_.
                 If EER provided, converted to EER2 using `ANSI/RESNET/ICC 301-2025 Table 404.1.4.1 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec404.1.4.1_Tbl404.1.4.1>`_. For example, EER2 = EER * 0.95 if EquipmentType is "split system".
  .. [#ashp_hspf] AnnualHeatingEfficiency is required unless the heat pump only provides cooling (i.e., FractionHeatLoadServed = 0).
                  If HSPF provided, converted to HSPF2 using `ANSI/RESNET/ICC 301-2025 Table 404.1.4.1 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec404.1.4.1_Tbl404.1.4.1>`_. For example, HSPF2 = HSPF * 0.85 if EquipmentType is "split system".
  .. [#ashp_fanmotor] FanMotorType choices are "PSC" (Permanent Split Capacitor) and "BPM" (Brushless Permanent Magnet).
                      If not provided, defaults to "PSC" if CompressorType is "single stage", else "BPM".
  .. [#ashp_fanpower] If FanPowerWattsPerCFM not provided, defaults to 0.5 W/cfm if FanMotorType is "PSC", else 0.375 W/cfm if FanMotorType is "BPM".
  .. [#ashp_htgcfm] If HeatingDesignAirflowCFM not provided, defaults to cfm/ton based on CoolingDesignAirflowCFM if provided, else 360 cfm/ton.
  .. [#ashp_clgcfm] If CoolingDesignAirflowCFM not provided, defaults to cfm/ton based on HeatingDesignAirflowCFM if provided, else 360 cfm/ton.
  .. [#ashp_airdefect] AirflowDefectRatio is defined as (InstalledAirflow - DesignAirflow) / DesignAirflow; a value of zero means no airflow defect.
                       See `ANSI/RESNET/ACCA 310-2025 <https://codes.iccsafe.org/content/ICC3102025P1>`_ for more information.
  .. [#ashp_chgdefect] ChargeDefectRatio is defined as (InstalledCharge - DesignCharge) / DesignCharge; a value of zero means no refrigerant charge defect.
                       A non-zero charge defect should typically only be applied for systems that are charged on site, not for systems that have pre-charged line sets.
                       See `ANSI/RESNET/ACCA 310-2025 <https://codes.iccsafe.org/content/ICC3102025P1>`_ for more information.
  .. [#ashp_crankcase] If CrankcaseHeaterPowerWatts not provided, defaults to 10 W per ton of rated cooling capacity per `RESNET HERS Addendum 82 <https://www.resnet.us/wp-content/uploads/Addendum-82-HPAC-Modeling.pdf>`_.
                       If the heat pump only provides heating (i.e., FractionCoolLoadServed = 0), the rated heating capacity is used instead.
  .. [#ashp_panheater] PanHeaterControlType choices are "continuous", "heat pump mode", or "defrost mode".
                       If "continuous", the pan heater will operate anytime the outdoor temperature is below 32F and above the minimum compressor operating temperature.
                       If "heat pump mode", the pan heater will operate anytime the outdoor temperature is below 32F and the heat pump is operating.
                       If "defrost mode", the pan heater will operate anytime the outdoor temperature is below 32F and the heat pump is operating in defrost mode.
  .. [#ashp_defrost] If not provided, defaults to true if BackupType="integrated", otherwise false.
                     If true, the backup heating system is assumed to offset reduced heating capacity during defrost when its capacity is sufficient.
  .. [#ashp_equiptype] EquipmentType choices are "split system", "packaged system", "small duct high velocity system", or "space constrained system".

.. _hvac_hp_mini_split:

Mini-Split Heat Pump
~~~~~~~~~~~~~~~~~~~~

Each mini-split heat pump is entered as a ``/HPXML/Building/BuildingDetails/Systems/HVAC/HVACPlant/HeatPump``.
Each ``HeatPump`` should represent a single outdoor unit, whether connected to one indoor head or multiple indoor heads.

  ==================================================================  =======  ==============  =====================================  =================  ======================================  ==============================================
  Element                                                             Type     Units           Constraints                            Required           Default                                 Notes
  ==================================================================  =======  ==============  =====================================  =================  ======================================  ==============================================
  ``SystemIdentifier``                                                id                                                              Yes                                                        Unique identifier
  ``AttachedToZone``                                                  idref                    ``Zone`` (conditioned)                 See [#mshp_zone]_                                          ID of attached zone
  ``UnitLocation``                                                    string                   See [#mshp_unitloc]_                   No                 See [#mshp_unitloc]_                    Location of air handler
  ``DistributionSystem``                                              idref                    ``HVACDistribution`` [#mshp_distsys]_  No                                                         ID of attached distribution system, if present
  ``HeatPumpType``                                                    string                   mini-split                             Yes                                                        Type of heat pump
  ``HeatPumpFuel``                                                    string                   electricity                            Yes                                                        Fuel type
  ``HeatingCapacity``                                                 double   Btu/hr          >= 0                                   No                 :ref:`autosized <hvac_sizing_control>`  Heating output capacity at 47F
  ``HeatingCapacity17F`` or ``extension/HeatingCapacityFraction17F``  double   Btu/hr or frac  >= 0, <= HeatingCapacity or < 1        No                 See [#mshp_htgcap17f]_                  Heating output capacity at 17F
  ``CoolingCapacity``                                                 double   Btu/hr          >= 0                                   No                 :ref:`autosized <hvac_sizing_control>`  Cooling output capacity at 95F
  ``CompressorType``                                                  string                   variable speed                         Yes                                                        Type of compressor
  ``CompressorLockoutTemperature``                                    double   F                                                      No                 See [#mshp_complock]_                   Minimum outdoor temperature for compressor operation
  ``BackupType``                                                      string                   See [#mshp_bkuptype]_                  No                 <none>                                  Type of backup heating
  ``FractionHeatLoadServed``                                          double   frac            >= 0, <= 1 [#mshp_fracheat]_           Yes                                                        Fraction of heating load served
  ``FractionCoolLoadServed``                                          double   frac            >= 0, <= 1 [#mshp_fraccool]_           Yes                                                        Fraction of cooling load served
  ``AnnualCoolingEfficiency[Units="SEER2" or "SEER"]/Value``          double   Btu/Wh          > 0                                    See [#mshp_seer]_                                          Rated cooling efficiency
  ``AnnualCoolingEfficiency[Units="EER2" or "EER"]/Value``            double   Btu/Wh          > 0 [#mshp_eer]_                       No                 See [#mshp_eer]_                        Rated cooling efficiency
  ``AnnualHeatingEfficiency[Units="HSPF2" or "HSPF"]/Value``          double   Btu/Wh          > 0                                    See [#mshp_hspf]_                                          Rated heating efficiency
  ``CoolingDetailedPerformanceData``                                  element                                                         No                 <none>                                  Presence of :ref:`cooling detailed performance data <clg_detailed_perf_data>`
  ``HeatingDetailedPerformanceData``                                  element                                                         No                 <none>                                  Presence of :ref:`heating detailed performance data <htg_detailed_perf_data>`
  ``extension/FanMotorType``                                          string                   See [#mshp_fanmotor]_                  No                 BPM                                     Blower fan model type
  ``extension/FanPowerWattsPerCFM``                                   double   W/cfm           >= 0                                   No                 0.07 if ductless, else 0.18             Blower fan efficiency at maximum fan speed
  ``extension/HeatingDesignAirflowCFM``                               double   cfm             >= 0                                   No                 See [#mshp_htgcfm]_                     Blower fan heating design airflow rate
  ``extension/CoolingDesignAirflowCFM``                               double   cfm             >= 0                                   No                 See [#mshp_clgcfm]_                     Blower fan cooling design airflow rate
  ``extension/AirflowDefectRatio``                                    double   frac            >= -0.9, <= 9                          No                 0.0                                     Deviation between design/installed airflow rates [#mshp_airdefect]_
  ``extension/ChargeDefectRatio``                                     double   frac            >= -0.9, <= 9                          No                 0.0                                     Deviation between design/installed refrigerant charges [#mshp_chgdefect]_
  ``extension/CrankcaseHeaterPowerWatts``                             double   W               >= 0                                   No                 See [#mshp_crankcase]_                  Crankcase heater power
  ``extension/PanHeaterPowerWatts``                                   double   W               >= 0                                   No                 150.0                                   Pan heater power
  ``extension/PanHeaterControlType``                                  string                   See [#mshp_panheater]_                 No                 continuous                              Pan heater control type
  ``extension/BackupHeatingActiveDuringDefrost``                      boolean                                                         No                 See [#mshp_defrost]_                    Whether integrated backup heat is used during defrost
  ``extension/CoolingAutosizingFactor``                               double   frac            > 0                                    No                 1.0                                     Cooling autosizing capacity multiplier
  ``extension/HeatingAutosizingFactor``                               double   frac            > 0                                    No                 1.0                                     Heating autosizing capacity multiplier
  ``extension/CoolingAutosizingLimit``                                double   Btu/hr          > 0                                    No                 <none>                                  Cooling autosizing capacity limit
  ``extension/HeatingAutosizingLimit``                                double   Btu/hr          > 0                                    No                 <none>                                  Heating autosizing capacity limit
  ==================================================================  =======  ==============  =====================================  =================  ======================================  ==============================================

  .. [#mshp_zone] AttachedToZone only required if conditioned zones are specified (see :ref:`zones_spaces`).
  .. [#mshp_unitloc] UnitLocation choices are "conditioned space", "basement - unconditioned", "basement - conditioned", "attic - unvented", "attic - vented", "garage", "crawlspace - unvented", "crawlspace - vented", "other exterior", "other housing unit", "other heated space", "other multifamily buffer space", "other non-freezing space", "roof deck", "manufactured home belly", or "unconditioned space".
                     If not provided, defaults based on the distribution system:

                     \- **Air**: supply duct location with the largest area, otherwise "conditioned space"

                     \- **DSE**: "conditioned space" if ``AnnualHeatingDistributionSystemEfficiency``/``AnnualCoolingDistributionSystemEfficiency`` are 1, otherwise "unconditioned space"

                     \- **None (ductless)**: "conditioned space"

  .. [#mshp_distsys] If DistributionSystem provided, HVACDistribution type must be :ref:`hvac_distribution_air` (type: "regular velocity") or :ref:`hvac_distribution_dse`.
  .. [#mshp_htgcap17f] If neither HeatingCapacity17F nor extension/HeatingCapacityFraction17F nor HeatingDetailedPerformanceData provided, heating capacity fraction at 17F defaults to 0.69.
                       The extension/HeatingCapacityFraction17F input is a more flexible alternative to HeatingCapacity17F, as it can apply to autosized systems.
                       Either input approach can be used, but not both.
                       HeatingCapacityFraction17F is defined as the heating output capacity at 17F divided by the heating output capacity at 47F.
  .. [#mshp_complock] If neither CompressorLockoutTemperature nor BackupHeatingSwitchoverTemperature provided, CompressorLockoutTemperature defaults to 40F if fossil fuel backup otherwise -20F.
  .. [#mshp_bkuptype] BackupType choices are "integrated" or "separate".
                      Heat pump backup will only operate during colder temperatures when the heat pump runs out of heating capacity or is disabled due to a switchover/lockout temperature.
                      Use "integrated" if the heat pump's distribution system and blower fan power applies to the backup heating (e.g., built-in electric strip heat or an integrated backup furnace, i.e., a dual-fuel heat pump).
                      Use "separate" if the backup system has its own distribution system (e.g., electric baseboard or a boiler).
                      Additional backup inputs are described in :ref:`hvac_hp_backup`.
  .. [#mshp_fracheat] The sum of all ``FractionHeatLoadServed`` (across all HVAC systems) must be less than or equal to 1.
  .. [#mshp_fraccool] The sum of all ``FractionCoolLoadServed`` (across all HVAC systems) must be less than or equal to 1.
  .. [#mshp_seer] AnnualCoolingEfficiency is required unless the heat pump only provides heating (i.e., FractionCoolLoadServed = 0).
                  If SEER provided, converted to SEER2 using `ANSI/RESNET/ICC 301-2025 Table 404.1.4.1 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec404.1.4.1_Tbl404.1.4.1>`_, where SEER2 = SEER * 0.95 if ducted and SEER2 = SEER if ductless.
  .. [#mshp_eer] EER2 must also be <= SEER2; EER must also be < SEER.
                 If neither EER2 nor EER provided, EER2 defaults to (0.73 * SEER2 + 1.47) for single stage, (0.63 * SEER2 + 2.34) for two stage, and (0.31 * SEER2 + 6.45) for variable speed, based on a regression analysis of `ENERGY STAR products <https://www.energystar.gov/products>`_.
                 If EER provided, converted to EER2 using `ANSI/RESNET/ICC 301-2025 Table 404.1.4.1 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec404.1.4.1_Tbl404.1.4.1>`_, where EER2 = EER * 0.95 if ducted and EER2 = EER if ductless.
  .. [#mshp_hspf] AnnualHeatingEfficiency is required unless the heat pump only provides cooling (i.e., FractionHeatLoadServed = 0).
                  If HSPF provided, converted to HSPF2 using `ANSI/RESNET/ICC 301-2025 Table 404.1.4.1 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec404.1.4.1_Tbl404.1.4.1>`_, where HSPF2 = HSPF * 0.85 if ducted and HSPF2 = HSPF * 0.90 if ductless.
  .. [#mshp_fanmotor] FanMotorType choices are "PSC" (Permanent Split Capacitor) and "BPM" (Brushless Permanent Magnet).
  .. [#mshp_htgcfm] If HeatingDesignAirflowCFM not provided, defaults to cfm/ton based on CoolingDesignAirflowCFM if provided, else 360 cfm/ton.
  .. [#mshp_clgcfm] If CoolingDesignAirflowCFM not provided, defaults to cfm/ton based on HeatingDesignAirflowCFM if provided, else 360 cfm/ton.
  .. [#mshp_airdefect] AirflowDefectRatio is defined as (InstalledAirflow - DesignAirflow) / DesignAirflow; a value of zero means no airflow defect.
                       A non-zero airflow defect can only be applied for systems attached to a distribution system.
                       See `ANSI/RESNET/ACCA 310-2025 <https://codes.iccsafe.org/content/ICC3102025P1>`_ for more information.
  .. [#mshp_chgdefect] ChargeDefectRatio is defined as (InstalledCharge - DesignCharge) / DesignCharge; a value of zero means no refrigerant charge defect.
                       A non-zero charge defect should typically only be applied for systems that are charged on site, not for systems that have pre-charged line sets.
                       See `ANSI/RESNET/ACCA 310-2025 <https://codes.iccsafe.org/content/ICC3102025P1>`_ for more information.
  .. [#mshp_crankcase] If CrankcaseHeaterPowerWatts not provided, defaults to 10 W per ton of rated cooling capacity per `RESNET HERS Addendum 82 <https://www.resnet.us/wp-content/uploads/Addendum-82-HPAC-Modeling.pdf>`_.
                       If the heat pump only provides heating (i.e., FractionCoolLoadServed = 0), the rated heating capacity is used instead.
  .. [#mshp_panheater] PanHeaterControlType choices are "continuous", "heat pump mode", or "defrost mode".
                       If "continuous", the pan heater will operate anytime the outdoor temperature is below 32F and above the minimum compressor operating temperature.
                       If "heat pump mode", the pan heater will operate anytime the outdoor temperature is below 32F and the heat pump is operating.
                       If "defrost mode", the pan heater will operate anytime the outdoor temperature is below 32F and the heat pump is operating in defrost mode.
  .. [#mshp_defrost] If not provided, defaults to true if BackupType="integrated" and there is an attached distribution system, otherwise false.
                     If true, the backup heating system is assumed to offset reduced heating capacity during defrost when its capacity is sufficient.

.. _hvac_hp_pthp:

Packaged Terminal Heat Pump
~~~~~~~~~~~~~~~~~~~~~~~~~~~

Each packaged terminal heat pump is entered as a ``/HPXML/Building/BuildingDetails/Systems/HVAC/HVACPlant/HeatPump``.

  ==================================================================  =======  ==============  =====================================  =================  ======================================  ==============================================
  Element                                                             Type     Units           Constraints                            Required           Default                                 Notes
  ==================================================================  =======  ==============  =====================================  =================  ======================================  ==============================================
  ``SystemIdentifier``                                                id                                                              Yes                                                        Unique identifier
  ``AttachedToZone``                                                  idref                    ``Zone`` (conditioned)                 See [#pthp_zone]_                                          ID of attached zone
  ``DistributionSystem``                                              idref                    ``HVACDistribution`` [#pthp_distsys]_  No                                                         ID of attached distribution system
  ``HeatPumpType``                                                    string                   packaged terminal heat pump            Yes                                                        Type of heat pump
  ``HeatPumpFuel``                                                    string                   electricity                            Yes                                                        Fuel type
  ``HeatingCapacity``                                                 double   Btu/hr          >= 0                                   No                 :ref:`autosized <hvac_sizing_control>`  Heating output capacity at 47F
  ``HeatingCapacity17F`` or ``extension/HeatingCapacityFraction17F``  double   Btu/hr or frac  >= 0, <= HeatingCapacity or < 1        No                 See [#pthp_htgcap17f]_                  Heating output capacity at 17F
  ``CoolingCapacity``                                                 double   Btu/hr          >= 0                                   No                 :ref:`autosized <hvac_sizing_control>`  Cooling output capacity at 95F
  ``CompressorLockoutTemperature``                                    double   F                                                      No                 See [#pthp_complock]_                   Minimum outdoor temperature for compressor operation
  ``BackupType``                                                      string                   See [#pthp_bkuptype]_                  No                 <none>                                  Type of backup heating
  ``FractionHeatLoadServed``                                          double   frac            >= 0, <= 1 [#pthp_fracheat]_           Yes                                                        Fraction of heating load served
  ``FractionCoolLoadServed``                                          double   frac            >= 0, <= 1 [#pthp_fraccool]_           Yes                                                        Fraction of cooling load served
  ``AnnualCoolingEfficiency[Units="CEER" or "EER"]/Value``            double   Btu/Wh          > 0                                    See [#pthp_ceer]_                                          Rated cooling efficiency
  ``AnnualHeatingEfficiency[Units="COP"]/Value``                      double   W/W             > 0                                    See [#pthp_cop]_                                           Rated heating efficiency
  ``extension/CrankcaseHeaterPowerWatts``                             double   W               >= 0                                   No                 0.0                                     Crankcase heater power
  ``extension/BackupHeatingActiveDuringDefrost``                      boolean                                                         No                 See [#pthp_defrost]_                    Whether integrated backup heat is used during defrost
  ``extension/CoolingAutosizingFactor``                               double   frac            > 0                                    No                 1.0                                     Cooling autosizing capacity multiplier
  ``extension/HeatingAutosizingFactor``                               double   frac            > 0                                    No                 1.0                                     Heating autosizing capacity multiplier
  ``extension/CoolingAutosizingLimit``                                double   Btu/hr          > 0                                    No                 <none>                                  Cooling autosizing capacity limit
  ``extension/HeatingAutosizingLimit``                                double   Btu/hr          > 0                                    No                 <none>                                  Heating autosizing capacity limit
  ==================================================================  =======  ==============  =====================================  =================  ======================================  ==============================================

  .. [#pthp_zone] AttachedToZone only required if conditioned zones are specified (see :ref:`zones_spaces`).
  .. [#pthp_distsys] DistributionSystem is only allowed to accommodate attaching a :ref:`vent_fan_cfis` mechanical ventilation system to the ductless HVAC system.
                     If DistributionSystem provided, HVACDistribution type must be :ref:`hvac_distribution_dse` with a DSE of 1.
  .. [#pthp_htgcap17f] If neither HeatingCapacity17F nor extension/HeatingCapacityFraction17F provided, heating capacity fraction at 17F defaults to 0.626.
                       The extension/HeatingCapacityFraction17F input is a more flexible alternative to HeatingCapacity17F, as it can apply to autosized systems.
                       Either input approach can be used, but not both.
                       HeatingCapacityFraction17F is defined as the heating output capacity at 17F divided by the heating output capacity at 47F.
  .. [#pthp_complock] If neither CompressorLockoutTemperature nor BackupHeatingSwitchoverTemperature provided, CompressorLockoutTemperature defaults to 40F if fossil fuel backup otherwise 0F.
  .. [#pthp_bkuptype] BackupType choices are "integrated" or "separate".
                      Heat pump backup will only operate during colder temperatures when the heat pump runs out of heating capacity or is disabled due to a switchover/lockout temperature.
                      Use "integrated" if the heat pump's distribution system and blower fan power applies to the backup heating (e.g., built-in electric strip heat or an integrated backup furnace, i.e., a dual-fuel heat pump).
                      Use "separate" if the backup system has its own distribution system (e.g., electric baseboard or a boiler).
                      Additional backup inputs are described in :ref:`hvac_hp_backup`.
  .. [#pthp_fracheat] The sum of all ``FractionHeatLoadServed`` (across all HVAC systems) must be less than or equal to 1.
  .. [#pthp_fraccool] The sum of all ``FractionCoolLoadServed`` (across all HVAC systems) must be less than or equal to 1.
  .. [#pthp_ceer] AnnualCoolingEfficiency is required unless the heat pump only provides heating (i.e., FractionCoolLoadServed = 0).
  .. [#pthp_cop] AnnualHeatingEfficiency is required unless the heat pump only provides cooling (i.e., FractionHeatLoadServed = 0).
  .. [#pthp_defrost] If not provided, defaults to true if BackupType="integrated" and there is an attached distribution system, otherwise false.
                     If true, the backup heating system is assumed to offset reduced heating capacity during defrost when its capacity is sufficient.

.. _hvac_hp_room_ac_reverse_cycle:

Room Air Conditioner w/ Reverse Cycle
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

Each room air conditioner with reverse cycle is entered as a ``/HPXML/Building/BuildingDetails/Systems/HVAC/HVACPlant/HeatPump``.

  ==================================================================  =======  ==============  =======================================  ==================  ======================================  ==============================================
  Element                                                             Type     Units           Constraints                              Required            Default                                 Notes
  ==================================================================  =======  ==============  =======================================  ==================  ======================================  ==============================================
  ``SystemIdentifier``                                                id                                                                Yes                                                         Unique identifier
  ``AttachedToZone``                                                  idref                    ``Zone`` (conditioned)                   See [#rachp_zone]_                                          ID of attached zone
  ``DistributionSystem``                                              idref                    ``HVACDistribution`` [#rachp_distsys]_   No                                                          ID of attached distribution system
  ``HeatPumpType``                                                    string                   room air conditioner with reverse cycle  Yes                                                         Type of heat pump
  ``HeatPumpFuel``                                                    string                   electricity                              Yes                                                         Fuel type
  ``HeatingCapacity``                                                 double   Btu/hr          >= 0                                     No                  :ref:`autosized <hvac_sizing_control>`  Heating output capacity at 47F
  ``HeatingCapacity17F`` or ``extension/HeatingCapacityFraction17F``  double   Btu/hr or frac  >= 0, <= HeatingCapacity or < 1          No                  See [#rachp_htgcap17f]_                 Heating output capacity at 17F
  ``CoolingCapacity``                                                 double   Btu/hr          >= 0                                     No                  :ref:`autosized <hvac_sizing_control>`  Cooling output capacity at 95F
  ``CompressorLockoutTemperature``                                    double   F                                                        No                  See [#rachp_complock]_                  Minimum outdoor temperature for compressor operation
  ``BackupType``                                                      string                   See [#rachp_bkuptype]_                   No                  <none>                                  Type of backup heating
  ``FractionHeatLoadServed``                                          double   frac            >= 0, <= 1 [#rachp_fracheat]_            Yes                                                         Fraction of heating load served
  ``FractionCoolLoadServed``                                          double   frac            >= 0, <= 1 [#rachp_fraccool]_            Yes                                                         Fraction of cooling load served
  ``AnnualCoolingEfficiency[Units="CEER" or "EER"]/Value``            double   Btu/Wh          > 0                                      See [#rachp_ceer]_                                          Rated cooling efficiency
  ``AnnualHeatingEfficiency[Units="COP"]/Value``                      double   W/W             > 0                                      See [#rachp_cop]_                                           Rated heating efficiency
  ``extension/CrankcaseHeaterPowerWatts``                             double   W               >= 0                                     No                  0.0                                     Crankcase heater power
  ``extension/BackupHeatingActiveDuringDefrost``                      boolean                                                           No                  See [#rachp_defrost]_                   Whether integrated backup heat is used during defrost
  ``extension/CoolingAutosizingFactor``                               double   frac            > 0                                      No                  1.0                                     Cooling autosizing capacity multiplier
  ``extension/HeatingAutosizingFactor``                               double   frac            > 0                                      No                  1.0                                     Heating autosizing capacity multiplier
  ``extension/CoolingAutosizingLimit``                                double   Btu/hr          > 0                                      No                  <none>                                  Cooling autosizing capacity limit
  ``extension/HeatingAutosizingLimit``                                double   Btu/hr          > 0                                      No                  <none>                                  Heating autosizing capacity limit
  ==================================================================  =======  ==============  =======================================  ==================  ======================================  ==============================================

  .. [#rachp_zone] AttachedToZone only required if conditioned zones are specified (see :ref:`zones_spaces`).
  .. [#rachp_distsys] DistributionSystem is only allowed to accommodate attaching a :ref:`vent_fan_cfis` mechanical ventilation system to the ductless HVAC system.
                      If DistributionSystem provided, HVACDistribution type must be :ref:`hvac_distribution_dse` with a DSE of 1.
  .. [#rachp_htgcap17f] If neither HeatingCapacity17F nor extension/HeatingCapacityFraction17F provided, heating capacity fraction at 17F defaults to 0.626.
                        The extension/HeatingCapacityFraction17F input is a more flexible alternative to HeatingCapacity17F, as it can apply to autosized systems.
                        Either input approach can be used, but not both.
                        HeatingCapacityFraction17F is defined as the heating output capacity at 17F divided by the heating output capacity at 47F.
  .. [#rachp_complock] If neither CompressorLockoutTemperature nor BackupHeatingSwitchoverTemperature provided, CompressorLockoutTemperature defaults to 40F if fossil fuel backup otherwise 0F.
  .. [#rachp_bkuptype] BackupType choices are "integrated" or "separate".
                       Heat pump backup will only operate during colder temperatures when the heat pump runs out of heating capacity or is disabled due to a switchover/lockout temperature.
                       Use "integrated" if the heat pump's distribution system and blower fan power applies to the backup heating (e.g., built-in electric strip heat or an integrated backup furnace, i.e., a dual-fuel heat pump).
                       Use "separate" if the backup system has its own distribution system (e.g., electric baseboard or a boiler).
                       Additional backup inputs are described in :ref:`hvac_hp_backup`.
  .. [#rachp_fracheat] The sum of all ``FractionHeatLoadServed`` (across all HVAC systems) must be less than or equal to 1.
  .. [#rachp_fraccool] The sum of all ``FractionCoolLoadServed`` (across all HVAC systems) must be less than or equal to 1.
  .. [#rachp_ceer] AnnualCoolingEfficiency is required unless the heat pump only provides heating (i.e., FractionCoolLoadServed = 0).
  .. [#rachp_cop] AnnualHeatingEfficiency is required unless the heat pump only provides cooling (i.e., FractionHeatLoadServed = 0).
  .. [#rachp_defrost] If not provided, defaults to true if BackupType="integrated" and there is an attached distribution system, otherwise false.
                      If true, the backup heating system is assumed to offset reduced heating capacity during defrost when its capacity is sufficient.

.. _hvac_hp_ground_to_air:

Ground-to-Air Heat Pump
~~~~~~~~~~~~~~~~~~~~~~~

Each ground-to-air heat pump is entered as a ``/HPXML/Building/BuildingDetails/Systems/HVAC/HVACPlant/HeatPump``.

  ==============================================  =======  ======  =====================================  ======================  ======================================  ==============================================
  Element                                         Type     Units   Constraints                            Required                Default                                 Notes
  ==============================================  =======  ======  =====================================  ======================  ======================================  ==============================================
  ``SystemIdentifier``                            id                                                      Yes                                                             Unique identifier
  ``AttachedToZone``                              idref            ``Zone`` (conditioned)                 See [#gshp_zone]_                                               ID of attached zone
  ``UnitLocation``                                string           See [#gshp_unitloc]_                   No                      See [#gshp_unitloc]_                    Location of air handler
  ``DistributionSystem``                          idref            ``HVACDistribution`` [#gshp_distsys]_  Yes                                                             ID of attached distribution system
  ``IsSharedSystem``                              boolean                                                 No                      false                                   Whether it has a shared hydronic circulation loop [#gshp_shared]_
  ``HeatPumpType``                                string           ground-to-air                          Yes                                                             Type of heat pump
  ``HeatPumpFuel``                                string           electricity                            Yes                                                             Fuel type
  ``HeatingCapacity``                             double   Btu/hr  >= 0                                   No                      :ref:`autosized <hvac_sizing_control>`  Heating output capacity
  ``CoolingCapacity``                             double   Btu/hr  >= 0                                   No                      :ref:`autosized <hvac_sizing_control>`  Cooling output capacity
  ``CompressorType``                              string           See [#gshp_comptype]_                  Yes                                                             Type of compressor
  ``BackupType``                                  string           See [#gshp_bkuptype]_                  No                      <none>                                  Type of backup heating
  ``FractionHeatLoadServed``                      double   frac    >= 0, <= 1 [#gshp_fracheat]_           Yes                                                             Fraction of heating load served
  ``FractionCoolLoadServed``                      double   frac    >= 0, <= 1 [#gshp_fraccool]_           Yes                                                             Fraction of cooling load served
  ``AnnualCoolingEfficiency[Units="EER"]/Value``  double   Btu/Wh  > 0                                    See [#gshp_eer]_                                                Rated cooling efficiency
  ``AnnualHeatingEfficiency[Units="COP"]/Value``  double   W/W     > 0                                    See [#gshp_cop]_                                                Rated heating efficiency
  ``NumberofUnitsServed``                         integer          > 0                                    See [#gshp_numunits]_                                           Number of dwelling units served
  ``AttachedToGeothermalLoop``                    idref            ``GeothermalLoop``                     No [#gshp_loop]_                                                ID of attached geothermal loop
  ``extension/PumpPowerWattsPerTon``              double   W/ton   >= 0                                   No                      See [#gshp_pumpwatts]_                  Pump power
  ``extension/SharedLoopWatts``                   double   W       >= 0                                   See [#gshp_loopwatts]_                                          Shared pump power
  ``extension/FanMotorType``                      string           See [#gshp_fanmotor]_                  No                      See [#gshp_fanmotor]_                   Blower fan model type
  ``extension/FanPowerWattsPerCFM``               double   W/cfm   >= 0                                   No                      See [#gshp_fanpower]_                   Blower fan efficiency at maximum fan speed
  ``extension/HeatingDesignAirflowCFM``           double   cfm     >= 0                                   No                      See [#gshp_htgcfm]_                     Blower fan heating design airflow rate
  ``extension/CoolingDesignAirflowCFM``           double   cfm     >= 0                                   No                      See [#gshp_clgcfm]_                     Blower fan cooling design airflow rate
  ``extension/AirflowDefectRatio``                double   frac    >= -0.9, <= 9                          No                      0.0                                     Deviation between design/installed airflow rates [#gshp_airdefect]_
  ``extension/ChargeDefectRatio``                 double   frac    >= -0.9, <= 9                          No                      0.0                                     Deviation between design/installed refrigerant charges [#gshp_chgdefect]_
  ``extension/CoolingAutosizingFactor``           double   frac    > 0                                    No                      1.0                                     Cooling autosizing capacity multiplier
  ``extension/HeatingAutosizingFactor``           double   frac    > 0                                    No                      1.0                                     Heating autosizing capacity multiplier
  ``extension/CoolingAutosizingLimit``            double   Btu/hr  > 0                                    No                      <none>                                  Cooling autosizing capacity limit
  ``extension/HeatingAutosizingLimit``            double   Btu/hr  > 0                                    No                      <none>                                  Heating autosizing capacity limit
  ==============================================  =======  ======  =====================================  ======================  ======================================  ==============================================

  .. [#gshp_zone] AttachedToZone only required if conditioned zones are specified (see :ref:`zones_spaces`).
  .. [#gshp_unitloc] UnitLocation choices are "conditioned space", "basement - unconditioned", "basement - conditioned", "attic - unvented", "attic - vented", "garage", "crawlspace - unvented", "crawlspace - vented", "other exterior", "other housing unit", "other heated space", "other multifamily buffer space", "other non-freezing space", "roof deck", "manufactured home belly", or "unconditioned space".
                     If not provided, defaults based on the distribution system:

                     \- **Air**: supply duct location with the largest area, otherwise "conditioned space"

                     \- **DSE**: "conditioned space" if ``AnnualHeatingDistributionSystemEfficiency``/``AnnualCoolingDistributionSystemEfficiency`` are 1, otherwise "unconditioned space"

  .. [#gshp_distsys] HVACDistribution type must be :ref:`hvac_distribution_air` (type: "regular velocity") or :ref:`hvac_distribution_dse`.
  .. [#gshp_shared] IsSharedSystem should be true if the SFA/MF building has multiple ground source heat pumps connected to a shared hydronic circulation loop.
                    IsSharedSystem=true is only allowed if ``ResidentialFacilityType`` is "single-family attached" or "apartment unit".
  .. [#gshp_comptype] CompressorType choices are "single stage", "two stage", or "variable speed".
  .. [#gshp_bkuptype] BackupType choices are "integrated" or "separate".
                      Heat pump backup will only operate during colder temperatures when the heat pump runs out of heating capacity or is disabled due to a switchover/lockout temperature.
                      Use "integrated" if the heat pump's distribution system and blower fan power applies to the backup heating (e.g., built-in electric strip heat or an integrated backup furnace, i.e., a dual-fuel heat pump).
                      Use "separate" if the backup system has its own distribution system (e.g., electric baseboard or a boiler).
                      Additional backup inputs are described in :ref:`hvac_hp_backup`.
  .. [#gshp_fracheat] The sum of all ``FractionHeatLoadServed`` (across all HVAC systems) must be less than or equal to 1.
  .. [#gshp_fraccool] The sum of all ``FractionCoolLoadServed`` (across all HVAC systems) must be less than or equal to 1.
  .. [#gshp_eer] AnnualCoolingEfficiency is required unless the heat pump only provides heating (i.e., FractionCoolLoadServed = 0).
  .. [#gshp_cop] AnnualHeatingEfficiency is required unless the heat pump only provides cooling (i.e., FractionHeatLoadServed = 0).
  .. [#gshp_numunits] NumberofUnitsServed only required if IsSharedSystem is true, in which case it must be > 1.
  .. [#gshp_loop] If AttachedToGeothermalLoop not provided, the ground-to-air heat pump will be automatically attached to a geothermal loop that is entirely defaulted.
  .. [#gshp_pumpwatts] If PumpPowerWattsPerTon not provided, defaults to 80 W/ton for a closed loop system.
                       Pump power is calculated using PumpPowerWattsPerTon and the cooling capacity in tons, unless the system only provides heating, in which case the heating capacity in tons is used instead.
                       Any pump power that is shared by multiple dwelling units should be included in SharedLoopWatts, *not* PumpPowerWattsPerTon, so that shared loop pump power attributed to the dwelling unit is calculated.
  .. [#gshp_loopwatts] SharedLoopWatts only required if IsSharedSystem is true.
                       Shared loop pump power attributed to the dwelling unit is calculated as SharedLoopWatts / NumberofUnitsServed.
  .. [#gshp_fanmotor] FanMotorType choices are "PSC" (Permanent Split Capacitor) and "BPM" (Brushless Permanent Magnet).
                      If not provided, defaults to "PSC" if CompressorType is "single stage", else "BPM".
  .. [#gshp_fanpower] If FanPowerWattsPerCFM not provided, defaults to 0.5 W/cfm if FanMotorType is "PSC", else 0.375 W/cfm if FanMotorType is "BPM".
  .. [#gshp_htgcfm] If HeatingDesignAirflowCFM not provided, defaults to cfm/ton based on CoolingDesignAirflowCFM if provided, else 360 cfm/ton.
  .. [#gshp_clgcfm] If CoolingDesignAirflowCFM not provided, defaults to cfm/ton based on HeatingDesignAirflowCFM if provided, else 360 cfm/ton.
  .. [#gshp_airdefect] AirflowDefectRatio is defined as (InstalledAirflow - DesignAirflow) / DesignAirflow; a value of zero means no airflow defect.
                       See `ANSI/RESNET/ACCA 310-2025 <https://codes.iccsafe.org/content/ICC3102025P1>`_ for more information.
  .. [#gshp_chgdefect] ChargeDefectRatio is defined as (InstalledCharge - DesignCharge) / DesignCharge; a value of zero means no refrigerant charge defect.
                       A non-zero charge defect should typically only be applied for systems that are charged on site, not for systems that have pre-charged line sets.
                       See `ANSI/RESNET/ACCA 310-2025 <https://codes.iccsafe.org/content/ICC3102025P1>`_ for more information.

.. _hvac_hp_water_loop:

Water-Loop-to-Air Heat Pump
~~~~~~~~~~~~~~~~~~~~~~~~~~~

Each water-loop-to-air heat pump is entered as a ``/HPXML/Building/BuildingDetails/Systems/HVAC/HVACPlant/HeatPump``.

  ==============================================  ======  ======  =====================================  ===================  ======================================  ======================================
  Element                                         Type    Units   Constraints                            Required             Default                                 Notes
  ==============================================  ======  ======  =====================================  ===================  ======================================  ======================================
  ``SystemIdentifier``                            id                                                     Yes                                                          Unique identifier
  ``AttachedToZone``                              idref           ``Zone`` (conditioned)                 See [#wlhp_zone]_                                            ID of attached zone
  ``UnitLocation``                                string          See [#wlhp_unitloc]_                   No                   See [#wlhp_unitloc]_                    Location of air handler
  ``DistributionSystem``                          idref           ``HVACDistribution`` [#wlhp_distsys]_  Yes                                                          ID of attached distribution system
  ``HeatPumpType``                                string          water-loop-to-air                      Yes                                                          Type of heat pump
  ``HeatPumpFuel``                                string          electricity                            Yes                                                          Fuel type
  ``HeatingCapacity``                             double  Btu/hr  >= 0                                   No                   :ref:`autosized <hvac_sizing_control>`  Heating output capacity
  ``CoolingCapacity``                             double  Btu/hr  >= 0                                   See [#wlhp_clgcap]_                                          Cooling output capacity
  ``BackupType``                                  string          See [#wlhp_bkuptype]_                  No                   <none>                                  Type of backup heating
  ``AnnualCoolingEfficiency[Units="EER"]/Value``  double  Btu/Wh  > 0                                    See [#wlhp_eer]_                                             Rated cooling efficiency
  ``AnnualHeatingEfficiency[Units="COP"]/Value``  double  W/W     > 0                                    See [#wlhp_cop]_                                             Rated heating efficiency
  ``extension/CoolingAutosizingFactor``           double  frac    > 0                                    No                   1.0                                     Cooling autosizing capacity multiplier
  ``extension/HeatingAutosizingFactor``           double  frac    > 0                                    No                   1.0                                     Heating autosizing capacity multiplier
  ``extension/CoolingAutosizingLimit``            double  Btu/hr  > 0                                    No                   <none>                                  Cooling autosizing capacity limit
  ``extension/HeatingAutosizingLimit``            double  Btu/hr  > 0                                    No                   <none>                                  Heating autosizing capacity limit
  ==============================================  ======  ======  =====================================  ===================  ======================================  ======================================

  .. [#wlhp_zone] AttachedToZone only required if conditioned zones are specified (see :ref:`zones_spaces`).
  .. [#wlhp_unitloc] UnitLocation choices are "conditioned space", "basement - unconditioned", "basement - conditioned", "attic - unvented", "attic - vented", "garage", "crawlspace - unvented", "crawlspace - vented", "other exterior", "other housing unit", "other heated space", "other multifamily buffer space", "other non-freezing space", "roof deck", "manufactured home belly", or "unconditioned space".
                     If not provided, defaults based on the distribution system:

                     \- **Air**: supply duct location with the largest area, otherwise "conditioned space"

                     \- **DSE**: "conditioned space" if ``AnnualHeatingDistributionSystemEfficiency``/``AnnualCoolingDistributionSystemEfficiency`` are 1, otherwise "unconditioned space"

  .. [#wlhp_distsys] HVACDistribution type must be :ref:`hvac_distribution_air` (type: "regular velocity") or :ref:`hvac_distribution_dse`.
  .. [#wlhp_clgcap] CoolingCapacity required if there is a shared chiller or cooling tower with water loop distribution.
  .. [#wlhp_bkuptype] BackupType choices are "integrated" or "separate".
                      Heat pump backup will only operate during colder temperatures when the heat pump runs out of heating capacity or is disabled due to a switchover/lockout temperature.
                      Use "integrated" if the heat pump's distribution system and blower fan power applies to the backup heating (e.g., built-in electric strip heat or an integrated backup furnace, i.e., a dual-fuel heat pump).
                      Use "separate" if the backup system has its own distribution system (e.g., electric baseboard or a boiler).
                      Additional backup inputs are described in :ref:`hvac_hp_backup`.
  .. [#wlhp_eer] AnnualCoolingEfficiency required if there is a shared chiller or cooling tower with water loop distribution.
  .. [#wlhp_cop] AnnualHeatingEfficiency required if there is a shared boiler with water loop distribution.

.. note::

  If a water loop heat pump is specified, there must be at least one shared heating system (i.e., :ref:`hvac_heating_shared_boiler`) and/or one shared cooling system (i.e., :ref:`hvac_cooling_shared_chiller` or :ref:`hvac_cooling_shared_tower`) specified with water loop distribution.

.. _hvac_hp_backup:

Backup
~~~~~~

If a backup type ("integrated" or "separate") is provided, additional information is entered in ``HeatPump``.

  =============================================================================  ======  =====  ========================  ========  ========================  ==========================================
  Element                                                                        Type    Units  Constraints               Required  Default                   Notes
  =============================================================================  ======  =====  ========================  ========  ========================  ==========================================
  ``BackupHeatingSwitchoverTemperature`` or ``CompressorLockoutTemperature``     double  F                                No        See [#hpbackup_switch]_   Minimum outdoor temperature for compressor operation
  ``BackupHeatingSwitchoverTemperature`` or ``BackupHeatingLockoutTemperature``  double  F      See [#hpbackup_lockout]_  No        See [#hpbackup_lockout]_  Maximum outdoor temperature for backup operation
  =============================================================================  ======  =====  ========================  ========  ========================  ==========================================

  .. [#hpbackup_switch] If neither BackupHeatingSwitchoverTemperature nor CompressorLockoutTemperature provided, CompressorLockoutTemperature defaults as described above for individual heat pump types.
  .. [#hpbackup_lockout] If both BackupHeatingLockoutTemperature and CompressorLockoutTemperature provided, BackupHeatingLockoutTemperature must be greater than or equal to CompressorLockoutTemperature.
                         If neither BackupHeatingSwitchoverTemperature nor BackupHeatingLockoutTemperature provided, BackupHeatingLockoutTemperature defaults to 40F for electric backup and 50F for fossil fuel backup.

  .. note::

    Provide ``BackupHeatingSwitchoverTemperature`` for a situation where there is a discrete outdoor temperature below which the heat pump stops operating and above which the backup heating system stops operating.
    Note that this control strategy has risk of the heating setpoint not being maintained (i.e., unmet hours) when the outdoor temperature is just above the switchover temperature, as the heat pump may not have sufficient capacity to meet the heating load and the backup is disabled.

    Alternatively, provide A) ``CompressorLockoutTemperature`` to specify the outdoor temperature below which the heat pump stops operating and/or B) ``BackupHeatingLockoutTemperature`` to specify the outdoor temperature above which the heat pump backup system stops operating.
    If both are provided, the compressor and backup system can both operate between the two temperatures (e.g., simultaneous operation or cycling).
    If both are provided using the same temperature, it is equivalent to using ``BackupHeatingSwitchoverTemperature``.

    For a heat pump with electric backup, ``BackupHeatingSwitchoverTemperature`` cannot be used, and ``CompressorLockoutTemperature`` and ``BackupHeatingLockoutTemperature`` (whether provided or defaulted) must differ by at least 5F; these control strategies should only be used for a heat pump with fossil fuel backup (e.g., a dual-fuel heat pump).

If a backup type of "integrated" is provided, additional information is entered in ``HeatPump``.

  ==================================================================  ======  ======  =====================  ========  =============================  ==========================================
  Element                                                             Type    Units   Constraints            Required  Default                        Notes
  ==================================================================  ======  ======  =====================  ========  =============================  ==========================================
  ``BackupSystemFuel``                                                string          See [#hpbackup_fuel]_  Yes                                      Integrated backup heating fuel type
  ``BackupAnnualHeatingEfficiency[Units="Percent" or "AFUE"]/Value``  double  frac    > 0, <= 1              Yes                                      Integrated backup heating efficiency
  ``BackupHeatingCapacity``                                           double  Btu/hr  >= 0                   No        autosized [#hpbackup_htgcap]_  Integrated backup heating output capacity
  ``extension/BackupHeatingAutosizingFactor``                         double  frac    > 0                    No        1.0                            Backup Heating autosizing capacity multiplier
  ``extension/BackupHeatingAutosizingLimit``                          double  Btu/hr  > 0                    No        <none>                         Backup Heating autosizing capacity limit
  ==================================================================  ======  ======  =====================  ========  =============================  ==========================================

  .. [#hpbackup_fuel] BackupSystemFuel choices are "electricity", "natural gas", "fuel oil", "fuel oil 1", "fuel oil 2", "fuel oil 4", "fuel oil 5/6", "diesel", "propane", "kerosene", "coal", "coke", "bituminous coal", "wood", or "wood pellets".
  .. [#hpbackup_htgcap] Heating capacity autosized per ACCA Manual J/S based on heating design load.
                        (The autosized capacity is not affected by the HeatPumpSizingMethodology selected in :ref:`hvac_sizing_control`.)

If a backup type of "separate" is provided, additional information is entered in ``HeatPump``.

  ================  =====  =====  =================  ========  =======  ====================================
  Element           Type   Units  Constraints        Required  Default  Notes
  ================  =====  =====  =================  ========  =======  ====================================
  ``BackupSystem``  idref         ``HeatingSystem``  Yes                ID of separate backup heating system
  ================  =====  =====  =================  ========  =======  ====================================

  .. note::

    Due to how the separate backup heating system is modeled in EnergyPlus, there are a few restrictions:

    - The conditioned space cannot be partially heated (i.e., the sum of all ``FractionHeatLoadServed`` must be 1).
    - There cannot be multiple backup heating systems.

HPXML HVAC Detailed Perf. Data
******************************

Some air-source HVAC system types allow detailed heating/cooling performance data to be provided using the ``CoolingDetailedPerformanceData`` and ``HeatingDetailedPerformanceData`` elements, as described above.
One source of detailed performance data is `NEEP's Cold Climate Air Source Heat Pump List <https://ashp.neep.org>`_.

.. _clg_detailed_perf_data:

Detailed Cooling Performance Data
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

For air-source HVAC systems with detailed cooling performance data, performance datapoints are entered in ``CoolingDetailedPerformanceData/PerformanceDataPoint``.

  =============================================  ======  ==============  =======================  ========  =======  ==========================================
  Element                                        Type    Units           Constraints              Required  Default  Notes
  =============================================  ======  ==============  =======================  ========  =======  ==========================================
  ``OutdoorTemperature``                         double  F               See [#clgperf_outtemp]_  Yes                Outdoor drybulb temperature
  ``Capacity`` or ``CapacityFractionOfNominal``  double  Btu/hr or frac  >= 0 [#clgperf_cap]_     Yes                Cooling capacity (or fraction) at the specified outdoor temperature
  ``CapacityDescription``                        string                  See [#clgperf_capdesc]_  Yes                Cooling capacity description
  ``Efficiency[Units="COP"]/Value``              double  W/W             > 0 [#clgperf_eff]_      Yes                Cooling efficiency at the specified outdoor temperature
  =============================================  ======  ==============  =======================  ========  =======  ==========================================

  .. [#clgperf_outtemp] OutdoorTemperature choices are 82F, 95F, and one optional user-specified temperature greater than 95F.
                        Datapoints at additional outdoor temperatures are not currently supported.
  .. [#clgperf_cap] If Capacity is used, the nominal value for the 95F datapoint must match the CoolingCapacity input (if provided).
                    If CapacityFractionOfNominal is used, the nominal value for the 95F datapoint must be 1.
  .. [#clgperf_capdesc] CapacityDescription choices are "minimum", "nominal", and "maximum".
                        See the table below for the allowed combinations of CapacityDescription and OutdoorTemperature.
  .. [#clgperf_eff] The nominal COP at 95F must be greater than 1.
                    The COP should not include power required for defrost cycling or drain pan heater operation.

Allowed combinations of CapacityDescription and OutdoorTemperature for a given datapoint are:

  ===================  ===========================  ===================  ========
  Outdoor temperature  minimum [#clgperf_minimum]_  nominal              maximum [#clgperf_maximum]_
  ===================  ===========================  ===================  ========
  >95F                 optional                     optional             optional [#clgperf_95f]_
  95F                  required                     required             required
  82F                  required                     See [#clgperf_82f]_  required
  ===================  ===========================  ===================  ========

  .. [#clgperf_minimum] Only two stage and variable speed equipment will use CapacityDescription="minimum".
  .. [#clgperf_maximum] Only variable speed equipment will use CapacityDescription="maximum".
  .. [#clgperf_95f] For variable speed equipment, minimum/maximum datapoints must both be provided or both be omitted.
  .. [#clgperf_82f] Nominal datapoint at 82F is required for single/two stage equipment and optional for variable speed equipment.

Note that when detailed cooling performance data are provided, some other inputs (like SEER) are ignored.

.. _htg_detailed_perf_data:

Detailed Heating Performance Data
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

For air-source HVAC systems with detailed heating performance data, performance datapoints are entered in ``HeatingDetailedPerformanceData/PerformanceDataPoint``.

  =============================================  ======  ==============  =======================  ========  =======  ==========================================
  Element                                        Type    Units           Constraints              Required  Default  Notes
  =============================================  ======  ==============  =======================  ========  =======  ==========================================
  ``OutdoorTemperature``                         double  F               See [#htgperf_outtemp]_  Yes                Outdoor drybulb temperature
  ``Capacity`` or ``CapacityFractionOfNominal``  double  Btu/hr or frac  >= 0 [#htgperf_cap]_     Yes                Heating capacity (or fraction) at the specified outdoor temperature
  ``CapacityDescription``                        string                  See [#htgperf_capdesc]_  Yes                Heating capacity description
  ``Efficiency[Units="COP"]/Value``              double  W/W             > 0 [#htgperf_eff]_      Yes                Heating efficiency at the specified outdoor temperature
  =============================================  ======  ==============  =======================  ========  =======  ==========================================

  .. [#htgperf_outtemp] OutdoorTemperature choices are 47F, 17F, 5F, and one optional user-specified temperature less than 5F.
                        Datapoints at additional outdoor temperatures are not currently supported.
  .. [#htgperf_cap] If Capacity is used, the nominal value for the 47F datapoint must match the HeatingCapacity input (if provided) and the nominal value for the 17F datapoint must match the HeatingCapacity17F input (if provided).
                    If CapacityFractionOfNominal is used, the nominal value for the 47F datapoint must be 1.
  .. [#htgperf_capdesc] CapacityDescription choices are "minimum", "nominal", and "maximum".
                        See the table below for the allowed combinations of CapacityDescription and OutdoorTemperature.
  .. [#htgperf_eff] The nominal COP at 47F must be greater than 1.
                    The COP should not include power required for defrost cycling or drain pan heater operation.

Allowed combinations of CapacityDescription and OutdoorTemperature for a given datapoint are:

  ===================  ===========================  ========  ========
  Outdoor temperature  minimum [#htgperf_minimum]_  nominal   maximum [#htgperf_maximum]_
  ===================  ===========================  ========  ========
  47F                  required                     required  required
  17F                  required                     required  required
  5F                   required                     optional  required
  <5F                  optional                     optional  optional [#htgperf_5f]_
  ===================  ===========================  ========  ========

  .. [#htgperf_minimum] Only two stage and variable speed equipment will use CapacityDescription="minimum".
  .. [#htgperf_maximum] Only variable speed equipment will use CapacityDescription="maximum".
  .. [#htgperf_5f] For variable speed equipment, minimum/maximum datapoints must both be provided or both be omitted.

Note that when detailed heating performance data are provided, some other inputs (like HSPF) are ignored.

.. _geothermal_loops:

HPXML Geothermal Loops
**********************

Each geothermal loop is entered as a ``/HPXML/Building/BuildingDetails/Systems/HVAC/HVACPlant/GeothermalLoop`` and must be referenced by a ``HeatPump`` (via ``AttachedToGeothermalLoop``).

  ========================================  ================  ===========  =============================  ====================  =====================  ===============================================
  Element                                   Type              Units        Constraints                    Required              Default                Notes
  ========================================  ================  ===========  =============================  ====================  =====================  ===============================================
  ``SystemIdentifier``                      id                                                            Yes                                          Unique identifier
  ``LoopConfiguration``                     string                         vertical                       Yes                                          Geothermal loop configuration
  ``LoopFlow``                              double            gal/min      > 0                            No                    See [#geo_loopflow]_   Water flow rate through the geothermal loop
  ``BoreholesOrTrenches/Count``             integer                        >= 1, <= 15 [#geo_borecount]_  No [#geo_borecount]_  See [#geo_borecount]_  Number of boreholes
  ``BoreholesOrTrenches/Length``            double            ft           >= 80, <= 500 [#geo_borelen]_  No                    See [#geo_borelen]_    Length (i.e., average depth) of each borehole
  ``BoreholesOrTrenches/Spacing``           double            ft           > 0                            No                    16.4                   Distance between boreholes
  ``BoreholesOrTrenches/Diameter``          double            in           > 0                            No                    5.0                    Borehole diameter
  ``Grout/Type`` or ``Grout/Conductivity``  string or double  Btu/hr-ft-F  See [#geo_grout]_ or > 0       No                    standard               Grout type or conductivity
  ``Pipe/Type`` or ``Pipe/Conductivity``    string or double  Btu/hr-ft-F  See [#geo_pipe]_ or > 0        No                    standard               Pipe type or conductivity
  ``Pipe/Diameter``                         double            in           See [#geo_diameter]_           No                    1.25                   Pipe diameter
  ``Pipe/ShankSpacing``                     double            in           > 0                            No                    See [#geo_shank]_      Center-to-center distance between two branches of a vertical U-tube
  ``extension/BorefieldConfiguration``      string                         See [#geo_config]_             No                    Rectangle              Configuration of boreholes
  ========================================  ================  ===========  =============================  ====================  =====================  ===============================================

  .. [#geo_loopflow] If LoopFlow not provided, it is autosized as 3 gal/min per ton of the maximum of the ground source heat pump's heating/cooling capacity (rounded down to a whole number of tons), with a minimum of 3 gal/min.
  .. [#geo_borecount] BoreholesOrTrenches/Count must be one of the following based on the borefield configuration:

                      \- **Rectangle**: 1-15

                      \- **Open Rectangle**: 8, 10, 12, 14

                      \- **C**: 7, 9, 11, 13-15

                      \- **L**: 4-15

                      \- **U**: 7, 9-15

                      \- **Lopsided U**: 6-15

                      BoreholesOrTrenches/Count only required if extension/BorefieldConfiguration is provided and not **Rectangle**.
                      If not provided, it is calculated as the required total length of the ground heat exchanger (calculated during sizing) divided by BoreholesOrTrenches/Length if BoreholesOrTrenches/Length is provided, otherwise assumes 1 borehole for every ton of ground source heat pump cooling capacity.
                      The maximum number of boreholes is 15.

  .. [#geo_borelen] The minimum depth in the g-function library is 80 ft.
                    The maximum realistic depth to be used in residential applications is 500 ft.
                    If not provided, it is calculated as the required total length of the ground heat exchanger (calculated during sizing) divided by the total number of boreholes.
  .. [#geo_grout] Grout/Type choices are "standard" or "thermally enhanced".
                  If Grout/Conductivity not provided, defaults based on Grout/Type:

                  \- **standard**: 0.75 Btu/hr-ft-F

                  \- **thermally enhanced**: 1.2 Btu/hr-ft-F

  .. [#geo_pipe] Pipe/Type choices are "standard" or "thermally enhanced".
                 If Pipe/Conductivity not provided, defaults based on Pipe/Type:

                 \- **standard**: 0.23 Btu/hr-ft-F

                 \- **thermally enhanced**: 0.40 Btu/hr-ft-F

  .. [#geo_diameter] Pipe diameter must be either 0.75, 1.0, or 1.25.
  .. [#geo_shank] ShankSpacing defaults to sum of U-tube spacing (assumed to be 0.9661 in) and pipe outer diameter, where pipe outer diameter is assumed to be:

                  \- **0.75 in pipe**: 1.050 in

                  \- **1.0 in pipe**: 1.315 in

                  \- **1.25 in pipe**: 1.660 in

  .. [#geo_config] extension/BorefieldConfiguration choices are "Rectangle", "Open Rectangle", "C", "L", "U", or "Lopsided U".

.. note::

  For a given combination of ``extension/BorefieldConfiguration``, ``BoreholesOrTrenches/Count``, ``BoreholesOrTrenches/Spacing``, ``BoreholesOrTrenches/Length``, and ``BoreholesOrTrenches/Diameter`` g-function values are determined using the `G-Function Library <https://gdr.openei.org/submissions/1325>`_ (from the Geothermal Data Repository).

.. _hvac_control:

HPXML HVAC Control
******************

If any HVAC systems are specified, a single thermostat is entered as a ``/HPXML/Building/BuildingDetails/Systems/HVAC/HVACControl``.

  =======================================================  =======  =====  ===========  ========  =========================  =======================================================
  Element                                                  Type     Units  Constraints  Required  Default                    Notes
  =======================================================  =======  =====  ===========  ========  =========================  =======================================================
  ``SystemIdentifier``                                     id                           Yes                                  Unique identifier
  ``HeatingSeason``                                        element                      No        See [#hvacctl_htgseason]_  Heating season
  ``CoolingSeason``                                        element                      No        See [#hvacctl_clgseason]_  Cooling season
  ``extension/CeilingFanSetpointTempCoolingSeasonOffset``  double   F      >= 0         No        0                          Cooling setpoint temperature offset [#hvacctl_ceilfan]_
  =======================================================  =======  =====  ===========  ========  =========================  =======================================================

  .. [#hvacctl_htgseason] If HeatingSeason not provided, defaults to year-round.
  .. [#hvacctl_clgseason] If CoolingSeason not provided, defaults to year-round.
  .. [#hvacctl_ceilfan] CeilingFanSetpointTempCoolingSeasonOffset should only be used if there are sufficient ceiling fans present to warrant a reduced cooling setpoint.
                        The offset is only applied during hours when the ceiling fan is operating.

HPXML HVAC Seasons
~~~~~~~~~~~~~~~~~~

If a heating and/or cooling season is defined, additional information is entered in ``HVACControl/HeatingSeason`` and/or ``HVACControl/CoolingSeason``.
If not provided, OpenStudio-HPXML defaults to year-round availability of heating and cooling.

  ===================  =======  =====  ===========  ========  =======  ===========
  Element              Type     Units  Constraints  Required  Default  Notes
  ===================  =======  =====  ===========  ========  =======  ===========
  ``BeginMonth``       integer         >= 1, <= 12  Yes                Begin month
  ``BeginDayOfMonth``  integer         >= 1, <= 31  Yes                Begin day
  ``EndMonth``         integer         >= 1, <= 12  Yes                End month
  ``EndDayOfMonth``    integer         >= 1, <= 31  Yes                End day
  ===================  =======  =====  ===========  ========  =======  ===========

HPXML HVAC Setpoints
~~~~~~~~~~~~~~~~~~~~

Thermostat setpoints are additionally entered using either simple inputs, hourly inputs, or :ref:`schedules_detailed`.

**Simple Inputs**

To define simple thermostat setpoints, additional information is entered in ``HVACControl``.

  =============================  ======  =====  ===========  ======================  =======  ============================
  Element                        Type    Units  Constraints  Required                Default  Notes
  =============================  ======  =====  ===========  ======================  =======  ============================
  ``SetpointTempHeatingSeason``  double  F                   No [#setpt_htgseason]_  68       Heating setpoint temperature
  ``SetpointTempCoolingSeason``  double  F                   No [#setpt_clgseason]_  78       Cooling setpoint temperature
  =============================  ======  =====  ===========  ======================  =======  ============================

  .. [#setpt_htgseason] SetpointTempHeatingSeason only used if there is heating equipment.
  .. [#setpt_clgseason] SetpointTempCoolingSeason only used if there is cooling equipment.

If there is a heating temperature setback, additional information is entered in ``HVACControl``.

  =====================================  =======  ========  ===========  ========  =========  =========================================
  Element                                Type     Units     Constraints  Required  Default    Notes
  =====================================  =======  ========  ===========  ========  =========  =========================================
  ``SetbackTempHeatingSeason``           double   F                      Yes                  Heating setback temperature
  ``TotalSetbackHoursperWeekHeating``    integer  hrs/week  >= 0         Yes                  Hours/week of heating temperature setback [#setpt_setback]_
  ``extension/SetbackStartHourHeating``  integer            >= 0, <= 23  No        23 (11pm)  Daily setback start hour
  =====================================  =======  ========  ===========  ========  =========  =========================================

  .. [#setpt_setback] TotalSetbackHoursperWeekHeating is converted to hrs/day and modeled as a temperature setback every day starting at SetbackStartHourHeating.

If there is a cooling temperature setup, additional information is entered in ``HVACControl``.

  ===================================  =======  ========  ===========  ========  =======  =========================================
  Element                              Type     Units     Constraints  Required  Default  Notes
  ===================================  =======  ========  ===========  ========  =======  =========================================
  ``SetupTempCoolingSeason``           double   F                      Yes                Cooling setup temperature
  ``TotalSetupHoursperWeekCooling``    integer  hrs/week  >= 0         Yes                Hours/week of cooling temperature setup [#setpt_setup]_
  ``extension/SetupStartHourCooling``  integer            >= 0, <= 23  No        9 (9am)  Daily setup start hour
  ===================================  =======  ========  ===========  ========  =======  =========================================

  .. [#setpt_setup] TotalSetupHoursperWeekCooling is converted to hrs/day and modeled as a temperature setup every day starting at SetupStartHourCooling.

**Hourly Inputs**

To define hourly thermostat setpoints, additional information is entered in ``HVACControl``.

  ===============================================  =====  =====  ===========  =====================  =======  ============================================
  Element                                          Type   Units  Constraints  Required               Default  Notes
  ===============================================  =====  =====  ===========  =====================  =======  ============================================
  ``extension/WeekdaySetpointTempsHeatingSeason``  array  F                   No [#setpt_htgwkday]_           24 comma-separated weekday heating setpoints, starting with 12-1 AM
  ``extension/WeekendSetpointTempsHeatingSeason``  array  F                   No                              24 comma-separated weekend heating setpoints, starting with 12-1 AM
  ``extension/WeekdaySetpointTempsCoolingSeason``  array  F                   No [#setpt_clgwkday]_           24 comma-separated weekday cooling setpoints, starting with 12-1 AM
  ``extension/WeekendSetpointTempsCoolingSeason``  array  F                   No                              24 comma-separated weekend cooling setpoints, starting with 12-1 AM
  ===============================================  =====  =====  ===========  =====================  =======  ============================================

  .. [#setpt_htgwkday] If either WeekdaySetpointTempsHeatingSeason or WeekendSetpointTempsHeatingSeason is provided, both must be provided.
                       WeekdaySetpointTempsHeatingSeason and WeekendSetpointTempsHeatingSeason only used if there is heating equipment.
  .. [#setpt_clgwkday] If either WeekdaySetpointTempsCoolingSeason or WeekendSetpointTempsCoolingSeason is provided, both must be provided.
                       WeekdaySetpointTempsCoolingSeason and WeekendSetpointTempsCoolingSeason only used if there is cooling equipment.

HPXML HVAC Distribution
***********************

The following distribution system types can be modeled:

- :ref:`hvac_distribution_air`
- :ref:`hvac_distribution_hydronic`
- :ref:`hvac_distribution_dse`

.. note::

  There can be at most one heating system and one cooling system attached to a distribution system.
  See :ref:`hvac_heating`, :ref:`hvac_cooling`, and :ref:`hvac_heatpump` for information on which distribution system type is allowed for which HVAC system.
  Also note that some HVAC systems (e.g., room air conditioners) are not allowed to be attached to a distribution system.

.. _hvac_distribution_air:

Air Distribution
~~~~~~~~~~~~~~~~

Each air distribution system is entered as a ``/HPXML/Building/BuildingDetails/Systems/HVAC/HVACDistribution``.

  =======================================================================================  =======  ======  ====================  =========================  =========================  ==========================
  Element                                                                                  Type     Units   Constraints           Required                   Default                    Notes
  =======================================================================================  =======  ======  ====================  =========================  =========================  ==========================
  ``SystemIdentifier``                                                                     id                                     Yes                                                   Unique identifier
  ``DistributionSystemType/AirDistribution``                                               element                                Yes                                                   Type of distribution system
  ``DistributionSystemType/AirDistribution/AirDistributionType``                           string           See [#airdist_type]_  Yes                                                   Type of air distribution
  ``DistributionSystemType/AirDistribution/DuctLeakageMeasurement[DuctType="supply"]``     element                                See [#airdist_supleak]_                               Supply duct leakage value
  ``DistributionSystemType/AirDistribution/DuctLeakageMeasurement[DuctType="return"]``     element                                See [#airdist_retleak]_                               Return duct leakage value
  ``DistributionSystemType/AirDistribution/Ducts``                                         element                                No                                                    Supply/return ducts; multiple are allowed [#airdist_ducts]_
  ``DistributionSystemType/AirDistribution/NumberofReturnRegisters``                       integer          >= 0                  No                         See [#airdist_numreturn]_  Number of return registers
  ``DistributionSystemType/AirDistribution/extension/ManualJInputs/BlowerFanHeatBtuh``     double   Btu/hr  >= 0                  No                         0                          Blower fan heat for ACCA Manual J design loads [#airdist_blowerfan]_
  ``DistributionSystemType/AirDistribution/extension/ManualJInputs/DefaultTableDuctLoad``  element                                No                         <none>                     Duct Factor Table inputs for ACCA Manual J design loads; multiple are allowed [#airdist_tableload]_
  ``ConditionedFloorAreaServed``                                                           double   ft2     > 0                   See [#airdist_cfaserved]_                             Conditioned floor area served
  =======================================================================================  =======  ======  ====================  =========================  =========================  ==========================

  .. [#airdist_type] AirDistributionType choices are "regular velocity", "gravity", or "fan coil" and are further restricted based on attached HVAC system type (e.g., only "regular velocity" or "gravity" for a furnace, only "fan coil" for a shared boiler, etc.).
  .. [#airdist_supleak] Supply duct leakage required if AirDistributionType is "regular velocity" or "gravity" and optional if AirDistributionType is "fan coil".
  .. [#airdist_retleak] Return duct leakage required if AirDistributionType is "regular velocity" or "gravity" and optional if AirDistributionType is "fan coil".
  .. [#airdist_ducts] Provide a Ducts element for each supply duct and each return duct.
  .. [#airdist_numreturn] If NumberofReturnRegisters not provided and return ducts are present, defaults to one return register per conditioned floor per `ASHRAE Standard 152 <https://www.energy.gov/eere/buildings/downloads/ashrae-standard-152-spreadsheet>`_, rounded up to the nearest integer if needed.
  .. [#airdist_blowerfan] BlowerFanHeatBtuh should only be provided when calculating design loads for HVAC equipment whose performance data has not been adjusted for blower heat.
                          When provided, it can be calculated according to Manual J Section 25 or the default of 1707 Btu/hr (500 W) can be used.
  .. [#airdist_tableload] If one or more DefaultTableDuctLoad are provided, additional inputs are required as described below and are used with the ACCA Manual J Default Duct Factor Tables to calculate duct design loads.
                          If not provided, duct design loads are calculated using distribution system efficiency (DSE) calculations from `ASHRAE Standard 152 <https://www.energy.gov/eere/buildings/downloads/ashrae-standard-152-spreadsheet>`_.
  .. [#airdist_cfaserved] ConditionedFloorAreaServed required only when duct surface area is defaulted (i.e., ``AirDistribution/Ducts`` are present without ``DuctSurfaceArea`` child elements).

Additional information is entered in each ``DuctLeakageMeasurement``.

  ================================  ======  =====  ==========================  ========  =======  =========================================================
  Element                           Type    Units  Constraints                 Required  Default  Notes
  ================================  ======  =====  ==========================  ========  =======  =========================================================
  ``DuctLeakage/Units``             string         See [#airdist_units]_       Yes                Duct leakage units
  ``DuctLeakage/Value``             double         >= 0 [#airdist_leakvalue]_  Yes                Duct leakage value
  ``DuctLeakage/TotalOrToOutside``  string         to outside                  Yes                Type of duct leakage (outside conditioned space vs total)
  ================================  ======  =====  ==========================  ========  =======  =========================================================

  .. [#airdist_units] Units choices are "CFM25", "CFM50", or "Percent".
  .. [#airdist_leakvalue] Value also must be < 1 if Units is Percent.
                          If the HVAC system has no return ducts (e.g., a ducted evaporative cooler), use zero for the Value.

Additional information is entered in each ``Ducts``.

  ==========================================================  ================  ============  =======================================  ========================  =========================  =======================================
  Element                                                     Type              Units         Constraints                              Required                  Default                    Notes
  ==========================================================  ================  ============  =======================================  ========================  =========================  =======================================
  ``SystemIdentifier``                                        id                                                                       Yes                                                  Unique identifier
  ``DuctType``                                                string                          See [#airdist_ducttype]_                 Yes                                                  Supply or return ducts
  ``DuctInsulationRValue`` and/or ``DuctEffectiveRValue``     double            F-ft2-hr/Btu  >= 0 or > 0                              Yes                                                  Duct R-value [#airdist_ductrval]_
  ``DuctBuriedInsulationLevel``                               string                          See [#airdist_buried]_                   No                        not buried                 Duct buried insulation level
  ``DuctLocation``                                            string                          See [#airdist_ductloc]_                  No                        See [#airdist_ductloc]_    Duct location
  ``FractionDuctArea`` and/or ``DuctSurfaceArea``             double            frac or ft2   0-1 [#airdist_ductarea]_ or > 0          See [#airdist_ductarea]_  See [#airdist_ductarea]_   Duct fraction/surface area in location
  ``DuctShape`` and/or ``extension/DuctFractionRectangular``  string or double  n/a or frac   See [#airdist_ductshape]_ or >= 0, <= 1  No                        See [#airdist_ductshape]_  Duct shape (e.g., round vs rectangular)
  ``extension/DuctSurfaceAreaMultiplier``                     double                          >= 0                                     No                        1.0                        Duct surface area multiplier
  ==========================================================  ================  ============  =======================================  ========================  =========================  =======================================

  .. [#airdist_ducttype] DuctType choices are "supply" or "return".
  .. [#airdist_ductrval] It is recommended to provide DuctInsulationRValue and not DuctEffectiveRValue.
                         DuctInsulationRValue represents the nominal insulation R-value and should not include interior/exterior air films (i.e., use 0 for an uninsulated duct).
                         For ducts buried in insulation (i.e., DuctBuriedInsulationLevel is any value but "not buried"), DuctInsulationRValue should only represent any surrounding insulation duct wrap and not the entire attic insulation R-value.
                         DuctEffectiveRValue is used in the actual duct heat transfer calculation, and should include all effects (i.e., interior/exterior air films, adjustments for presence of round ducts, and adjustments when buried in loose-fill attic insulation).
                         When DuctEffectiveRValue is not provided, it is calculated from DuctInsulationRValue, DuctFractionRectangular, and DuctBuriedInsulationLevel based on `ANSI/RESNET/ICC 301-2025 Section 402.2.5 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2.5>`_ assuming round supply ducts are 6-in on average and round return ducts are 14-in on average.
  .. [#airdist_buried] DuctBuriedInsulationLevel choices are "not buried", "partially buried", "fully buried", or "deeply buried".
                       Describes whether the ducts are buried in, e.g., attic loose-fill insulation.
                       Partially buried ducts have insulation that does not cover the top of the ducts.
                       Fully buried ducts have insulation that just covers the top of the ducts.
                       Deeply buried ducts have insulation that continues above the top of the ducts.
                       See the `Building America Solution Center <https://basc.pnnl.gov/resource-guides/ducts-buried-attic-insulation>`_ for more information.
  .. [#airdist_ductloc] DuctLocation choices are "conditioned space", "basement - conditioned", "basement - unconditioned", "crawlspace - unvented", "crawlspace - vented", "attic - unvented", "attic - vented", "garage", "outside", "exterior wall", "under slab", "roof deck", "other housing unit", "other heated space", "other multifamily buffer space", "other non-freezing space", or "manufactured home belly".
                        See :ref:`hpxml_locations` for descriptions.
                        If not provided, defaults to the first present space type: "basement - conditioned", "basement - unconditioned", "crawlspace - vented", "crawlspace - unvented", "attic - vented", "attic - unvented", "garage", or "conditioned space".
                        If NumberofConditionedFloorsAboveGrade > 1, secondary ducts will be located in "conditioned space".
                        DuctLocation must be provided for all ducts of the distribution system or none.
  .. [#airdist_ductarea] The sum of all ``FractionDuctArea`` must equal 1, for both the supply side and the return side.
                         FractionDuctArea or DuctSurfaceArea are required if DuctLocation is provided.
                         If both are provided, DuctSurfaceArea will be used in the model.
                         DuctSurfaceArea must be provided for all ducts of the distribution system or none.
                         If neither DuctSurfaceArea nor FractionDuctArea provided, duct surface areas will be calculated based on `ASHRAE Standard 152 <https://www.energy.gov/eere/buildings/downloads/ashrae-standard-152-spreadsheet>`_:

                         \- **Primary supply duct area**: 0.27 * F_primary * ConditionedFloorAreaServed

                         \- **Secondary supply duct area**: 0.27 * (1 - F_primary) * ConditionedFloorAreaServed

                         \- **Primary return duct area**: b_r * F_primary * ConditionedFloorAreaServed

                         \- **Secondary return duct area**: b_r * (1 - F_primary) * ConditionedFloorAreaServed

                         where F_primary is 1.0 if NumberofConditionedFloorsAboveGrade <= 1 else 0.75, and b_r is 0.05 * NumberofReturnRegisters (with a maximum value of 0.25).

                         If FractionDuctArea is provided, each duct surface area will be FractionDuctArea times total duct area, which is calculated using the sum of primary and secondary duct areas from the equations above.

  .. [#airdist_ductshape] DuctShape choices are "rectangular", "round", "oval", or "other".
                          If extension/DuctFractionRectangular not provided, defaults to 1.0 if DuctShape is "rectangular" and 0.0 if DuctShape is "round" or "oval".
                          If DuctShape is "other" or not provided, DuctFractionRectangular defaults to 0.25 for supply ducts and 1.0 for return ducts.

If using Manual J default duct factor tables, additional information is entered in each ``DistributionSystemType/AirDistribution/extension/ManualJInputs/DefaultTableDuctLoad``.

  ================================  ======  ============  =========================  ========  =======  =========================================================
  Element                           Type    Units         Constraints                Required  Default  Notes
  ================================  ======  ============  =========================  ========  =======  =========================================================
  ``TableNumber``                   string                See [#airdist_tablenum]_   Yes                Manual J Default Duct Factor Table number
  ``LookupFloorArea``               double  ft2           > 0                        Yes                Lookup floor area value for the Manual J table [#airdist_lookupcfa]_
  ``LeakageLevel``                  string                See [#airdist_leaklevel]_  Yes                Leakage tightness value for the Manual J table
  ``InsulationRValue``              double  F-ft2-hr/Btu  >= 2                       Yes                Insulation R-value for the Manual J table
  ``SupplySurfaceArea`` or ``DSF``  double  ft2 or frac   >= 0                       No        DSF=1    Surface area or estimated fraction of supply ducts in unconditioned space [#airdist_supsurf]_
  ``ReturnSurfaceArea`` or ``DSF``  double  ft2 or frac   >= 0                       No        DSF=1    Surface area or estimated fraction of return ducts in unconditioned space [#airdist_retsurf]_
  ================================  ======  ============  =========================  ========  =======  =========================================================

  .. [#airdist_tablenum] TableNumber choices are "7A-R", "7A-T", "7B-R", "7B-T", "7A-AE", "7B-AE", "7C-AE", "7C-R", "7C-T", "7D-R", "7D-T", "7E-R", "7E-T", "7F-R", "7F-T", "7G-R", "7G-T", "7H", "7I", "7D-AE", "7J-1", "7J-2", "7K", "7L", "7M", "7N", "7O-1", "7O-2", "7O-3", "7O-4", "7P-1", "7P-2", "7P-3", or "7P-4".
  .. [#airdist_lookupcfa] The floor area lookup value should follow the Case 1, Case 2, Case 3, or Case 4 rules per ACCA Manual J Section 23-6.
  .. [#airdist_leaklevel] LeakageLevel choices are "default not sealed", "partially sealed", "default sealed", "notably sealed", or "extremely sealed".
  .. [#airdist_supsurf] If SupplySurfaceArea is provided, ReturnSurfaceArea must also be provided (and vice versa).
                        For Tables 7K and 7L, SupplySurfaceArea, ReturnSurfaceArea, and DSF are ignored; the duct loads are instead adjusted based on NumberofConditionedFloorsAboveGrade.
  .. [#airdist_retsurf] If ReturnSurfaceArea is provided, SupplySurfaceArea must also be provided (and vice versa).
                        For Tables 7K and 7L, SupplySurfaceArea, ReturnSurfaceArea, and DSF are ignored.

.. _hvac_distribution_hydronic:

Hydronic Distribution
~~~~~~~~~~~~~~~~~~~~~

Each hydronic distribution system is entered as a ``/HPXML/Building/BuildingDetails/Systems/HVAC/HVACDistribution``.

  ==========================================================================================  =======  ======  =====================  ========  =======  ====================================
  Element                                                                                     Type     Units   Constraints            Required  Default  Notes
  ==========================================================================================  =======  ======  =====================  ========  =======  ====================================
  ``SystemIdentifier``                                                                        id                                      Yes                Unique identifier
  ``DistributionSystemType/HydronicDistribution``                                             element                                 Yes                Type of distribution system
  ``DistributionSystemType/HydronicDistribution/HydronicDistributionType``                    string           See [#hydronic_type]_  Yes                Type of hydronic distribution system
  ``DistributionSystemType/HydronicDistribution/extension/ManualJInputs/HotWaterPipingBtuh``  double   Btu/hr  >= 0                   No        0        Piping load for ACCA Manual J design loads [#hydronic_piping]_
  ==========================================================================================  =======  ======  =====================  ========  =======  ====================================

  .. [#hydronic_type] HydronicDistributionType choices are "radiator", "baseboard", "radiant floor", "radiant ceiling", or "water loop".
  .. [#hydronic_piping] HotWaterPipingBtuh should only be provided when hydronic distribution pipes run through unconditioned spaces.
                        When provided, it can be calculated according to Manual J Section 26.

.. _hvac_distribution_dse:

Distribution System Efficiency (DSE)
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

.. warning::

  A simplified DSE model is provided for flexibility, but it is **strongly** recommended to use one of the other detailed distribution system types for better accuracy.
  The DSE input is simply applied to heating/cooling energy use for every hour of the year.

Each distribution system using DSE is entered as a ``/HPXML/Building/BuildingDetails/Systems/HVAC/HVACDistribution``.

  =============================================  ======  =====  ===========  ========  =======  ===================================================
  Element                                        Type    Units  Constraints  Required  Default  Notes
  =============================================  ======  =====  ===========  ========  =======  ===================================================
  ``SystemIdentifier``                           id                          Yes                Unique identifier
  ``DistributionSystemType/Other``               string         DSE          Yes                Type of distribution system
  ``AnnualHeatingDistributionSystemEfficiency``  double  frac   > 0, <= 1    Yes                Seasonal distribution system efficiency for heating
  ``AnnualCoolingDistributionSystemEfficiency``  double  frac   > 0, <= 1    Yes                Seasonal distribution system efficiency for cooling
  =============================================  ======  =====  ===========  ========  =======  ===================================================

  DSE values can be calculated using, e.g., `ASHRAE Standard 152 <https://www.energy.gov/eere/buildings/downloads/ashrae-standard-152-spreadsheet>`_.

HPXML Mechanical Ventilation Fans
*********************************

The following mechanical ventilation fan types that provide ventilation to the whole dwelling unit can be modeled:

- :ref:`vent_fan_exhaust_only`
- :ref:`vent_fan_supply_only`
- :ref:`vent_fan_balanced`
- :ref:`vent_fan_hrv`
- :ref:`vent_fan_erv`
- :ref:`vent_fan_cfis`

.. _vent_fan_exhaust_only:

Exhaust Only
~~~~~~~~~~~~

Each exhaust only fan is entered as a ``/HPXML/Building/BuildingDetails/Systems/MechanicalVentilation/VentilationFans/VentilationFan``.

  =============================================================================================  =======  =======  ============  =====================  ========================  =========================================
  Element                                                                                        Type     Units    Constraints   Required               Default                   Notes
  =============================================================================================  =======  =======  ============  =====================  ========================  =========================================
  ``SystemIdentifier``                                                                           id                              Yes                                              Unique identifier
  ``IsSharedSystem``                                                                             boolean                         No                     false                     Whether it serves multiple dwelling units [#exhaust_shared]_
  ``FanType``                                                                                    string            exhaust only  Yes                                              Type of ventilation system
  ``RatedFlowRate`` or ``TestedFlowRate`` or ``CalculatedFlowRate`` or ``DeliveredVentilation``  double   cfm      >= 0          No                     See [#exhaust_flowrate]_  Flow rate
  ``HoursInOperation``                                                                           double   hrs/day  >= 0, <= 24   See [#exhaust_hours]_  24                        Hours per day of operation
  ``UsedForWholeBuildingVentilation``                                                            boolean           true          Yes                                              Ventilation fan use case [#exhaust_wholebldg]_
  ``FanPower``                                                                                   double   W        >= 0          No                     See [#exhaust_fanpower]_  Fan power
  =============================================================================================  =======  =======  ============  =====================  ========================  =========================================

  .. [#exhaust_shared] Additional inputs for shared systems are described in :ref:`vent_fan_shared`.
  .. [#exhaust_flowrate] If flow rate not provided, defaults based on `ANSI/RESNET/ICC 301-2025 Table 402.2(1) note dd <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2_Tbl402.2_1a_b1>`_.
                         OpenStudio-HPXML does not currently support defaulting flow rates for multiple mechanical ventilation fans, nor for shared systems (i.e., a flow rate is required if IsSharedSystem is true).
                         If multiple flow rate elements are provided, the first one found in the order TestedFlowRate, DeliveredVentilation, CalculatedFlowRate, RatedFlowRate is used.
  .. [#exhaust_hours] HoursInOperation is optional unless the VentilationFan refers to the supplemental fan of a :ref:`vent_fan_cfis` system, in which case it is not allowed because the runtime is automatically calculated for each hour to maintain the hourly target ventilation rate.
  .. [#exhaust_wholebldg] All other UsedFor... elements (i.e., ``UsedForLocalVentilation``, ``UsedForSeasonalCoolingLoadReduction``, ``UsedForGarageVentilation``) must be omitted or false.
  .. [#exhaust_fanpower] If FanPower not provided, defaults to 0.35 W/cfm based on `ANSI/RESNET/ICC 301-2025 Table 402.2(1a) <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2_Tbl402.2_1a>`_.
                         If IsSharedSystem is true, defaults instead to 1.0 W/cfm based on ANSI/RESNET/ICC 301-2025 Table 402.2(1) note m.

.. _vent_fan_supply_only:

Supply Only
~~~~~~~~~~~

Each supply only fan is entered as a ``/HPXML/Building/BuildingDetails/Systems/MechanicalVentilation/VentilationFans/VentilationFan``.

  =============================================================================================  =======  =======  ===========  ====================  =======================  =========================================
  Element                                                                                        Type     Units    Constraints  Required              Default                  Notes
  =============================================================================================  =======  =======  ===========  ====================  =======================  =========================================
  ``SystemIdentifier``                                                                           id                             Yes                                            Unique identifier
  ``IsSharedSystem``                                                                             boolean                        No                    false                    Whether it serves multiple dwelling units [#supply_shared]_
  ``FanType``                                                                                    string            supply only  Yes                                            Type of ventilation system
  ``RatedFlowRate`` or ``TestedFlowRate`` or ``CalculatedFlowRate`` or ``DeliveredVentilation``  double   cfm      >= 0         No                    See [#supply_flowrate]_  Flow rate
  ``HoursInOperation``                                                                           double   hrs/day  >= 0, <= 24  See [#supply_hours]_  24                       Hours per day of operation
  ``UsedForWholeBuildingVentilation``                                                            boolean           true         Yes                                            Ventilation fan use case [#supply_wholebldg]_
  ``FanPower``                                                                                   double   W        >= 0         No                    See [#supply_fanpower]_  Fan power
  =============================================================================================  =======  =======  ===========  ====================  =======================  =========================================

  .. [#supply_shared] Additional inputs for shared systems are described in :ref:`vent_fan_shared`.
  .. [#supply_flowrate] If flow rate not provided, defaults based on `ANSI/RESNET/ICC 301-2025 Table 402.2(1) note dd <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2_Tbl402.2_1a_b1>`_.
                        OpenStudio-HPXML does not currently support defaulting flow rates for multiple mechanical ventilation fans, nor for shared systems (i.e., a flow rate is required if IsSharedSystem is true).
                        If multiple flow rate elements are provided, the first one found in the order TestedFlowRate, DeliveredVentilation, CalculatedFlowRate, RatedFlowRate is used.
  .. [#supply_hours] HoursInOperation is optional unless the VentilationFan refers to the supplemental fan of a :ref:`vent_fan_cfis` system, in which case it is not allowed because the runtime is automatically calculated for each hour to maintain the hourly target ventilation rate.
  .. [#supply_wholebldg] All other UsedFor... elements (i.e., ``UsedForLocalVentilation``, ``UsedForSeasonalCoolingLoadReduction``, ``UsedForGarageVentilation``) must be omitted or false.
  .. [#supply_fanpower] If FanPower not provided, defaults to 0.35 W/cfm based on `ANSI/RESNET/ICC 301-2025 Table 402.2(1a) <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2_Tbl402.2_1a>`_.
                        If IsSharedSystem is true, defaults instead to 1.0 W/cfm based on ANSI/RESNET/ICC 301-2025 Table 402.2(1) note m.

.. _vent_fan_balanced:

Balanced
~~~~~~~~

Each balanced (supply and exhaust) fan is entered as a ``/HPXML/Building/BuildingDetails/Systems/MechanicalVentilation/VentilationFans/VentilationFan``.

  =============================================================================================  =======  =======  ===========  ========  =========================  =========================================
  Element                                                                                        Type     Units    Constraints  Required  Default                    Notes
  =============================================================================================  =======  =======  ===========  ========  =========================  =========================================
  ``SystemIdentifier``                                                                           id                             Yes                                  Unique identifier
  ``IsSharedSystem``                                                                             boolean                        No        false                      Whether it serves multiple dwelling units [#balanced_shared]_
  ``FanType``                                                                                    string            balanced     Yes                                  Type of ventilation system
  ``RatedFlowRate`` or ``TestedFlowRate`` or ``CalculatedFlowRate`` or ``DeliveredVentilation``  double   cfm      >= 0         No        See [#balanced_flowrate]_  Flow rate
  ``HoursInOperation``                                                                           double   hrs/day  >= 0, <= 24  No        24                         Hours per day of operation
  ``UsedForWholeBuildingVentilation``                                                            boolean           true         Yes                                  Ventilation fan use case [#balanced_wholebldg]_
  ``FanPower``                                                                                   double   W        >= 0         No        See [#balanced_fanpower]_  Fan power
  =============================================================================================  =======  =======  ===========  ========  =========================  =========================================

  .. [#balanced_shared] Additional inputs for shared systems are described in :ref:`vent_fan_shared`.
  .. [#balanced_flowrate] If flow rate not provided, defaults based on `ANSI/RESNET/ICC 301-2025 Table 402.2(1) note dd <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2_Tbl402.2_1a_b1>`_.
                          OpenStudio-HPXML does not currently support defaulting flow rates for multiple mechanical ventilation fans, nor for shared systems (i.e., a flow rate is required if IsSharedSystem is true).
                          If multiple flow rate elements are provided, the first one found in the order TestedFlowRate, DeliveredVentilation, CalculatedFlowRate, RatedFlowRate is used.
  .. [#balanced_wholebldg] All other UsedFor... elements (i.e., ``UsedForLocalVentilation``, ``UsedForSeasonalCoolingLoadReduction``, ``UsedForGarageVentilation``) must be omitted or false.
  .. [#balanced_fanpower] If FanPower not provided, defaults to 0.7 W/cfm based on `ANSI/RESNET/ICC 301-2025 Table 402.2(1a) <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2_Tbl402.2_1a>`_.
                          If IsSharedSystem is true, defaults instead to 1.0 W/cfm based on ANSI/RESNET/ICC 301-2025 Table 402.2(1) note m.

.. _vent_fan_hrv:

Heat Recovery Ventilator (HRV)
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

Each heat recovery ventilator (HRV) is entered as a ``/HPXML/Building/BuildingDetails/Systems/MechanicalVentilation/VentilationFans/VentilationFan``.

  =============================================================================================  =======  =======  ========================  ========  ====================  =========================================
  Element                                                                                        Type     Units    Constraints               Required  Default               Notes
  =============================================================================================  =======  =======  ========================  ========  ====================  =========================================
  ``SystemIdentifier``                                                                           id                                          Yes                             Unique identifier
  ``IsSharedSystem``                                                                             boolean                                     No        false                 Whether it serves multiple dwelling units [#hrv_shared]_
  ``FanType``                                                                                    string            heat recovery ventilator  Yes                             Type of ventilation system
  ``RatedFlowRate`` or ``TestedFlowRate`` or ``CalculatedFlowRate`` or ``DeliveredVentilation``  double   cfm      >= 0                      No        See [#hrv_flowrate]_  Flow rate
  ``HoursInOperation``                                                                           double   hrs/day  >= 0, <= 24               No        24                    Hours per day of operation
  ``UsedForWholeBuildingVentilation``                                                            boolean           true                      Yes                             Ventilation fan use case [#hrv_wholebldg]_
  ``AdjustedSensibleRecoveryEfficiency`` or ``SensibleRecoveryEfficiency``                       double   frac     > 0, <= 1                 Yes                             (Adjusted) Sensible recovery efficiency [#hrv_recoveff]_
  ``FanPower``                                                                                   double   W        >= 0                      No        See [#hrv_fanpower]_  Fan power
  =============================================================================================  =======  =======  ========================  ========  ====================  =========================================

  .. [#hrv_shared] Additional inputs for shared systems are described in :ref:`vent_fan_shared`.
  .. [#hrv_flowrate] If flow rate not provided, defaults based on `ANSI/RESNET/ICC 301-2025 Table 402.2(1) note dd <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2_Tbl402.2_1a_b1>`_.
                     OpenStudio-HPXML does not currently support defaulting flow rates for multiple mechanical ventilation fans, nor for shared systems (i.e., a flow rate is required if IsSharedSystem is true).
                     If multiple flow rate elements are provided, the first one found in the order TestedFlowRate, DeliveredVentilation, CalculatedFlowRate, RatedFlowRate is used.
  .. [#hrv_wholebldg] All other UsedFor... elements (i.e., ``UsedForLocalVentilation``, ``UsedForSeasonalCoolingLoadReduction``, ``UsedForGarageVentilation``) must be omitted or false.
  .. [#hrv_recoveff] AdjustedSensibleRecoveryEfficiency (ASRE) is similar to SensibleRecoveryEfficiency (SRE), in that it reflects heating season performance, but excludes fan electric consumption.
                     Since OpenStudio-HPXML separately models fan electric consumption, ASRE is a preferable input to SRE because it can be directly used in the energy model.
  .. [#hrv_fanpower] If FanPower not provided, defaults to 1.0 W/cfm based on `ANSI/RESNET/ICC 301-2025 Table 402.2(1a) <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2_Tbl402.2_1a>`_.

.. _vent_fan_erv:

Energy Recovery Ventilator (ERV)
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

Each energy recovery ventilator (ERV) is entered as a ``/HPXML/Building/BuildingDetails/Systems/MechanicalVentilation/VentilationFans/VentilationFan``.

  =============================================================================================  =======  =======  ==========================  ========  ====================  =========================================
  Element                                                                                        Type     Units    Constraints                 Required  Default               Notes
  =============================================================================================  =======  =======  ==========================  ========  ====================  =========================================
  ``SystemIdentifier``                                                                           id                                            Yes                             Unique identifier
  ``IsSharedSystem``                                                                             boolean                                       No        false                 Whether it serves multiple dwelling units [#erv_shared]_
  ``FanType``                                                                                    string            energy recovery ventilator  Yes                             Type of ventilation system
  ``RatedFlowRate`` or ``TestedFlowRate`` or ``CalculatedFlowRate`` or ``DeliveredVentilation``  double   cfm      >= 0                        No        See [#erv_flowrate]_  Flow rate
  ``HoursInOperation``                                                                           double   hrs/day  >= 0, <= 24                 No        24                    Hours per day of operation
  ``UsedForWholeBuildingVentilation``                                                            boolean           true                        Yes                             Ventilation fan use case [#erv_wholebldg]_
  ``AdjustedTotalRecoveryEfficiency`` or ``TotalRecoveryEfficiency``                             double   frac     > 0, <= 1                   Yes                             (Adjusted) Total recovery efficiency [#erv_recoveff]_
  ``AdjustedSensibleRecoveryEfficiency`` or ``SensibleRecoveryEfficiency``                       double   frac     > 0, <= 1                   Yes                             (Adjusted) Sensible recovery efficiency [#erv_recoveff]_
  ``FanPower``                                                                                   double   W        >= 0                        No        See [#erv_fanpower]_  Fan power
  =============================================================================================  =======  =======  ==========================  ========  ====================  =========================================

  .. [#erv_shared] Additional inputs for shared systems are described in :ref:`vent_fan_shared`.
  .. [#erv_flowrate] If flow rate not provided, defaults based on `ANSI/RESNET/ICC 301-2025 Table 402.2(1) note dd <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2_Tbl402.2_1a_b1>`_.
                     OpenStudio-HPXML does not currently support defaulting flow rates for multiple mechanical ventilation fans, nor for shared systems (i.e., a flow rate is required if IsSharedSystem is true).
                     If multiple flow rate elements are provided, the first one found in the order TestedFlowRate, DeliveredVentilation, CalculatedFlowRate, RatedFlowRate is used.
  .. [#erv_wholebldg] All other UsedFor... elements (i.e., ``UsedForLocalVentilation``, ``UsedForSeasonalCoolingLoadReduction``, ``UsedForGarageVentilation``) must be omitted or false.
  .. [#erv_recoveff] AdjustedTotalRecoveryEfficiency (ATRE)/AdjustedSensibleRecoveryEfficiency (ASRE) are similar to TotalRecoveryEfficiency (TRE)/SensibleRecoveryEfficiency (SRE), in that they reflect cooling/heating season performance, but exclude fan electric consumption.
                     Since OpenStudio-HPXML separately models fan electric consumption, ATRE/ASRE are preferable inputs to TRE/SRE because they can be directly used in the energy model.
  .. [#erv_fanpower] If FanPower not provided, defaults to 1.0 W/cfm based on `ANSI/RESNET/ICC 301-2025 Table 402.2(1a) <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2_Tbl402.2_1a>`_.

.. _vent_fan_cfis:

Central Fan Integrated Supply (CFIS)
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

Each central fan integrated supply (CFIS) system is entered as a ``/HPXML/Building/BuildingDetails/Systems/MechanicalVentilation/VentilationFans/VentilationFan``.
A CFIS system is a supply ventilation system with an outdoor air inlet duct on the return side of a forced-air HVAC system.

  =============================================================================================  =======  =======  ===================================  ====================  =====================  =========================================
  Element                                                                                        Type     Units    Constraints                          Required              Default                Notes
  =============================================================================================  =======  =======  ===================================  ====================  =====================  =========================================
  ``SystemIdentifier``                                                                           id                                                     Yes                                          Unique identifier
  ``FanType``                                                                                    string            central fan integrated supply        Yes                                          Type of ventilation system
  ``CFISControls/HasOutdoorAirControl``                                                          boolean                                                No                    true                   Presence of controls to block outdoor air when not ventilating [#cfis_outairctl]_
  ``CFISControls/AdditionalRuntimeOperatingMode``                                                string            See [#cfis_addlmode]_                No                    air handler fan        How additional ventilation is provided (beyond HVAC system operation)
  ``CFISControls/SupplementalFan``                                                               idref             ``VentilationFan`` [#cfis_suppfan]_  See [#cfis_suppfan]_                         The supplemental fan providing additional ventilation
  ``CFISControls/extension/ControlType``                                                         string            See [#cfis_ctrltype]_                No                    optimized              Primary air handler fan control strategy
  ``CFISControls/extension/SupplementalFanRunsWithAirHandlerFan``                                boolean                                                No [#cfis_suppahu]_   false                  Whether the supplemental fan also runs with the air handler fan
  ``RatedFlowRate`` or ``TestedFlowRate`` or ``CalculatedFlowRate`` or ``DeliveredVentilation``  double   cfm      >= 0                                 No                    See [#cfis_flowrate]_  Flow rate
  ``HoursInOperation``                                                                           double   hrs/day  >= 0, <= 24                          No                    8                      Hours per day of operation [#cfis_hours]_
  ``UsedForWholeBuildingVentilation``                                                            boolean           true                                 Yes                                          Ventilation fan use case [#cfis_wholebldg]_
  ``FanPower``                                                                                   double   W        >= 0                                 No [#cfis_fanpower]_  See [#cfis_fanpower]_  Blower fan power during ventilation only mode
  ``AttachedToHVACDistributionSystem``                                                           idref             ``HVACDistribution`` (air or DSE)    Yes                                          ID of attached distribution system
  ``extension/VentilationOnlyModeAirflowFraction``                                               double   frac     >= 0, <= 1                           No                    1.0                    Blower airflow rate fraction during ventilation only mode [#cfis_ventonly]_
  =============================================================================================  =======  =======  ===================================  ====================  =====================  =========================================

  .. [#cfis_outairctl] For example, an electronically-controlled mechanical damper, or an in-line fan that substantially blocks the flow when not running.
  .. [#cfis_addlmode] AdditionalRuntimeOperatingMode choices are "air handler fan", "supplemental fan", or "none".
  .. [#cfis_suppfan] SupplementalFan must reference another ``VentilationFan`` where UsedForWholeBuildingVentilation=true, IsSharedSystem=false, and FanType="exhaust only" or "supply only".
                     It is required if AdditionalRuntimeOperatingMode is "supplemental fan", otherwise not allowed.
  .. [#cfis_ctrltype] ControlType choices are "optimized" or "timer"; "timer" is only allowed if AdditionalRuntimeOperatingMode="air handler fan".
                      If "optimized", ventilation operation is assumed to take advantage of normal HVAC operation as much as possible, resulting in the lowest possible air handler fan energy use.
                      If "timer", ventilation operation occurs at a fixed interval and may fully, partially, or not coincide with HVAC operation for a given hour, resulting in higher air handler fan energy use.
  .. [#cfis_suppahu] SupplementalFanRunsWithAirHandlerFan only allowed when AdditionalRuntimeOperatingMode="supplemental fan".
                     If true, in addition to its normal operation, the supplemental fan will also run simultaneously with the air handler fan when outdoor air is being brought in.
                     This is typically used with a supplemental exhaust fan to provide balanced (supply + exhaust) airflow, though any additional runtime where the supplemental fan runs by itself will still be imbalanced.
  .. [#cfis_flowrate] If flow rate not provided, defaults based on `ANSI/RESNET/ICC 301-2025 Table 402.2(1) note dd <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2_Tbl402.2_1a_b1>`_.
                      OpenStudio-HPXML does not currently support defaulting flow rates for multiple mechanical ventilation fans (other than a CFIS supplemental fan).
                      If multiple flow rate elements are provided, the first one found in the order TestedFlowRate, DeliveredVentilation, CalculatedFlowRate, RatedFlowRate is used.
                      The flow rate should equal the amount of outdoor air provided to the distribution system, not the total airflow through the distribution system.
  .. [#cfis_hours] HoursInOperation is combined with the flow rate to form the hourly target ventilation rate (e.g., inputs of 90 cfm and 8 hrs/day produce an hourly target ventilation rate of 30 cfm).
                   In addition, if AdditionalRuntimeOperatingMode="air handler fan", it defines the minutes per hour that the air handler must provide ventilation (e.g., 8 hrs/day is treated as 20 mins/hr).
  .. [#cfis_wholebldg] All other UsedFor... elements (i.e., ``UsedForLocalVentilation``, ``UsedForSeasonalCoolingLoadReduction``, ``UsedForGarageVentilation``) must be omitted or false.
  .. [#cfis_fanpower] FanPower only allowed when AdditionalRuntimeOperatingMode="air handler fan", in which case it determines the blower fan power during ventilation only mode.
                      If not provided, defaults to the attached HVAC system's FanPowerWattsPerCFM multiplied by the maximum blower airflow rate and VentilationOnlyModeAirflowFraction.
  .. [#cfis_ventonly] VentilationOnlyModeAirflowFraction only allowed when AdditionalRuntimeOperatingMode="air handler fan".
                      Defines the blower airflow rate when operating in ventilation only mode (i.e., not heating or cooling mode), as a fraction of the maximum blower airflow rate.
                      This value will depend on whether the blower fan can operate at reduced airflow rates during ventilation only operation.

.. _vent_fan_shared:

Shared System
~~~~~~~~~~~~~

If the specified system is a shared system (i.e., serving multiple dwelling units), additional information is entered in ``VentilationFan``.

  ============================  =======  =====  ========================  ========  =======  ====================================================
  Element                       Type     Units  Constraints               Required  Default  Notes
  ============================  =======  =====  ========================  ========  =======  ====================================================
  ``FractionRecirculation``     double   frac   >= 0, <= 1                Yes                Fraction of supply air that is recirculated [#shvent_recirc]_
  ``extension/InUnitFlowRate``  double   cfm    >= 0 [#shvent_unitflow]_  Yes                Flow rate delivered to the dwelling unit
  ``extension/PreHeating``      element                                   No        <none>   Supply air preconditioned by heating equipment? [#shvent_prehtg]_
  ``extension/PreCooling``      element                                   No        <none>   Supply air preconditioned by cooling equipment? [#shvent_preclg]_
  ============================  =======  =====  ========================  ========  =======  ====================================================

  .. [#shvent_recirc] 1-FractionRecirculation is assumed to be the fraction of supply air that is provided from outside.
                      The value must be 0 for exhaust only systems.
  .. [#shvent_unitflow] InUnitFlowRate must also be < (RatedFlowRate or TestedFlowRate or CalculatedFlowRate or DeliveredVentilation).
  .. [#shvent_prehtg] PreHeating not allowed for exhaust only systems.
  .. [#shvent_preclg] PreCooling not allowed for exhaust only systems.

If pre-heating is specified for the shared system, additional information is entered in ``extension/PreHeating``.

  ==============================================  ======  =====  ======================  ========  =======  ====================================================================
  Element                                         Type    Units  Constraints             Required  Default  Notes
  ==============================================  ======  =====  ======================  ========  =======  ====================================================================
  ``Fuel``                                        string         See [#shvent_htgfuel]_  Yes                Pre-heating equipment fuel type
  ``AnnualHeatingEfficiency[Units="COP"]/Value``  double  W/W    > 0                     Yes                Pre-heating equipment annual COP
  ``FractionVentilationHeatLoadServed``           double  frac   >= 0, <= 1              Yes                Fraction of ventilation heating load served by pre-heating equipment
  ==============================================  ======  =====  ======================  ========  =======  ====================================================================

  .. [#shvent_htgfuel] Fuel choices are "natural gas", "fuel oil", "fuel oil 1", "fuel oil 2", "fuel oil 4", "fuel oil 5/6", "diesel", "propane", "kerosene", "coal", "coke", "bituminous coal", "anthracite coal", "electricity", "wood", or "wood pellets".

If pre-cooling is specified for the shared system, additional information is entered in ``extension/PreCooling``.

  ==============================================  ======  =====  ===========  ========  =======  ====================================================================
  Element                                         Type    Units  Constraints  Required  Default  Notes
  ==============================================  ======  =====  ===========  ========  =======  ====================================================================
  ``Fuel``                                        string         electricity  Yes                Pre-cooling equipment fuel type
  ``AnnualCoolingEfficiency[Units="COP"]/Value``  double  W/W    > 0          Yes                Pre-cooling equipment annual COP
  ``FractionVentilationCoolLoadServed``           double  frac   >= 0, <= 1   Yes                Fraction of ventilation cooling load served by pre-cooling equipment
  ==============================================  ======  =====  ===========  ========  =======  ====================================================================


HPXML Local Ventilation Fans
****************************

Each fan that provides local ventilation (e.g., kitchen range fan or bathroom fan) is entered as a ``/HPXML/Building/BuildingDetails/Systems/MechanicalVentilation/VentilationFans/VentilationFan``.

  =============================================================================================  =======  =======  ========================  ========  ===========================  =============================
  Element                                                                                        Type     Units    Constraints               Required  Default                      Notes
  =============================================================================================  =======  =======  ========================  ========  ===========================  =============================
  ``SystemIdentifier``                                                                           id                                          Yes                                    Unique identifier
  ``Count``                                                                                      integer           > 0                       No        See [#localvent_count]_      Number of identical fans
  ``RatedFlowRate`` or ``TestedFlowRate`` or ``CalculatedFlowRate`` or ``DeliveredVentilation``  double   cfm      >= 0                      No        See [#localvent_flowrate]_   Flow rate to outside
  ``HoursInOperation``                                                                           double   hrs/day  >= 0, <= 24               No        See [#localvent_hours]_      Hours per day of operation
  ``FanLocation``                                                                                string            See [#localvent_fanloc]_  Yes                                    Location of the fan
  ``UsedForLocalVentilation``                                                                    boolean           true                      Yes                                    Ventilation fan use case [#localvent_usedfor]_
  ``FanPower``                                                                                   double   W        >= 0                      No        See [#localvent_fanpower]_   Fan power
  ``extension/StartHour``                                                                        integer           >= 0, <= 23               No        See [#localvent_starthour]_  Daily start hour of operation
  =============================================================================================  =======  =======  ========================  ========  ===========================  =============================

  .. [#localvent_count] If Count not provided, defaults to 1 for kitchen fans and NumberofBathrooms for bath fans based on the `2010 BAHSP <https://www1.eere.energy.gov/buildings/publications/pdfs/building_america/house_simulation.pdf>`_.
  .. [#localvent_flowrate] If flow rate not provided, defaults to 100 cfm for kitchen fans and 50 cfm for bath fans based on the `2010 BAHSP <https://www1.eere.energy.gov/buildings/publications/pdfs/building_america/house_simulation.pdf>`_.
                           If multiple flow rate elements are provided, the first one found in the order TestedFlowRate, DeliveredVentilation, CalculatedFlowRate, RatedFlowRate is used.
                           If the kitchen range fan is a recirculating fan, the flow rate should be described as zero.
  .. [#localvent_hours] If HoursInOperation not provided, defaults to 1 based on the `2010 BAHSP <https://www1.eere.energy.gov/buildings/publications/pdfs/building_america/house_simulation.pdf>`_.
  .. [#localvent_fanloc] FanLocation choices are "kitchen" or "bath".
  .. [#localvent_usedfor] All other UsedFor... elements (i.e., ``UsedForWholeBuildingVentilation``, ``UsedForSeasonalCoolingLoadReduction``, ``UsedForGarageVentilation``) must be omitted or false.
  .. [#localvent_fanpower] If FanPower not provided, defaults to 0.3 W/cfm based on the `2010 BAHSP <https://www1.eere.energy.gov/buildings/publications/pdfs/building_america/house_simulation.pdf>`_.
  .. [#localvent_starthour] If StartHour not provided, defaults to 18 (6pm) for kitchen fans and 7 (7am) for bath fans  based on the `2010 BAHSP <https://www1.eere.energy.gov/buildings/publications/pdfs/building_america/house_simulation.pdf>`_.

HPXML Whole House Fans
**********************

Each whole house fan that provides cooling load reduction is entered as a ``/HPXML/Building/BuildingDetails/Systems/MechanicalVentilation/VentilationFans/VentilationFan``.

  =============================================================================================  =======  =====  ===========  ========  ======================  ==========================
  Element                                                                                        Type     Units  Constraints  Required  Default                 Notes
  =============================================================================================  =======  =====  ===========  ========  ======================  ==========================
  ``SystemIdentifier``                                                                           id                           Yes                               Unique identifier
  ``RatedFlowRate`` or ``TestedFlowRate`` or ``CalculatedFlowRate`` or ``DeliveredVentilation``  double   cfm    >= 0         No        2*ConditionedFloorArea  Flow rate [#whf_flowrate]_
  ``UsedForSeasonalCoolingLoadReduction``                                                        boolean         true         Yes                               Ventilation fan use case [#whf_seasonal]_
  ``FanPower``                                                                                   double   W      >= 0         No        See [#whf_fanpower]_    Fan power
  =============================================================================================  =======  =====  ===========  ========  ======================  ==========================

  .. [#whf_flowrate] If multiple flow rate elements are provided, the first one found in the order TestedFlowRate, DeliveredVentilation, CalculatedFlowRate, RatedFlowRate is used.
  .. [#whf_seasonal] All other UsedFor... elements (i.e., ``UsedForWholeBuildingVentilation``, ``UsedForLocalVentilation``, ``UsedForGarageVentilation``) must be omitted or false.
  .. [#whf_fanpower] If FanPower not provided, defaults to 0.1 W/cfm.

.. note::

  The whole house fan is assumed to operate during hours of favorable outdoor conditions and will take priority over operable windows (natural ventilation).

.. _waterheatingsystems:

HPXML Water Heating Systems
***************************

The following water heater types can be modeled:

- :ref:`water_heater_storage`
- :ref:`water_heater_tankless`
- :ref:`water_heater_heat_pump`
- :ref:`water_heater_combi_storage`
- :ref:`water_heater_combi_tankless_coil`

If not entered, the simulation will not include water heating.

.. _water_heater_storage:

Conventional Storage
~~~~~~~~~~~~~~~~~~~~

Each conventional storage water heater is entered as a ``/HPXML/Building/BuildingDetails/Systems/WaterHeating/WaterHeatingSystem``.

  =============================================  ================  =============  ==============================  =======================  =======================  =============================================
  Element                                        Type              Units          Constraints                     Required                 Default                  Notes
  =============================================  ================  =============  ==============================  =======================  =======================  =============================================
  ``SystemIdentifier``                           id                                                               Yes                                               Unique identifier
  ``FuelType``                                   string                           See [#whtank_fueltype]_         Yes                                               Fuel type
  ``WaterHeaterType``                            string                           storage water heater            Yes                                               Type of water heater
  ``Location``                                   string                           See [#whtank_location]_         No                       See [#whtank_location]_  Water heater location
  ``IsSharedSystem``                             boolean                                                          No                       false                    Whether it serves multiple dwelling units or shared laundry room
  ``TankVolume``                                 double            gal            > 0                             No                       See [#whtank_tankvol]_   Nominal tank volume
  ``FractionDHWLoadServed``                      double            frac           >= 0, <= 1 [#whtank_fracdhw]_   Yes                                               Fraction of hot water load served
  ``HeatingCapacity``                            double            Btu/hr         > 0                             No                       See [#whtank_htgcap]_    Heating input capacity
  ``UniformEnergyFactor`` or ``EnergyFactor``    double            frac           < 1                             Yes                                               EnergyGuide label rated efficiency
  ``UsageBin`` or ``FirstHourRating``            string or double  str or gal/hr  See [#whtank_usagebin]_ or > 0  No                       See [#whtank_usagebin]_  EnergyGuide label usage bin/first hour rating
  ``RecoveryEfficiency``                         double            frac           > 0, <= 1 [#whtank_recoveff]_   No                       See [#whtank_recoveff]_  Recovery efficiency
  ``WaterHeaterInsulation/Jacket/JacketRValue``  double            F-ft2-hr/Btu   >= 0                            No                       0                        R-value of additional tank insulation wrap
  ``HotWaterTemperature``                        double            F              >= 105                          No                       125                      Water heater setpoint [#whtank_hwtemp]_
  ``HasMixingValve``                             boolean                                                          No                       See [#whtank_mixvalve]_  Presence of a water heater mixing valve?
  ``MixingValveSetpoint``                        double            F              >= 105, <= HotWaterTemperature  No                       See [#whtank_mixsetpt]_  Temperature setpoint for the mixing valve
  ``UsesDesuperheater``                          boolean                                                          No                       false                    Presence of :ref:`desuperheater <water_heater_desuperheater>`?
  ``extension/TankModelType``                    string                           See [#whtank_tankmodel]_        No                       mixed                    Tank model type
  ``extension/NumberofBedroomsServed``           integer                          > NumberofBedrooms              See [#whtank_bedrooms]_                           Number of bedrooms served directly or indirectly
  =============================================  ================  =============  ==============================  =======================  =======================  =============================================

  .. [#whtank_fueltype] FuelType choices are "natural gas", "fuel oil", "fuel oil 1", "fuel oil 2", "fuel oil 4", "fuel oil 5/6", "diesel", "propane", "kerosene", "coal", "coke", "bituminous coal", "anthracite coal", "electricity", "wood", or "wood pellets".
  .. [#whtank_location] Location choices are "conditioned space", "basement - unconditioned", "basement - conditioned", "attic - unvented", "attic - vented", "garage", "crawlspace - unvented", "crawlspace - vented", "other exterior", "other housing unit", "other heated space", "other multifamily buffer space", or "other non-freezing space".
                        See :ref:`hpxml_locations` for descriptions.
                        If not provided, defaults to the first present space type:

                        \- **IECC zones 1-3**: "garage", "conditioned space"

                        \- **IECC zones 4-8, unknown**: "basement - unconditioned", "basement - conditioned", "conditioned space"

  .. [#whtank_tankvol] If TankVolume not provided, defaults based on Table 8 in the `2014 BAHSP <https://www.energy.gov/sites/prod/files/2014/03/f13/house_simulation_protocols_2014.pdf>`_.
  .. [#whtank_fracdhw] The sum of all ``FractionDHWLoadServed`` (across all WaterHeatingSystems) must equal 1.
                       FractionDHWLoadServed represents only the fraction of the hot water load associated with the hot water **fixtures**.
                       Additional hot water load from clothes washers/dishwashers will be automatically assigned to the appropriate water heater(s).
  .. [#whtank_htgcap] If HeatingCapacity not provided, defaults based on Table 8 in the `2014 BAHSP <https://www.energy.gov/sites/prod/files/2014/03/f13/house_simulation_protocols_2014.pdf>`_.
  .. [#whtank_usagebin] UsageBin choices are "very small", "low", "medium", or "high".
                        UsageBin/FirstHourRating are only used for water heaters that use UniformEnergyFactor.
                        If neither UsageBin nor FirstHourRating provided, UsageBin defaults to "medium".
                        If FirstHourRating provided and UsageBin not provided, UsageBin is determined based on the FirstHourRating value.
  .. [#whtank_recoveff] RecoveryEfficiency must also be greater than the EnergyFactor (or UniformEnergyFactor).
                        If not provided, defaults to 0.98 if the fuel type is electric, otherwise based on a regression analysis of `AHRI certified water heaters <https://www.ahridirectory.org/NewSearch?programId=24&searchTypeId=3>`_:

                        \- **Non-electric, EnergyFactor < 0.75**: 0.252 * EnergyFactor + 0.608

                        \- **Non-electric, EnergyFactor >= 0.75**: 0.561 * EnergyFactor + 0.439

                        If UniformEnergyFactor is provided, it is first converted to an EnergyFactor.

  .. [#whtank_hwtemp] The water heater setpoint can alternatively be defined using :ref:`schedules_detailed`.
  .. [#whtank_mixvalve] If HasMixingValve not provided, defaults to true if MixingValveSetpoint is provided or HotWaterTemperature (or the maximum value of the detailed water heater setpoint schedule) is greater than 140F, otherwise false.
  .. [#whtank_mixsetpt] If MixingValveSetpoint not provided and HasMixingValve=true, defaults to the lesser of 125 deg-F and HotWaterTemperature.
  .. [#whtank_tankmodel] TankModelType choices are "mixed" or "stratified". "stratified" is only currently allowed if FuelType is "electricity".
  .. [#whtank_bedrooms] NumberofBedroomsServed only required if IsSharedSystem is true.
                        Tank losses will be apportioned to the dwelling unit using its number of bedrooms divided by the total number of bedrooms served by the water heating system per `ANSI/RESNET/ICC 301-2025 Table 402.2(1) note s <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2_Tbl402.2_1a_b1>`_.
                        Each dwelling unit w/zero bedrooms should be counted as 1 bedroom -- e.g., a value of 3 should be entered for a shared system serving 3 studio (zero bedroom) apartments.

.. _water_heater_tankless:

Tankless
~~~~~~~~

Each instantaneous tankless water heater is entered as a ``/HPXML/Building/BuildingDetails/Systems/WaterHeating/WaterHeatingSystem``.

  ===========================================  =======  =====  ===============================  =========================  =========================  ==========================================================
  Element                                      Type     Units  Constraints                      Required                   Default                    Notes
  ===========================================  =======  =====  ===============================  =========================  =========================  ==========================================================
  ``SystemIdentifier``                         id                                               Yes                                                   Unique identifier
  ``FuelType``                                 string          See [#tankless_fueltype]_        Yes                                                   Fuel type
  ``WaterHeaterType``                          string          instantaneous water heater       Yes                                                   Type of water heater
  ``IsSharedSystem``                           boolean                                          No                         false                      Whether it serves multiple dwelling units or shared laundry room
  ``PerformanceAdjustment``                    double   frac   >= 0, <= 1                       No                         See [#tankless_perfadj]_   Multiplier on efficiency, typically to account for cycling
  ``FractionDHWLoadServed``                    double   frac   >= 0, <= 1 [#tankless_fracdhw]_  Yes                                                   Fraction of hot water load served
  ``UniformEnergyFactor`` or ``EnergyFactor``  double   frac   < 1                              Yes                                                   EnergyGuide label rated efficiency
  ``HotWaterTemperature``                      double   F      >= 105                           No                         125                        Water heater setpoint [#tankless_hwtemp]_
  ``HasMixingValve``                           boolean                                          No                         See [#tankless_mixvalve]_  Presence of a water heater mixing valve?
  ``MixingValveSetpoint``                      double   F      >= 105, <= HotWaterTemperature   No                         See [#tankless_mixsetpt]_  Temperature setpoint for the mixing valve
  ``UsesDesuperheater``                        boolean                                          No                         false                      Presence of :ref:`desuperheater <water_heater_desuperheater>`?
  ``extension/NumberofBedroomsServed``         integer         > NumberofBedrooms               See [#tankless_bedrooms]_                             Number of bedrooms served directly or indirectly
  ===========================================  =======  =====  ===============================  =========================  =========================  ==========================================================

  .. [#tankless_fueltype] FuelType choices are "natural gas", "fuel oil", "fuel oil 1", "fuel oil 2", "fuel oil 4", "fuel oil 5/6", "diesel", "propane", "kerosene", "coal", "coke", "bituminous coal", "anthracite coal", "electricity", "wood", or "wood pellets".
  .. [#tankless_perfadj] If PerformanceAdjustment not provided, defaults to 0.94 (UEF) or 0.92 (EF) based on `ANSI/RESNET/ICC 301-2025 Table 402.2(1) note s <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2_Tbl402.2_1a_b1>`_.
  .. [#tankless_fracdhw] The sum of all ``FractionDHWLoadServed`` (across all WaterHeatingSystems) must equal 1.
                         FractionDHWLoadServed represents only the fraction of the hot water load associated with the hot water **fixtures**.
                         Additional hot water load from clothes washers/dishwashers will be automatically assigned to the appropriate water heater(s).
  .. [#tankless_hwtemp] The water heater setpoint can alternatively be defined using :ref:`schedules_detailed`.
  .. [#tankless_mixvalve] If HasMixingValve not provided, defaults to true if MixingValveSetpoint is provided or HotWaterTemperature (or the maximum value of the detailed water heater setpoint schedule) is greater than 140F, otherwise false.
  .. [#tankless_mixsetpt] If MixingValveSetpoint not provided and HasMixingValve=true, defaults to the lesser of 125 deg-F and HotWaterTemperature.
  .. [#tankless_bedrooms] NumberofBedroomsServed only required if IsSharedSystem is true.
                          Each dwelling unit w/zero bedrooms should be counted as 1 bedroom -- e.g., a value of 3 should be entered for a shared system serving 3 studio (zero bedroom) apartments.

.. _water_heater_heat_pump:

Heat Pump
~~~~~~~~~

Each heat pump water heater (HPWH) is entered as a ``/HPXML/Building/BuildingDetails/Systems/WaterHeating/WaterHeatingSystem``.

  ==================================================  ================  =============  ==============================  =====================  =====================  =============================================
  Element                                             Type              Units          Constraints                     Required               Default                Notes
  ==================================================  ================  =============  ==============================  =====================  =====================  =============================================
  ``SystemIdentifier``                                id                                                               Yes                                           Unique identifier
  ``FuelType``                                        string                           electricity                     Yes                                           Fuel type
  ``WaterHeaterType``                                 string                           heat pump water heater          Yes                                           Type of water heater
  ``Location``                                        string                           See [#hpwh_location]_           No                     See [#hpwh_location]_  Water heater location
  ``IsSharedSystem``                                  boolean                                                          No                     false                  Whether it serves multiple dwelling units or shared laundry room
  ``TankVolume``                                      double            gal            > 0                             No                     See [#hpwh_tankvol]_   Nominal tank volume
  ``FractionDHWLoadServed``                           double            frac           >= 0, <= 1 [#hpwh_fracdhw]_     Yes                                           Fraction of hot water load served
  ``HeatingCapacity``                                 double            Btu/hr         > 0                             No                     See [#hpwh_htgcap]_    Heating input capacity
  ``BackupHeatingCapacity``                           double            Btu/hr         >= 0                            No                     See [#hpwh_bkupcap]_   Heating capacity of the electric resistance backup
  ``UniformEnergyFactor`` or ``EnergyFactor``         double            frac           >= 1.45, <= 5                   Yes                                           EnergyGuide label rated efficiency
  ``HPWHOperatingMode``                               string                           See [#hpwh_opmode]_             No                     See [#hpwh_opmode]_    HPWH operating mode
  ``HPWHVoltage``                                     string                           See [#hpwh_voltage]_            No                     240V                   HPWH voltage
  ``HPWHDucting/ExhaustAirTermination``               string                           See [#hpwh_exhaust]_            No                     <none>                 The location where HPWH exhaust air is ducted to
  ``UsageBin`` or ``FirstHourRating``                 string or double  str or gal/hr  See [#hpwh_usagebin]_ or > 0    No                     See [#hpwh_usagebin]_  EnergyGuide label usage bin/first hour rating
  ``WaterHeaterInsulation/Jacket/JacketRValue``       double            F-ft2-hr/Btu   >= 0                            No                     0                      R-value of additional tank insulation wrap
  ``HotWaterTemperature``                             double            F              >= 105                          No                     125                    Water heater setpoint [#hpwh_hwtemp]_
  ``HasMixingValve``                                  boolean                                                          No                     See [#hpwh_mixvalve]_  Presence of a water heater mixing valve?
  ``MixingValveSetpoint``                             double            F              >= 105, <= HotWaterTemperature  No                     See [#hpwh_mixsetpt]_  Temperature setpoint for the mixing valve
  ``UsesDesuperheater``                               boolean                                                          No                     false                  Presence of :ref:`desuperheater <water_heater_desuperheater>`?
  ``extension/NumberofBedroomsServed``                integer                          > NumberofBedrooms              See [#hpwh_bedrooms]_                         Number of bedrooms served directly or indirectly
  ``extension/HPWHInConfinedSpaceWithoutMitigation``  boolean                                                          No                     false                  Whether HPWH is installed in confined space without mitigation [#hpwh_confined]_
  ``extension/HPWHContainmentVolume``                 double            ft3            >= 32                           See [#hpwh_contvol]_                          Containment volume of the space where HPWH is installed
  ==================================================  ================  =============  ==============================  =====================  =====================  =============================================

  .. [#hpwh_location] Location choices are "conditioned space", "basement - unconditioned", "basement - conditioned", "attic - unvented", "attic - vented", "garage", "crawlspace - unvented", "crawlspace - vented", "other exterior", "other housing unit", "other heated space", "other multifamily buffer space", or "other non-freezing space".
                      See :ref:`hpxml_locations` for descriptions.
                      If not provided, defaults to the first present space type:

                      \- **IECC zones 1-3**: "garage", "conditioned space"

                      \- **IECC zones 4-8, unknown**: "basement - unconditioned", "basement - conditioned", "conditioned space"

  .. [#hpwh_tankvol] If TankVolume not provided, defaults as follows:

                     \- If NumberofResidents provided, defaults to 50 gal if NumberofResidents <= 3 AND NumberofBedrooms <= 2, otherwise 80 gal if NumberofResidents >= 5 OR NumberofBedrooms >= 4, otherwise 66 gal.

                     \- If NumberofResidents not provided, defaults based on Table 8 in the `2014 BAHSP <https://www.energy.gov/sites/prod/files/2014/03/f13/house_simulation_protocols_2014.pdf>`_ for conventional electric storage water heaters but the size is increased to 50 gal if the table value < 50, increased to 66 gal if the table value < 66, otherwise increased to 80 gal.

  .. [#hpwh_fracdhw] The sum of all ``FractionDHWLoadServed`` (across all WaterHeatingSystems) must equal 1.
                     FractionDHWLoadServed represents only the fraction of the hot water load associated with the hot water **fixtures**.
                     Additional hot water load from clothes washers/dishwashers will be automatically assigned to the appropriate water heater(s).
  .. [#hpwh_htgcap] If HeatingCapacity not provided, defaults to 1706 Btu/hr (0.5 kW) for 240V HPWHs and 1443 Btu/hr (0.423 kW) for 120V HPWHs.
  .. [#hpwh_bkupcap] If BackupHeatingCapacity not provided, defaults to 15355 Btu/hr (4.5 kW) for 240V HPWHs and 0 (no backup elements) for 120V HPWHs.
  .. [#hpwh_opmode] HPWHOperatingMode choices are "hybrid/auto" or "heat pump only"; "hybrid/auto" is not allowed for 120V HPWHs.
                    If not provided, defaults to "hybrid/auto" for 240V HPWHs, otherwise "heat pump only".
                    When "hybrid/auto" is used, the HPWH will prioritize using the heat pump and will resort to electric resistance backup if heat pump capacity is not sufficient to meet demand.
                    When "heat pump only", the HPWH will not run the electric resistance to meet demand.
                    In both cases, electric resistance may also operate if the ambient temperature is outside the minimum/maximum compressor operating temperatures.
                    Note that the operating mode for 240V systems can alternatively be defined using :ref:`schedules_detailed`.
  .. [#hpwh_voltage] HPWHVoltage choices are "240V", "120V", "120V dedicated circuit", or "120V shared circuit".
                     "120V" is treated as "120V shared circuit".
  .. [#hpwh_exhaust] OpenStudio-HPXML currently only supports ExhaustAirTermination="outside" for heat pump water heaters located in conditioned space.
                     Any other combination of ExhaustAirTermination value and water heater location will be ignored w/ a warning.
                     ``HPWHDucting/SupplyAirSource`` is not currently supported and will be ignored w/ a warning.
  .. [#hpwh_usagebin] UsageBin choices are "low", "medium", or "high"; "very small" is not allowed for heat pump water heaters (nor a FirstHourRating < 18 gal/hr, which corresponds to "very small").
                      UsageBin/FirstHourRating are only used for water heaters that use UniformEnergyFactor.
                      If neither UsageBin nor FirstHourRating provided, UsageBin defaults to "medium".
                      If FirstHourRating provided and UsageBin not provided, UsageBin is determined based on the FirstHourRating value.
  .. [#hpwh_hwtemp] The water heater setpoint can alternatively be defined using :ref:`schedules_detailed`.
  .. [#hpwh_mixvalve] If HasMixingValve not provided, defaults to true if MixingValveSetpoint is provided or HotWaterTemperature (or the maximum value of the detailed water heater setpoint schedule) is greater than 140F, otherwise false.
  .. [#hpwh_mixsetpt] If MixingValveSetpoint not provided and HasMixingValve=true, defaults to the lesser of 125 deg-F and HotWaterTemperature.
  .. [#hpwh_bedrooms] NumberofBedroomsServed only required if IsSharedSystem is true.
                      Tank losses will be apportioned to the dwelling unit using its number of bedrooms divided by the total number of bedrooms served by the water heating system per `ANSI/RESNET/ICC 301-2025 Table 402.2(1) note s <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2_Tbl402.2_1a_b1>`_.
                      Each dwelling unit w/zero bedrooms should be counted as 1 bedroom -- e.g., a value of 3 should be entered for a shared system serving 3 studio (zero bedroom) apartments.
  .. [#hpwh_confined] Mitigation approaches include sufficient enclosed volume or connection to conditioned space with, e.g, ducting, grills, door undercuts, or louvers.
                      If true, a COP adjustment based on ``extension/HPWHContainmentVolume`` will be applied per `RESNET HERS Addendum 77 <https://www.resnet.us/about/standards/hers/draft-pds-03-hers-addendum-77-integrated-heat-pump-water-heaters-ihpwh/>`_.
                      The adjustment accounts for the reduced heat pump performance due to colder localized temperatures as well as the increased likelihood of electric resistance backup operation.
                      The adjustment is based on `Heat Pump Water Heaters in Small Spaces Lab Testing: “The Amazing Shrinking Room” <https://neea.org/wp-content/uploads/2025/03/Heat-Pump-Water-Heaters-in-Small-Spaces-Lab-Testing.pdf>`_, which measured data for a 240V HPWH operating in hybrid mode in conditioned space with a 4.5 kW backup element enabled.
                      For space volumes below 450 ft3, the calculated effective COP may be different than what is seen in practice for HPWHs that do not have backup electric resistance elements or have element capacities significantly different than 4.5 kW.
                      For HPWHs installed in unconditioned confined spaces (e.g., closet in an unconditioned basement), this COP adjustment may not accurately account for the air temperature impact.
  .. [#hpwh_contvol] HPWHContainmentVolume only required if HPWHInConfinedSpaceWithoutMitigation is true.

.. _water_heater_combi_storage:

Combi Boiler w/ Storage
~~~~~~~~~~~~~~~~~~~~~~~

Each combination boiler w/ storage tank (sometimes referred to as an indirect water heater) is entered as a ``/HPXML/Building/BuildingDetails/Systems/WaterHeating/WaterHeatingSystem``.

  =============================================  =======  ============  ======================================  ======================  ======================  ==================================================
  Element                                        Type     Units         Constraints                             Required                Default                 Notes
  =============================================  =======  ============  ======================================  ======================  ======================  ==================================================
  ``SystemIdentifier``                           id                                                             Yes                                             Unique identifier
  ``WaterHeaterType``                            string                 space-heating boiler with storage tank  Yes                                             Type of water heater
  ``Location``                                   string                 See [#combi_location]_                  No                      See [#combi_location]_  Water heater location
  ``IsSharedSystem``                             boolean                                                        No                      false                   Whether it serves multiple dwelling units or shared laundry room
  ``TankVolume``                                 double   gal           > 0                                     No                      See [#combi_tankvol]_   Nominal volume of the storage tank
  ``FractionDHWLoadServed``                      double   frac          >= 0, <= 1 [#combi_fracdhw]_            Yes                                             Fraction of hot water load served
  ``WaterHeaterInsulation/Jacket/JacketRValue``  double   F-ft2-hr/Btu  >= 0                                    No                      0                       R-value of additional storage tank insulation wrap
  ``StandbyLoss[Units="F/hr"]/Value``            double   F/hr          > 0                                     No                      See [#combi_standby]_   Storage tank standby losses
  ``HotWaterTemperature``                        double   F             >= 105                                  No                      125                     Water heater setpoint [#combi_hwtemp]_
  ``HasMixingValve``                             boolean                                                        No                      See [#combi_mixvalve]_  Presence of a water heater mixing valve?
  ``MixingValveSetpoint``                        double   F             >= 105, <= HotWaterTemperature          No                      See [#combi_mixsetpt]_  Temperature setpoint for the mixing valve
  ``RelatedHVACSystem``                          idref                  ``HeatingSystem`` (Boiler)              Yes                                             ID of boiler
  ``extension/NumberofBedroomsServed``           integer                > NumberofBedrooms                      See [#combi_bedrooms]_                          Number of bedrooms served directly or indirectly
  =============================================  =======  ============  ======================================  ======================  ======================  ==================================================

  .. [#combi_location] Location choices are "conditioned space", "basement - unconditioned", "basement - conditioned", "attic - unvented", "attic - vented", "garage", "crawlspace - unvented", "crawlspace - vented", "other exterior", "other housing unit", "other heated space", "other multifamily buffer space", or "other non-freezing space".
                       See :ref:`hpxml_locations` for descriptions.
                       If not provided, defaults to the first present space type:

                       \- **IECC zones 1-3**: "garage", "conditioned space"

                       \- **IECC zones 4-8, unknown**: "basement - unconditioned", "basement - conditioned", "conditioned space"

  .. [#combi_tankvol] If TankVolume not provided, defaults based on Table 8 in the `2014 BAHSP <https://www.energy.gov/sites/prod/files/2014/03/f13/house_simulation_protocols_2014.pdf>`_.
  .. [#combi_fracdhw] The sum of all ``FractionDHWLoadServed`` (across all WaterHeatingSystems) must equal 1.
                      FractionDHWLoadServed represents only the fraction of the hot water load associated with the hot water **fixtures**.
                      Additional hot water load from clothes washers/dishwashers will be automatically assigned to the appropriate water heater(s).
  .. [#combi_standby] If StandbyLoss not provided, defaults based on a regression analysis of `AHRI Directory of Certified Product Performance <https://www.ahridirectory.org>`_.
  .. [#combi_hwtemp] The water heater setpoint can alternatively be defined using :ref:`schedules_detailed`.
  .. [#combi_mixvalve] If HasMixingValve not provided, defaults to true if MixingValveSetpoint is provided or HotWaterTemperature (or the maximum value of the detailed water heater setpoint schedule) is greater than 140F, otherwise false.
  .. [#combi_mixsetpt] If MixingValveSetpoint not provided and HasMixingValve=true, defaults to the lesser of 125 deg-F and HotWaterTemperature.
  .. [#combi_bedrooms] NumberofBedroomsServed only required if IsSharedSystem is true.
                       Tank losses will be apportioned to the dwelling unit using its number of bedrooms divided by the total number of bedrooms served by the water heating system per `ANSI/RESNET/ICC 301-2025 Table 402.2(1) note s <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2_Tbl402.2_1a_b1>`_.
                       Each dwelling unit w/zero bedrooms should be counted as 1 bedroom -- e.g., a value of 3 should be entered for a shared system serving 3 studio (zero bedroom) apartments.

.. _water_heater_combi_tankless_coil:

Combi Boiler w/ Tankless Coil
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

Each combination boiler w/ tankless coil is entered as a ``/HPXML/Building/BuildingDetails/Systems/WaterHeating/WaterHeatingSystem``.

  ====================================  =======  =====  =======================================  ==========================  ==========================  ==================================================
  Element                               Type     Units  Constraints                              Required                    Default                     Notes
  ====================================  =======  =====  =======================================  ==========================  ==========================  ==================================================
  ``SystemIdentifier``                  id                                                       Yes                                                     Unique identifier
  ``WaterHeaterType``                   string          space-heating boiler with tankless coil  Yes                                                     Type of water heater
  ``IsSharedSystem``                    boolean                                                  No                          false                       Whether it serves multiple dwelling units or shared laundry room
  ``FractionDHWLoadServed``             double   frac   >= 0, <= 1 [#combicoil_fracdhw]_         Yes                                                     Fraction of hot water load served
  ``HotWaterTemperature``               double   F      >= 105                                   No                          125                         Water heater setpoint [#combicoil_hwtemp]_
  ``HasMixingValve``                    boolean                                                  No                          See [#combicoil_mixvalve]_  Presence of a water heater mixing valve?
  ``MixingValveSetpoint``               double   F      >= 105, <= HotWaterTemperature           No                          See [#combicoil_mixsetpt]_  Temperature setpoint for the mixing valve
  ``RelatedHVACSystem``                 idref           ``HeatingSystem`` (Boiler)               Yes                                                     ID of boiler
  ``extension/NumberofBedroomsServed``  integer         > NumberofBedrooms                       See [#combicoil_bedrooms]_                              Number of bedrooms served directly or indirectly
  ====================================  =======  =====  =======================================  ==========================  ==========================  ==================================================

  .. [#combicoil_fracdhw] The sum of all ``FractionDHWLoadServed`` (across all WaterHeatingSystems) must equal 1.
                          FractionDHWLoadServed represents only the fraction of the hot water load associated with the hot water **fixtures**.
                          Additional hot water load from clothes washers/dishwashers will be automatically assigned to the appropriate water heater(s).
  .. [#combicoil_hwtemp] The water heater setpoint can alternatively be defined using :ref:`schedules_detailed`.
  .. [#combicoil_mixvalve] If HasMixingValve not provided, defaults to true if MixingValveSetpoint is provided or HotWaterTemperature (or the maximum value of the detailed water heater setpoint schedule) is greater than 140F, otherwise false.
  .. [#combicoil_mixsetpt] If MixingValveSetpoint not provided and HasMixingValve=true, defaults to the lesser of 125 deg-F and HotWaterTemperature.
  .. [#combicoil_bedrooms] NumberofBedroomsServed only required if IsSharedSystem is true.
                           Each dwelling unit w/zero bedrooms should be counted as 1 bedroom -- e.g., a value of 3 should be entered for a shared system serving 3 studio (zero bedroom) apartments.

.. _water_heater_desuperheater:

Desuperheater
~~~~~~~~~~~~~

If the water heater uses a desuperheater, additional information is entered in ``WaterHeatingSystem``.

  =====================  =====  =====  =====================================================  ========  =======  ==================================
  Element                Type   Units  Constraints                                            Required  Default  Notes
  =====================  =====  =====  =====================================================  ========  =======  ==================================
  ``RelatedHVACSystem``  idref         ``HeatPump`` or ``CoolingSystem`` [#desuper_relhvac]_  Yes                ID of heat pump or air conditioner
  =====================  =====  =====  =====================================================  ========  =======  ==================================

  .. [#desuper_relhvac] RelatedHVACSystem must reference a ``HeatPump`` (air-to-air, mini-split, or ground-to-air) or ``CoolingSystem`` (central air conditioner or mini-split).
                        The same HVAC system cannot be referenced by multiple water heating systems.

  .. warning::

    A desuperheater is currently not allowed if detailed water heater setpoint schedules are used.

HPXML Hot Water Distribution
****************************

If any water heating systems are provided, a single hot water distribution system must be described:

- :ref:`hot_water_dist_standard`
- :ref:`hot_water_dist_recirc`
- :ref:`hot_water_dist_recirc_shared`

Hot water distribution systems are modeled according to the Energy Rating Rated Home in `ANSI/RESNET/ICC 301-2025 Section 402.2.8.2.11 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2.8.2.11>`_.
If NumberofResidents is provided, then hot water distribution use from Equation 14 of `Estimating Daily Domestic Hot-Water Use in North American Homes <http://www.fsec.ucf.edu/en/publications/pdf/fsec-pf-464-15.pdf>`_ is substituted into the ANSI/RESNET/ICC 301 equations.

.. note::

  In attached/multifamily buildings, only the hot water distribution system serving the dwelling unit should be defined.
  The hot water distribution associated with, e.g., a shared laundry room should not be defined.

.. _hot_water_dist_standard:

Standard
~~~~~~~~

A standard hot water distribution system is entered as a ``/HPXML/Building/BuildingDetails/Systems/WaterHeating/HotWaterDistribution``.

  ====================================  =======  ============  ===========  ========  =====================  =====================
  Element                               Type     Units         Constraints  Required  Default                Notes
  ====================================  =======  ============  ===========  ========  =====================  =====================
  ``SystemIdentifier``                  id                                  Yes                              Unique identifier
  ``SystemType/Standard``               element                             Yes                              Type of distribution system
  ``SystemType/Standard/PipingLength``  double   ft            >= 0         No        See [#hwstd_pipelen]_  Length of piping
  ``PipeInsulation/PipeRValue``         double   F-ft2-hr/Btu  >= 0         No        0.0                    Pipe insulation R-value
  ``DrainWaterHeatRecovery``            element                             No        <none>                 Presence of :ref:`drain water heat recovery device <water_heater_dwhr>`
  ====================================  =======  ============  ===========  ========  =====================  =====================

  .. [#hwstd_pipelen] PipingLength is the length of hot water piping from the hot water heater to the farthest hot water fixture, measured longitudinally from plans, assuming the hot water piping does not run diagonally, plus 10 feet of piping for each floor level, plus 5 feet of piping for unconditioned basements (if any).
                      If not provided, defaults based on RefPipeL from `ANSI/RESNET/ICC 301-2025 Section 402.2.8.2.11 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2.8.2.11>`_.

.. _hot_water_dist_recirc:

Recirculation (In-Unit)
~~~~~~~~~~~~~~~~~~~~~~~

An in-unit recirculation hot water distribution system is entered as a ``/HPXML/Building/BuildingDetails/Systems/WaterHeating/HotWaterDistribution``.

  ==========================================================  =======  ============  =======================  ========  =======================  =====================================
  Element                                                     Type     Units         Constraints              Required  Default                  Notes
  ==========================================================  =======  ============  =======================  ========  =======================  =====================================
  ``SystemIdentifier``                                        id                                              Yes                                Unique identifier
  ``SystemType/Recirculation``                                element                                         Yes                                Type of distribution system
  ``SystemType/Recirculation/ControlType``                    string                 See [#recirc_ctrltype]_  Yes                                Recirculation control type
  ``SystemType/Recirculation/RecirculationPipingLoopLength``  double   ft            >= 0                     No        See [#recirc_looplen]_   Recirculation piping loop length
  ``SystemType/Recirculation/BranchPipingLength``             double   ft            >= 0                     No        10                       Branch piping length [#recirc_branchlen]_
  ``SystemType/Recirculation/PumpPower``                      double   W             >= 0                     No        50 [#recirc_pumppower]_  Recirculation pump power
  ``PipeInsulation/PipeRValue``                               double   F-ft2-hr/Btu  >= 0                     No        0.0                      Pipe insulation R-value
  ``DrainWaterHeatRecovery``                                  element                                         No        <none>                   Presence of :ref:`drain water heat recovery device <water_heater_dwhr>`
  ``extension/RecirculationPumpWeekdayScheduleFractions``     array                                           No        See [#recirc_sch]_       24 comma-separated recirculation pump weekday fractions, starting with 12-1 AM
  ``extension/RecirculationPumpWeekendScheduleFractions``     array                                           No        See [#recirc_sch]_       24 comma-separated recirculation pump weekend fractions, starting with 12-1 AM
  ``extension/RecirculationPumpDailyScheduleMultipliers``     array                                           No        See [#recirc_sch]_       7 comma-separated recirculation pump daily multipliers, starting with Sunday
  ``extension/RecirculationPumpMonthlyScheduleMultipliers``   array                                           No        See [#recirc_sch]_       12 comma-separated recirculation pump monthly multipliers, starting with January
  ==========================================================  =======  ============  =======================  ========  =======================  =====================================

  .. [#recirc_ctrltype] ControlType choices are "manual demand control", "presence sensor demand control", "temperature", "timer", or "no control".

                        \- **manual demand control**: The pump only runs when a user presses a button indicating they are about to use hot water.

                        \- **presence sensor demand control**: The pump only runs when a sensor detects someone is present at the faucet.

                        \- **temperature**: The pump runs based on monitoring temperature at some point in the system.

                        \- **timer**: The pump is controlled by a timer.

                        \- **no control**: The pump runs continuously.

  .. [#recirc_looplen] RecirculationPipingLoopLength is the recirculation loop length including both supply and return sides, measured longitudinally from plans, assuming the hot water piping does not run diagonally, plus 20 feet of piping for each floor level greater than one plus 10 feet of piping for unconditioned basements.
                       If not provided, defaults based on refLoopL from `ANSI/RESNET/ICC 301-2025 Section 402.2.8.2.11 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2.8.2.11>`_.
  .. [#recirc_branchlen] BranchPipingLength is the length of the branch hot water piping from the recirculation loop to the farthest hot water fixture from the recirculation loop, measured longitudinally from plans, assuming the branch hot water piping does not run diagonally.
  .. [#recirc_pumppower] PumpPower default based on `ANSI/RESNET/ICC 301-2025 Section 402.2.8.2.11.2 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2.8.2.11.2>`_.
  .. [#recirc_sch] If not provided (and :ref:`schedules_detailed` not used), then :ref:`schedules_default` are used.

.. _hot_water_dist_recirc_shared:

Recirculation (Shared)
~~~~~~~~~~~~~~~~~~~~~~

A shared recirculation hot water distribution system (serving multiple dwelling units) is entered as a ``/HPXML/Building/BuildingDetails/Systems/WaterHeating/HotWaterDistribution``.

  =========================================================  =======  ============  =========================  =========================  ==========================  =====================
  Element                                                    Type     Units         Constraints                Required                   Default                     Notes
  =========================================================  =======  ============  =========================  =========================  ==========================  =====================
  ``SystemIdentifier``                                       id                                                Yes                                                    Unique identifier
  ``SystemType/Standard``                                    element                                           Yes                                                    Type of distribution system
  ``SystemType/Standard/PipingLength``                       double   ft            >= 0                       No                         See [#shrecirc_pipelen]_    Length of piping
  ``PipeInsulation/PipeRValue``                              double   F-ft2-hr/Btu  >= 0                       No                         0.0                         Pipe insulation R-value
  ``DrainWaterHeatRecovery``                                 element                                           No                         <none>                      Presence of :ref:`drain water heat recovery device <water_heater_dwhr>`
  ``extension/SharedRecirculation/NumberofBedroomsServed``   integer                > NumberofBedrooms         Yes [#shrecirc_bedrooms]_                              Number of bedrooms served
  ``extension/SharedRecirculation/PumpPower``                double   W             >= 0                       No                         219 [#shrecirc_pumppower]_  Shared recirculation pump power
  ``extension/SharedRecirculation/ControlType``              string                 See [#shrecirc_ctrltype]_  Yes                                                    Shared recirculation control type
  ``extension/RecirculationPumpWeekdayScheduleFractions``    array                                             No                         See [#shrecirc_sch]_        24 comma-separated recirculation pump weekday fractions, starting with 12-1 AM
  ``extension/RecirculationPumpWeekendScheduleFractions``    array                                             No                         See [#shrecirc_sch]_        24 comma-separated recirculation pump weekend fractions, starting with 12-1 AM
  ``extension/RecirculationPumpDailyScheduleMultipliers``    array                                             No                         See [#shrecirc_sch]_        7 comma-separated recirculation pump daily multipliers, starting with Sunday
  ``extension/RecirculationPumpMonthlyScheduleMultipliers``  array                                             No                         See [#shrecirc_sch]_        12 comma-separated recirculation pump monthly multipliers, starting with January
  =========================================================  =======  ============  =========================  =========================  ==========================  =====================

  .. [#shrecirc_pipelen] PipingLength is the length of hot water piping from the shared recirculation loop to the farthest hot water fixture, measured longitudinally from plans, assuming the hot water piping does not run diagonally, plus 10 feet of piping for each floor level, plus 5 feet of piping for unconditioned basements (if any).
                         If not provided, defaults based on RefPipeL from `ANSI/RESNET/ICC 301-2025 Section 402.2.8.2.11 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2.8.2.11>`_.
  .. [#shrecirc_bedrooms] Recirculation pump energy will be apportioned to the dwelling unit using its number of bedrooms divided by the total number of bedrooms served by the recirculation system per `ANSI/RESNET/ICC 301-2025 Section 402.2.8.2.11.2 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2.8.2.11.2>`_.
                          Each dwelling unit w/zero bedrooms should be counted as 1 bedroom -- e.g., a value of 3 should be entered for a shared system serving 3 studio (zero bedroom) apartments.
  .. [#shrecirc_pumppower] PumpPower default (0.25 hp * 0.746 kW/hp / 0.85 motor efficiency = 219.4 W) based on `ANSI/RESNET/ICC 301-2025 Equation 4-55 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2.8.2.11.2_Tbl402.2.8.2.11.2_2_b1>`_.
  .. [#shrecirc_ctrltype] ControlType choices are "manual demand control", "presence sensor demand control", "temperature", "timer", or "no control".

                          \- **manual demand control**: The pump only runs when a user presses a button indicating they are about to use hot water.

                          \- **presence sensor demand control**: The pump only runs when a sensor detects someone is present at the faucet.

                          \- **temperature**: The pump runs based on monitoring temperature at some point in the system.

                          \- **timer**: The pump is controlled by a timer.

                          \- **no control**: The pump runs continuously.

  .. [#shrecirc_sch] If not provided (and :ref:`schedules_detailed` not used), then :ref:`schedules_default` are used.

.. note::

  The shared recirculation system is required to have a standard in-unit hot water distribution system;
  stacked recirculation systems (i.e., shared recirculation loop plus an additional in-unit recirculation system) are more likely to indicate input errors than reflect an actual real-world scenario.

.. _water_heater_dwhr:

Drain Water Heat Recovery
~~~~~~~~~~~~~~~~~~~~~~~~~

If a drain water heat recovery (DWHR) device is specified, additional information is entered in ``DrainWaterHeatRecovery``.

  =======================  =======  =====  ======================  ========  =======  =========================================
  Element                  Type     Units  Constraints             Required  Default  Notes
  =======================  =======  =====  ======================  ========  =======  =========================================
  ``FacilitiesConnected``  string          See [#dwhr_connected]_  Yes                Specifies which facilities are connected
  ``EqualFlow``            boolean                                 Yes                Specifies how the DHWR is configured [#dwhr_equalflow]_
  ``Efficiency``           double   frac   > 0, <= 1               Yes                Efficiency according to CSA 55.1
  =======================  =======  =====  ======================  ========  =======  =========================================

  .. [#dwhr_connected] FacilitiesConnected choices are "one" or "all".
                       Use "one" if there are multiple showers and only one of them is connected to the DWHR.
                       Use "all" if there is one shower and it's connected to the DWHR or there are two or more showers connected to the DWHR.
  .. [#dwhr_equalflow] EqualFlow should be true if the DWHR supplies pre-heated water to both the fixture cold water piping *and* the hot water heater potable supply piping.

Drain water heat recovery is modeled according to `ANSI/RESNET/ICC 301-2025 Section 402.2.8.2.11.1 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2.8.2.11.1>`_.

HPXML Water Fixtures
********************

Each water fixture is entered as a ``/HPXML/Building/BuildingDetails/Systems/WaterHeating/WaterFixture``.
If any water heating systems are provided, at least one water fixture must be described.

  ===============================  =================  =====  ====================  ========  =====================  ===============================================
  Element                          Type               Units  Constraints           Required  Default                Notes
  ===============================  =================  =====  ====================  ========  =====================  ===============================================
  ``SystemIdentifier``             id                                              Yes                              Unique identifier
  ``WaterFixtureType``             string                    See [#fixture_type]_  Yes                              Bathroom faucet or shower
  ``Count``                        integer                   > 0                   No        See [#fixture_count]_  Number of similar water fixtures
  ``LowFlow`` and/or ``FlowRate``  boolean or double  gpm    > 0                   Yes                              Whether the fixture is considered low-flow and/or the flow rate [#fixture_lowflow]_
  ===============================  =================  =====  ====================  ========  =====================  ===============================================

  .. [#fixture_type] WaterFixtureType choices are "shower head" or "faucet".
                     If the shower stall has multiple shower heads that operate simultaneously, combine them as a single entry.
  .. [#fixture_count] If Count not provided for any water fixture, assumes that 60% of all fixtures are faucets and 40% are shower heads.
  .. [#fixture_lowflow] A WaterFixture is considered low-flow if the fixture's flow rate (gpm) is <= 2.0.
                        Where a shower stall has multiple shower heads that operate simultaneously, use the sum of their flows.

Additional information can be entered in ``/HPXML/Building/BuildingDetails/Systems/WaterHeating/``.

  =====================================================  ======  =====  ===========  ========  ===================  ======================================
  Element                                                Type    Units  Constraints  Required  Default              Notes
  =====================================================  ======  =====  ===========  ========  ===================  ======================================
  ``extension/WaterFixturesUsageMultiplier``             double         >= 0         No        1.0                  Multiplier on hot water usage
  ``extension/WaterFixturesWeekdayScheduleFractions``    array                       No        See [#fixture_sch]_  24 comma-separated weekday fractions, starting with 12-1 AM
  ``extension/WaterFixturesWeekendScheduleFractions``    array                       No        See [#fixture_sch]_  24 comma-separated weekend fractions, starting with 12-1 AM
  ``extension/WaterFixturesDailyScheduleMultipliers``    array                       No        See [#fixture_sch]_  7 comma-separated daily multipliers, starting with Sunday
  ``extension/WaterFixturesMonthlyScheduleMultipliers``  array                       No        See [#fixture_sch]_  12 comma-separated monthly multipliers, starting with January
  =====================================================  ======  =====  ===========  ========  ===================  ======================================

  .. [#fixture_sch] If not provided (and :ref:`schedules_detailed` not used), then :ref:`schedules_default` are used.

Water fixture hot water use is calculated per `ANSI/RESNET/ICC 301-2025 Section 402.2.8.1.4 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2.8.1.4>`_, including `RESNET HERS Addendum 81 <https://www.resnet.us/wp-content/uploads/Addendum81_mcd1.1.27.pdf>`_ and `RESNET HERS Addendum 90f <https://www.resnet.us/wp-content/uploads/Addendum-90f-Service-Hot-Water.pdf>`_.
If NumberofResidents is provided, then water fixture use from Equation 14 of `Estimating Daily Domestic Hot-Water Use in North American Homes <http://www.fsec.ucf.edu/en/publications/pdf/fsec-pf-464-15.pdf>`_ is substituted into the ANSI/RESNET/ICC 301 equations.

HPXML Solar Thermal
*******************

A single solar hot water system can be described with either simple or detailed inputs.

- :ref:`solar_thermal_simple`
- :ref:`solar_thermal_detailed`

It is recommended to use detailed inputs and allow EnergyPlus to calculate the solar contribution to the hot water load;
the simple inputs are provided if equivalent calculations are performed in another software tool.

.. _solar_thermal_simple:

Simple Inputs
~~~~~~~~~~~~~

A simple solar hot water system is entered as a ``/HPXML/Building/BuildingDetails/Systems/SolarThermal/SolarThermalSystem``.

  ====================  ======  =====  ======================  ==========================  =======  ======================
  Element               Type    Units  Constraints             Required                    Default  Notes
  ====================  ======  =====  ======================  ==========================  =======  ======================
  ``SystemIdentifier``  id                                     Yes                                  Unique identifier
  ``SystemType``        string         hot water               Yes                                  Type of solar thermal system
  ``SolarFraction``     double  frac   > 0, <= 0.99            Yes                                  Solar fraction [#solsimple_solarfrac]_
  ``ConnectedTo``       idref          ``WaterHeatingSystem``  No [#solsimple_connected]_  <none>   Connected water heater
  ====================  ======  =====  ======================  ==========================  =======  ======================

  .. [#solsimple_solarfrac] Portion of total conventional hot water heating load (delivered energy plus tank standby losses).
                            Can be obtained from `Directory of SRCC OG-300 Solar Water Heating System Ratings <https://solar-rating.org/programs/og-300-program/>`_ or NLR's `System Advisor Model <https://sam.nlr.gov/>`_ or equivalent.
  .. [#solsimple_connected] If ConnectedTo not provided, solar fraction will apply to all water heaters in the building.

.. warning::

  The solar fraction will reduce the hot water load equally for every EnergyPlus timestep.

.. _solar_thermal_detailed:

Detailed Inputs
~~~~~~~~~~~~~~~

A detailed solar hot water system is entered as a ``/HPXML/Building/BuildingDetails/Systems/SolarThermal/SolarThermalSystem``.

  ================================================  =================  ================  ==============================================  ========  =========================  ==============================
  Element                                           Type               Units             Constraints                                     Required  Default                    Notes
  ================================================  =================  ================  ==============================================  ========  =========================  ==============================
  ``SystemIdentifier``                              id                                                                                   Yes                                  Unique identifier
  ``SystemType``                                    string                               hot water                                       Yes                                  Type of solar thermal system
  ``CollectorArea``                                 double             ft2               > 0                                             Yes                                  Area
  ``CollectorLoopType``                             string                               See [#soldetail_looptype]_                      Yes                                  Loop type
  ``CollectorType``                                 string                               See [#soldetail_colltype]_                      Yes                                  System type
  ``CollectorAzimuth`` or ``CollectorOrientation``  integer or string  deg or direction  >= 0, <= 359 or See [#soldetail_orient]_        Yes                                  Direction panels face (clockwise from North)
  ``CollectorTilt``                                 double             deg               >= 0, <= 90                                     Yes                                  Tilt relative to horizontal
  ``CollectorRatedOpticalEfficiency``               double             frac              > 0, < 1                                        Yes                                  Rated optical efficiency [#soldetail_opteff]_
  ``CollectorRatedThermalLosses``                   double             Btu/hr-ft2-F      > 0                                             Yes                                  Rated thermal losses [#soldetail_thermloss]_
  ``StorageVolume``                                 double             gal               > 0                                             No        See [#soldetail_storvol]_  Hot water storage volume
  ``ConnectedTo``                                   idref                                ``WaterHeatingSystem`` [#soldetail_connected]_  Yes                                  Connected water heater
  ================================================  =================  ================  ==============================================  ========  =========================  ==============================

  .. [#soldetail_looptype] CollectorLoopType choices are "liquid indirect", "liquid direct", or "passive thermosyphon".
  .. [#soldetail_colltype] CollectorType choices are "single glazing black", "double glazing black", "evacuated tube", or "integrated collector storage".
  .. [#soldetail_orient] CollectorOrientation choices are "northeast", "east", "southeast", "south", "southwest", "west", "northwest", or "north"
  .. [#soldetail_opteff] CollectorRatedOpticalEfficiency is FRTA (y-intercept) from the `Directory of SRCC OG-100 Certified Solar Collector Ratings <https://solar-rating.org/programs/og-100-program/>`_.
  .. [#soldetail_thermloss] CollectorRatedThermalLosses is FRUL (slope) from the `Directory of SRCC OG-100 Certified Solar Collector Ratings <https://solar-rating.org/programs/og-100-program/>`_.
  .. [#soldetail_storvol] If StorageVolume not provided, calculated as 1.5 gal/ft2 * CollectorArea.
  .. [#soldetail_connected] ConnectedTo must reference a ``WaterHeatingSystem`` that is not of type space-heating boiler nor connected to a desuperheater.

HPXML Photovoltaics
*******************

Each solar electric photovoltaic (PV) system is entered as a ``/HPXML/Building/BuildingDetails/Systems/Photovoltaics/PVSystem``.
If not entered, the simulation will not include photovoltaics.

Many of the inputs are adopted from the `PVWatts model <https://pvwatts.nlr.gov/>`_.

  =============================================================  ===========================  ================  =================================  ===================  ====================  ============================================
  Element                                                        Type                         Units             Constraints                        Required             Default               Notes
  =============================================================  ===========================  ================  =================================  ===================  ====================  ============================================
  ``SystemIdentifier``                                           id                                                                                Yes                                        Unique identifier
  ``IsSharedSystem``                                             boolean                                                                           No                   false                 Whether it serves multiple dwelling units
  ``Location``                                                   string                                         See [#pv_loc]_                     No                   roof                  Mounting location
  ``ModuleType``                                                 string                                         See [#pv_modtype]_                 No                   standard              Type of module
  ``Tracking``                                                   string                                         See [#pv_tracking]_                No                   fixed                 Type of tracking
  ``ArrayAzimuth`` or ``ArrayOrientation``                       integer or string            deg or direction  >= 0, <= 359 or See [#pv_orient]_  Yes                                        Direction panels face (clockwise from North)
  ``ArrayTilt``                                                  double                       deg               >= 0, <= 90                        Yes                                        Tilt relative to horizontal
  ``MaxPowerOutput`` or ``CollectorArea`` or ``NumberOfPanels``  double or double or integer  W or ft2 or #     >= 0 or > 0 or > 0                 Yes                                        Quantity of PV (power, area and/or number) [#pv_maxpwr]_
  ``SystemLossesFraction``                                       double                       frac              >= 0, <= 1                         No                   See [#pv_syslosses]_  System losses including degradation due to age
  ``YearModulesManufactured`` or ``YearInstalled``               integer                      #                 >= 1970                            No                   CurrentYear           Year for age-based degradation
  ``AttachedToInverter``                                         idref                                          ``Inverter``                       See [#pv_inverter]_                        ID of attached inverter
  ``extension/NumberofBedroomsServed``                           integer                                        > NumberofBedrooms                 See [#pv_bedrooms]_                        Number of bedrooms served
  =============================================================  ===========================  ================  =================================  ===================  ====================  ============================================

  .. [#pv_loc] Location choices are "ground" or "roof" mounted.
  .. [#pv_modtype] ModuleType choices are "standard", "premium", or "thin film".
  .. [#pv_tracking] Tracking choices are "fixed", "1-axis", "1-axis backtracked", or "2-axis".
  .. [#pv_orient] ArrayOrientation choices are "northeast", "east", "southeast", "south", "southwest", "west", "northwest", or "north"
  .. [#pv_maxpwr] If MaxPowerOutput not provided, defaults to:

                  MaxPowerOutput = (13.3 * PVYear - 26494) * NumberOfPanels

                  where:

                  PVYear is YearModulesManufactured or YearInstalled

                  NumberOfPanels defaults to CollectorArea / 17.6 (rounded) if not provided.

  .. [#pv_syslosses] SystemLossesFraction represents system losses due to soiling, shading, snow, mismatch, wiring, degradation, etc.
                     If not provided, defaults to:

                     SystemLossesFraction = 1.0 - (1.0 - BaseSystemLossesFraction) * 0.995^(CurrentYear - PVYear)

                     where:

                     PVYear is YearModulesManufactured or YearInstalled

                     BaseSystemLossesFraction is 14% based on the `PVWatts defaults in Table 6 <https://docs.nlr.gov/docs/fy14osti/62641.pdf>`_.

  .. [#pv_inverter] AttachedToInverter only required if there are multiple ``Inverter`` elements.
  .. [#pv_bedrooms] NumberofBedroomsServed only required if IsSharedSystem is true.
                    PV generation will be apportioned to the dwelling unit using its number of bedrooms divided by the total number of bedrooms served by the PV system per `ANSI/RESNET/ICC 301-2025 Section 402.2.9 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2.9>`_.

HPXML Inverters
~~~~~~~~~~~~~~~

Each inverter for a PV system can be entered as a ``/HPXML/Building/BuildingDetails/Systems/Photovoltaics/Inverter``.

  ======================  ======  =====  ===========  ========  =======  ====================================
  Element                 Type    Units  Constraints  Required  Default  Notes
  ======================  ======  =====  ===========  ========  =======  ====================================
  ``SystemIdentifier``    id                          Yes                Unique identifier
  ``InverterEfficiency``  double  frac   > 0, <= 1    No        0.96     Inverter efficiency [#inverter_eff]_
  ======================  ======  =====  ===========  ========  =======  ====================================

  .. [#inverter_eff] If there are multiple inverters with different efficiencies, a PV size weighted-average efficiency will be used due to EnergyPlus limitations.

.. _hpxml_electric_panels:

HPXML Electric Panels
*********************

A single electric panel can be entered as a ``/HPXML/Building/BuildingDetails/Systems/ElectricPanels/ElectricPanel``.

**Note**: An electric panel is only used and subject to having default values applied when load calculation types are specified.
See :ref:`hpxml_electric_panel_calculations` for more information about specifying electric panel load calculation types.

  ====================  =======  =====  =====================  ========  =======================  ============================================
  Element               Type     Units  Constraints            Required  Default                  Notes
  ====================  =======  =====  =====================  ========  =======================  ============================================
  ``SystemIdentifier``  id                                     Yes                                Unique identifier
  ``Voltage``           string   V      See [#panel_voltage]_  No        240                      Service voltage
  ``MaxCurrentRating``  double   A      >= 0                   No        200                      Service max current rating
  ``HeadroomSpaces``    integer                                No        See [#panel_headroom]_   Number of unoccupied breaker spaces
  ``RatedTotalSpaces``  integer         > 0                    No        See [#panel_totspaces]_  Total number of breaker spaces
  ``BranchCircuits``    element                                No                                 Individual :ref:`branch circuits <branch_circuits>`
  ``ServiceFeeders``    element                                No                                 Individual :ref:`service feeders <service_feeders>`
  ====================  =======  =====  =====================  ========  =======================  ============================================

  .. [#panel_voltage] Voltage choices are "120" or "240".
  .. [#panel_headroom] If HeadroomSpaces not provided, defaults to RatedTotalSpaces minus the sum of OccupiedSpaces for all BranchCircuits, or defaults to 3 if RatedTotalSpaces also not provided.
                       A negative value indicates the panel does not have enough breaker spaces for its branch circuits.
  .. [#panel_totspaces] If RatedTotalSpaces not provided, defaults to HeadroomSpaces plus the sum of OccupiedSpaces for all BranchCircuits.

See :ref:`panel_outputs` for descriptions of how breaker spaces and calculated loads appear in the output files.

.. _branch_circuits:

Branch Circuits
~~~~~~~~~~~~~~~

Individual branch circuits entered in ``BranchCircuits/BranchCircuit``.

  =======================  ======  =====  ========================  ========  ========================  ==========================================
  Element                  Type    Units  Constraints               Required  Default                   Notes
  =======================  ======  =====  ========================  ========  ========================  ==========================================
  ``SystemIdentifier``     id                                       Yes                                 Unique identifier
  ``Voltage``              string  V      See [#branch_voltage]_    No        See [#branch_voltage]_    Voltage of the branch circuit
  ``MaxCurrentRating``     double  A      >= 0                      No        See [#branch_maxcurr]_    Max current rating of the branch circuit
  ``OccupiedSpaces``       double         See [#branch_occspaces]_  No        See [#branch_occspaces]_  Number of occupied breaker spaces
  ``AttachedToComponent``  idref                                    No                                  ID of attached component; multiple are allowed [#branch_component]_
  =======================  ======  =====  ========================  ========  ========================  ==========================================

  .. [#branch_voltage] Voltage choices are "120" or "240".
                       A "240" branch circuit is not allowed if the electric panel Voltage is "120".
                       If not provided, defaults based on optional referenced components as follows:

                       \- ``HeatingSystem[HeatingSystemFuel="electricity"]``: 240

                       \- ``CoolingSystem[CoolingSystemType!="room air conditioner"]``: 240

                       \- ``HeatPump[HeatPumpFuel="electricity"]``: 240

                       \- ``WaterHeatingSystem[FuelType="electricity"]``: 240, or 120 for a heat pump water heater with any 120V ``HPWHVoltage`` option

                       \- ``ClothesDryer[FuelType="electricity"]``: 240

                       \- ``CookingRange[FuelType="electricity"]``: 240

                       \- ``PermanentSpa/Pumps/Pump``: 240

                       \- ``PermanentSpa/Heater[Type="electric resistance" or "heat pump"]``: 240

                       \- ``Pool/Pumps/Pump``: 240

                       \- ``Pool/Heater[Type="electric resistance" or "heat pump"]``: 240

                       \- ``PlugLoad[PlugLoadType="well pump"]``: 240

                       \- ``PVSystem``: 240

                       \- ``Battery``: 240

                       \- Otherwise: 120

  .. [#branch_maxcurr] If MaxCurrentRating not provided, defaults based on Voltage as follows:

                       \- **120**: 15

                       \- **240**: 50

  .. [#branch_occspaces] OccupiedSpaces choices are 0.0, 0.5, 1.0, or 2.0.
                         If not provided, then :ref:`panels_default` are used based on Voltage and properties of components referenced by AttachedToComponent.
                         Components that are not attached to :ref:`service_feeders` are assumed to occupy zero breaker spaces.
                         If no corresponding Voltage is specified, the other Voltage classification will be used.
                         Occupied breaker spaces will be recalculated based on the new Voltage classification.
                         Occupied breaker spaces are calculated based on PowerRating, Voltage, and MaxCurrentRating as follows:

                         RequiredAmperage = PowerRating / Voltage

                         NumBranches = ceiling(RequiredAmperage / MaxCurrentRating)

                         NumBreakers = NumBranches * (Voltage / 120)

  .. [#branch_component] Provide a AttachedToComponent element for each referenced component.

.. _service_feeders:

Service Feeders
~~~~~~~~~~~~~~~

Individual service feeders entered in ``ServiceFeeders/ServiceFeeder``.

  =======================  =======  =====  ========================  ========================  ========================  ==========================================
  Element                  Type     Units  Constraints               Required                  Default                   Notes
  =======================  =======  =====  ========================  ========================  ========================  ==========================================
  ``SystemIdentifier``     id                                        Yes                                                 Unique identifier
  ``LoadType``             string          See [#feeder_loadtype]_   Yes                                                 The type of the service feeder load
  ``PowerRating``          double   W      >= 0                      No                        See [#feeder_pwrrating]_  The power rating of the service feeder
  ``IsNewLoad``            boolean                                   No                        false                     Whether, in the context of NEC calculations, the load is new
  ``AttachedToComponent``  idref           See [#feeder_component]_  See [#feeder_component]_  See [#feeder_component]_  ID of attached component
  =======================  =======  =====  ========================  ========================  ========================  ==========================================

  .. [#feeder_loadtype] LoadType choices are "heating", "cooling", "hot water", "clothes dryer", "dishwasher", "range/oven", "mech vent", "permanent spa heater", "permanent spa pump", "pool heater", "pool pump", "well pump", "electric vehicle charging", "lighting", "kitchen", "laundry", and "other".
  .. [#feeder_pwrrating] If PowerRating not provided, then :ref:`panels_default` are used based on Voltage and properties of components referenced by AttachedToComponent.
                         If no corresponding Voltage is specified, the other Voltage classification will be used.
  .. [#feeder_component] Depending on the LoadType, AttachedToComponent must reference:

                         \- **heating**: ``HeatingSystem`` or ``HeatPump``

                         \- **cooling**: ``CoolingSystem`` or ``HeatPump``

                         \- **hot water**: ``WaterHeatingSystem``

                         \- **clothes dryer**: ``ClothesDryer``

                         \- **dishwasher**: ``Dishwasher``

                         \- **range/oven**: ``CookingRange``

                         \- **mech vent**: ``VentilationFan``

                         \- **permanent spa heater**: ``PermanentSpa/Heater``

                         \- **permanent spa pump**: ``PermanentSpa/Pumps/Pump``

                         \- **pool heater**: ``Pool/Heater``

                         \- **pool pump**: ``Pool/Pumps/Pump``

                         \- **well pump**: ``PlugLoad[PlugLoadType="well pump"]``

                         \- **electric vehicle charging**: ``PlugLoad[PlugLoadType="electric vehicle charging"]`` or ``ElectricVehicleCharger``

                         Not allowed if LoadType is "lighting", "kitchen", "laundry", or "other"; otherwise, exactly one is required.
                         A service feeder is created for any electric component not already referenced by a service feeder.
                         Service feeders for the following load types are always created if they don't already exist:

                         \- **lighting**

                         \- **kitchen**

                         \- **laundry**

                         \- **other**

.. _panels_default:

Default Panels
~~~~~~~~~~~~~~

If power rating or occupied breaker spaces are not provided, then they are defaulted.
Default values may be based on power rating, voltage, amperage, component type, and other component properties such as number of bedrooms or bathrooms.
They can also be found at ``HPXMLtoOpenStudio/resources/data/default_panels.csv``.

.. csv-table::
   :file: ../../HPXMLtoOpenStudio/resources/data/default_panels.csv
   :header-rows: 1

Mechanical ventilation loads may be assigned power ratings based on fan count and W (if available) otherwise 3000 W.
Loads with power ratings of "auto" are calculated based on estimates for:

- input capacities (using regressions involving rated output capacities and efficiencies if direct expansion)
- blower fans (using fan W/cfm multiplied by airflow cfm)
- hydronic pumps (using either electric auxiliary energy kWh/yr divided by 2.08 for boilers, or pump power W/ton and cooling/heating capacity tons for ground-to-air heat pumps)

Loads with occupied breaker spaces of "auto" vary based on calculated power ratings.
Room air conditioners connected to a 120V branch circuit are assumed to occupy 0 breaker spaces.

.. _hpxml_batteries:

HPXML Batteries
***************

A single battery can be entered as a ``/HPXML/Building/BuildingDetails/Systems/Batteries/Battery``.
If not entered, the simulation will not include batteries.

  ==============================================  =======  =========  =======================  ========================  =========================  =========================================
  Element                                         Type     Units      Constraints              Required                  Default                    Notes
  ==============================================  =======  =========  =======================  ========================  =========================  =========================================
  ``SystemIdentifier``                            id                                           Yes                                                  Unique identifier
  ``IsSharedSystem``                              boolean                                      No                        false                      Whether it serves multiple dwelling units
  ``Location``                                    string              See [#battery_loc]_      No                        See [#battery_loc]_        Location
  ``BatteryType``                                 string              Li-ion                   Yes                                                  Battery type
  ``NominalCapacity[Units="kWh" or "Ah"]/Value``  double   kWh or Ah  >= 0                     No                        See [#battery_nomcap]_     Nominal (total) capacity
  ``UsableCapacity[Units="kWh" or "Ah"]/Value``   double   kWh or Ah  >= 0, < NominalCapacity  No                        See [#battery_usablecap]_  Usable capacity
  ``RatedPowerOutput``                            double   W          >= 0                     No                        See [#battery_ratedpwr]_   Power output under non-peak conditions
  ``NominalVoltage``                              double   V          >= 0                     No                        50                         Nominal voltage
  ``RoundTripEfficiency``                         double   frac       > 0, <= 1                No                        0.925                      Round trip efficiency
  ``extension/NumberofBedroomsServed``            integer             > NumberofBedrooms       See [#battery_bedrooms]_                             Number of bedrooms served
  ==============================================  =======  =========  =======================  ========================  =========================  =========================================

  .. [#battery_loc] Location choices are "conditioned space", "basement - conditioned", "basement - unconditioned", "crawlspace - vented", "crawlspace - unvented", "attic - vented", "attic - unvented", "garage", "other housing unit", "other heated space", "other multifamily buffer space", "other non-freezing space", or "outside".
                    See :ref:`hpxml_locations` for descriptions.
                    If not provided, defaults to "garage" if a garage is present, otherwise "outside".
  .. [#battery_nomcap] If NominalCapacity not provided, defaults to UsableCapacity / 0.9 if UsableCapacity provided, else (RatedPowerOutput / 1000) / 0.5 if RatedPowerOutput provided, else 10 kWh.
  .. [#battery_usablecap] If UsableCapacity not provided, defaults to 0.9 * NominalCapacity.
  .. [#battery_ratedpwr] If RatedPowerOutput not provided, defaults to 0.5 * NominalCapacity * 1000.
  .. [#battery_bedrooms] NumberofBedroomsServed only required if IsSharedSystem is true.
                         Battery charging/discharging will be apportioned to the dwelling unit using its number of bedrooms divided by the total number of bedrooms served by the battery per `ANSI/RESNET/ICC 301-2025 Section 402.2.10.1 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2.10.1>`_.

 .. note::

  An unscheduled battery in a home with photovoltaics (PV) will be controlled using a simple control strategy designed to maximize on site consumption of energy.
  The battery will charge if PV production is greater than the building electrical load and the battery is below its maximum capacity, while the battery will discharge if the building electrical load is greater than PV production and the battery is above its minimum capacity.

  A battery can alternatively be controlled using :ref:`schedules_detailed`, where charging and discharging schedules are defined.
  Positive schedule values control timing and magnitude of charging storage.
  Negative schedule values control timing and magnitude of discharging storage.
  Simultaneous charging and discharging of the battery is not allowed.
  The round trip efficiency affects charging and discharging; the reported charging and discharging rates will be larger than the schedule value by an amount equal to the losses due to the round trip efficiency.

  A battery in a home without PV or charging/discharging schedules is assumed to operate as backup and is not modeled.

.. _hpxml_vehicles:

HPXML Vehicles
**************

A single battery electric vehicle can be entered in ``/HPXML/Building/BuildingDetails/Systems/Vehicles/Vehicle``.
All other vehicle types are currently not modeled.
This provides detailed modeling of electric vehicles (batteries and charging/discharging) as an alternative to the simple EV charging in :ref:`plug_loads`.
If not entered, the simulation will not include a detailed electric vehicle model.

  ==========================================================================================  ======  =========  ==========================  ========  =====================  =======================================================
  Element                                                                                     Type    Units      Constraints                 Required  Default                Notes
  ==========================================================================================  ======  =========  ==========================  ========  =====================  =======================================================
  ``SystemIdentifier``                                                                        id                                             Yes                              Unique identifier
  ``VehicleType/BatteryElectricVehicle/Battery/BatteryType``                                  string             Li-ion                      No        Li-ion                 EV battery type
  ``VehicleType/BatteryElectricVehicle/Battery/NominalCapacity[Units="kWh" or "Ah"]/Value``   double  kWh or Ah  >= 0                        No        See [#ev_nomcap]_      Nominal (total) capacity
  ``VehicleType/BatteryElectricVehicle/Battery/UsableCapacity[Units="kWh" or "Ah"]/Value``    double  kWh or Ah  >= 0, < NominalCapacity     No        0.8 * NominalCapacity  Usable capacity
  ``VehicleType/BatteryElectricVehicle/Battery/NominalVoltage``                               double  V          >= 0                        No        50                     Nominal voltage
  ``VehicleType/BatteryElectricVehicle/FractionChargedLocation[Location="Home"]/Percentage``  double  frac       >= 0, <= 1                  No        See [#ev_chargeloc]_   Fraction of EV charging energy provided by home charger
  ``VehicleType/BatteryElectricVehicle/ConnectedCharger``                                     idref              ``ElectricVehicleCharger``  No        See [#ev_charger]_     ID of connected EV charger
  ``VehicleType/BatteryElectricVehicle/extension/UsageMultiplier``                            double             >= 0                        No        1.0                    Multiplier on energy use
  ``VehicleType/BatteryElectricVehicle/extension/WeekdayScheduleFractions``                   array                                          No        See [#ev_sch]_         24 comma-separated weekday fractions, starting with 12-1 AM
  ``VehicleType/BatteryElectricVehicle/extension/WeekendScheduleFractions``                   array                                          No        See [#ev_sch]_         24 comma-separated weekend fractions, starting with 12-1 AM
  ``VehicleType/BatteryElectricVehicle/extension/DailyScheduleMultipliers``                   array                                          No        See [#ev_sch]_         7 comma-separated daily multipliers, starting with Sunday
  ``VehicleType/BatteryElectricVehicle/extension/MonthlyScheduleMultipliers``                 array                                          No        See [#ev_sch]_         12 comma-separated monthly multipliers, starting with January
  ``MilesDrivenPerYear``                                                                      double  miles      >= 0                        No        See [#ev_miles]_       Number of miles driven per year
  ``HoursDrivenPerWeek``                                                                      double  hours      >= 0                        No        See [#ev_hours]_       Number of hours driven per week
  ``FuelEconomyCombined[Units="kWh/mile" or "mile/kWh" or "mpge"]/Value``                     double             > 0                         No        See [#ev_mile]_        The vehicle combined city and highway fuel economy
  ==========================================================================================  ======  =========  ==========================  ========  =====================  =======================================================

  .. [#ev_nomcap] If NominalCapacity not provided, defaults to UsableCapacity / 0.8 if UsableCapacity provided, else 63 kWh per `2022 Autonomie release <https://vms.taps.anl.gov/tools/autonomie/>`_.
  .. [#ev_chargeloc] If FractionChargedLocation[Location="Home"] not provided, defaults to 0.8 per `Levelized Cost of Charging Electric Vehicles in the United States <https://www.sciencedirect.com/science/article/pii/S2542435120302312?via%3Dihub#bib28>`_.
  .. [#ev_charger] If ConnectedCharger not provided, home electric vehicle charging will not be modeled.
  .. [#ev_sch] If not provided (and :ref:`schedules_detailed` not used), then :ref:`schedules_default` are used.
  .. [#ev_miles] If MilesDrivenPerYear not provided, defaults to HoursDrivenPerWeek * 11000 / 9.6, else 11000 miles per `2017 National Household Travel Survey data <https://nhts.ornl.gov/>`_.
  .. [#ev_hours] If HoursDrivenPerWeek not provided, defaults to MilesDrivenPerYear * 9.6 / 11000, else 9.6 hours/week per `2017 National Household Travel Survey data <https://nhts.ornl.gov/>`_.
  .. [#ev_mile] If FuelEconomyCombined not provided, defaults to 0.22 kWh/mile per `2022 Autonomie release <https://vms.taps.anl.gov/tools/autonomie/>`_.

 .. note::

  Only EV charging that occurs at the home is modeled; charging that occurs at, e.g., work or public chargers is not captured.

  If a PlugLoadType for "electric vehicle charging" is also specified, then a warning will be provided and the EV charging plug load will take precedence.

  The effective discharge power is calculated using the vehicle ``FuelEconomyCombined``, ``MilesDrivenPerYear``, and the schedule.
  The discharge power is further influenced by the ambient temperature during simulation, and encompasses losses due to battery conditioning, vehicle conditioning, and charging losses.

HPXML Electric Vehicle Chargers
*******************************

Each electric vehicle charger is entered as a ``/HPXML/Building/BuildingDetails/Systems/ElectricVehicleChargers/ElectricVehicleCharger``.

  ====================  =======  =====  ===========  ========  =======================  ====================
  Element               Type     Units  Constraints  Required  Default                  Notes
  ====================  =======  =====  ===========  ========  =======================  ====================
  ``SystemIdentifier``  id                           Yes                                Unique identifier
  ``ChargingLevel``     integer         >= 1, <= 3   No        See [#evcharger_level]_  Charger power level
  ``ChargingPower``     double   W      > 0          No        See [#evcharger_power]_  Charger power output
  ====================  =======  =====  ===========  ========  =======================  ====================

  .. [#evcharger_level] If neither ChargingLevel nor ChargingPower provided, defaults to level 2.
  .. [#evcharger_power] If ChargingPower not provided, defaults to 1600 W if a level 1 charger, otherwise 5690 W per `EV Watts Public Database <https://www.osti.gov/biblio/1970735>`_.

HPXML Generators
****************

Each generator that provides on-site power is entered as a ``/HPXML/Building/BuildingDetails/Systems/extension/Generators/Generator``.
If not entered, the simulation will not include generators.

  ==========================  =======  =======  ===========================  ==========================  =======  =========================================
  Element                     Type     Units    Constraints                  Required                    Default  Notes
  ==========================  =======  =======  ===========================  ==========================  =======  =========================================
  ``SystemIdentifier``        id                                             Yes                                  Unique identifier
  ``IsSharedSystem``          boolean                                        No                          false    Whether it serves multiple dwelling units
  ``FuelType``                string            See [#generator_fueltype]_   Yes                                  Fuel type
  ``AnnualConsumptionkBtu``   double   kBtu/yr  > 0                          Yes                                  Annual fuel consumed
  ``AnnualOutputkWh``         double   kWh/yr   > 0 [#generator_annualkwh]_  Yes                                  Annual electricity produced
  ``NumberofBedroomsServed``  integer           > NumberofBedrooms           See [#generator_bedrooms]_           Number of bedrooms served
  ==========================  =======  =======  ===========================  ==========================  =======  =========================================

  .. [#generator_fueltype] FuelType choices are "natural gas", "fuel oil", "fuel oil 1", "fuel oil 2", "fuel oil 4", "fuel oil 5/6", "diesel", "propane", "kerosene", "coal", "coke", "bituminous coal", "anthracite coal", "wood", or "wood pellets".
  .. [#generator_annualkwh] AnnualOutputkWh must also be < AnnualConsumptionkBtu/3.412 (i.e., the generator must consume more energy than it produces).
  .. [#generator_bedrooms] NumberofBedroomsServed only required if IsSharedSystem is true.
                           Annual consumption and annual production will be apportioned to the dwelling unit using its number of bedrooms divided by the total number of bedrooms served by the generator per `ANSI/RESNET/ICC 301-2025 Section 402.2.9 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2.9>`_.

.. note::

  Generators will be modeled as operating continuously (24/7).

HPXML Appliances
----------------

Appliances entered in ``/HPXML/Building/BuildingDetails/Appliances``.

HPXML Clothes Washer
********************

A single clothes washer can be entered as a ``/HPXML/Building/BuildingDetails/Appliances/ClothesWasher``.
If not entered, the simulation will not include a clothes washer.
If a clothes washer is entered, a ``/HPXML/Building/BuildingDetails/Systems/WaterHeating/HotWaterDistribution`` must also be entered (see `HPXML Hot Water Distribution`_).

  ======================================================================  =======  ===========  =======================  =======================  ===================  ==============================================
  Element                                                                 Type     Units        Constraints              Required                 Default              Notes
  ======================================================================  =======  ===========  =======================  =======================  ===================  ==============================================
  ``SystemIdentifier``                                                    id                                             Yes                                           Unique identifier
  ``IsSharedAppliance``                                                   boolean                                        No                       false                Whether it serves multiple dwelling units [#washer_shared]_
  ``Location``                                                            string                See [#washer_loc]_       No                       conditioned space    Location
  ``IntegratedModifiedEnergyFactor`` or ``ModifiedEnergyFactor``          double   ft3/kWh/cyc  > 0                      No                       See [#washer_imef]_  Efficiency
  ``AttachedToWaterHeatingSystem`` or ``AttachedToHotWaterDistribution``  idref                 See [#washer_waterhtr]_  See [#washer_waterhtr]_                       ID of attached water heater or distribution system
  ``extension/UsageMultiplier``                                           double                >= 0                     No                       1.0                  Multiplier on energy & hot water usage
  ``extension/WeekdayScheduleFractions``                                  array                                          No                       See [#washer_sch]_   24 comma-separated weekday fractions, starting with 12-1 AM
  ``extension/WeekendScheduleFractions``                                  array                                          No                       See [#washer_sch]_   24 comma-separated weekend fractions, starting with 12-1 AM
  ``extension/DailyScheduleMultipliers``                                  array                                          No                       See [#washer_sch]_   7 comma-separated daily multipliers, starting with Sunday
  ``extension/MonthlyScheduleMultipliers``                                array                                          No                       See [#washer_sch]_   12 comma-separated monthly multipliers, starting with January
  ======================================================================  =======  ===========  =======================  =======================  ===================  ==============================================

  .. [#washer_shared] For example, a clothes washer in a shared laundry room of a MF building.
                      IsSharedAppliance can only be true if ResidentialFacilityType is "single-family attached" or "apartment unit".
  .. [#washer_loc] Location choices are "conditioned space", "basement - conditioned", "basement - unconditioned", "garage", "other housing unit", "other heated space", "other multifamily buffer space", or "other non-freezing space".
                   See :ref:`hpxml_locations` for descriptions.
  .. [#washer_imef] If neither IntegratedModifiedEnergyFactor nor ModifiedEnergyFactor provided, the following default values representing a standard clothes washer from 2006 will be used, based on `ANSI/RESNET/ICC 301-2025 Table 402.2.8.2.10 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2.8.2.10_Tbl402.2.8.2.10>`_:
                    IntegratedModifiedEnergyFactor = 1.0,
                    RatedAnnualkWh = 400,
                    LabelElectricRate = 0.12,
                    LabelGasRate = 1.09,
                    LabelAnnualGasCost = 27.0,
                    LabelUsage = 6,
                    Capacity = 3.0.
                    If ModifiedEnergyFactor (MEF) provided instead of IntegratedModifiedEnergyFactor (IMEF), it will be converted using the `Interpretation on ANSI/RESNET 301-2014 Clothes Washer IMEF <https://www.resnet.us/wp-content/uploads/No.-301-2014-08-sECTION-4.2.2.5.2.8-Clothes-Washers-Eq-4.2-6.pdf>`_:
                    IMEF = (MEF - 0.503) / 0.95.
                    IMEF may be found using the manufacturer’s data sheet, the `California Energy Commission Appliance Database <https://cacertappliances.energy.ca.gov/Pages/ApplianceSearch.aspx>`_, the `EPA ENERGY STAR website <https://www.energystar.gov/productfinder/>`_, or another reputable source.
  .. [#washer_waterhtr] AttachedToWaterHeatingSystem must reference a ``WaterHeatingSystem``; AttachedToHotWaterDistribution must reference a ``HotWaterDistribution``.
                        AttachedToWaterHeatingSystem (or AttachedToHotWaterDistribution) only required if IsSharedAppliance is true.
  .. [#washer_sch] If not provided (and :ref:`schedules_detailed` not used), then :ref:`schedules_default` are used.

If IntegratedModifiedEnergyFactor or ModifiedEnergyFactor is provided, a complete set of EnergyGuide label information is entered in ``ClothesWasher``.

  ======================  ======  =======  ===========  ========  =======  ====================================
  Element                 Type    Units    Constraints  Required  Default  Notes
  ======================  ======  =======  ===========  ========  =======  ====================================
  ``RatedAnnualkWh``      double  kWh/yr   > 0          Yes                EnergyGuide label annual consumption
  ``LabelElectricRate``   double  $/kWh    > 0          Yes                EnergyGuide label electricity rate
  ``LabelGasRate``        double  $/therm  > 0          Yes                EnergyGuide label natural gas rate
  ``LabelAnnualGasCost``  double  $        > 0          Yes                EnergyGuide label annual gas cost
  ``LabelUsage``          double  cyc/wk   > 0          Yes                EnergyGuide label number of cycles
  ``Capacity``            double  ft3      > 0          Yes                Clothes washer volume
  ======================  ======  =======  ===========  ========  =======  ====================================

Clothes washer energy use and hot water use is calculated per `ANSI/RESNET/ICC 301-2025 Section 402.2.8.2.10 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2.8.2.10>`_, including `RESNET HERS Addendum 81 <https://www.resnet.us/wp-content/uploads/Addendum81_mcd1.1.27.pdf>`_ and `RESNET HERS Addendum 90f <https://www.resnet.us/wp-content/uploads/Addendum-90f-Service-Hot-Water.pdf>`_.
If NumberofResidents is provided, then the number of cycles from Equation 1 of `Estimating Daily Domestic Hot-Water Use in North American Homes <http://www.fsec.ucf.edu/en/publications/pdf/fsec-pf-464-15.pdf>`_ is substituted into the ANSI/RESNET/ICC 301 equations.

HPXML Clothes Dryer
*******************

A single clothes dryer can be entered as a ``/HPXML/Building/BuildingDetails/Appliances/ClothesDryer``.
If not entered, the simulation will not include a clothes dryer.
A clothes dryer can only be entered if a clothes washer is also entered (see `HPXML Clothes Washer`_).

  ============================================  =======  ======  ======================  ========  ======================  ==============================================
  Element                                       Type     Units   Constraints             Required  Default                 Notes
  ============================================  =======  ======  ======================  ========  ======================  ==============================================
  ``SystemIdentifier``                          id                                       Yes                               Unique identifier
  ``IsSharedAppliance``                         boolean                                  No        false                   Whether it serves multiple dwelling units [#dryer_shared]_
  ``Location``                                  string           See [#dryer_loc]_       No        conditioned space       Location
  ``FuelType``                                  string           See [#dryer_fueltype]_  Yes                               Fuel type
  ``DryingMethod``                              string           See [#dryer_drying]_    No        conventional            The method of drying clothes
  ``CombinedEnergyFactor`` or ``EnergyFactor``  double   lb/kWh  > 0                     No        See [#dryer_cef]_       Efficiency
  ``Vented``                                    boolean                                  No        See [#dryer_vented]_    Whether dryer is vented
  ``VentedFlowRate``                            double   cfm     >= 0                    No        100 [#dryer_ventflow]_  Exhaust flow rate during operation
  ``extension/UsageMultiplier``                 double           >= 0                    No        1.0                     Multiplier on energy use
  ``extension/WeekdayScheduleFractions``        array                                    No        See [#dryer_sch]_       24 comma-separated weekday fractions, starting with 12-1 AM
  ``extension/WeekendScheduleFractions``        array                                    No        See [#dryer_sch]_       24 comma-separated weekend fractions, starting with 12-1 AM
  ``extension/DailyScheduleMultipliers``        array                                    No        See [#dryer_sch]_       7 comma-separated daily multipliers, starting with Sunday
  ``extension/MonthlyScheduleMultipliers``      array                                    No        See [#dryer_sch]_       12 comma-separated monthly multipliers, starting with January
  ============================================  =======  ======  ======================  ========  ======================  ==============================================

  .. [#dryer_shared] For example, a clothes dryer in a shared laundry room of a MF building.
                     IsSharedAppliance can only be true if ResidentialFacilityType is "single-family attached" or "apartment unit".
  .. [#dryer_loc] Location choices are "conditioned space", "basement - conditioned", "basement - unconditioned", "garage", "other housing unit", "other heated space", "other multifamily buffer space", or "other non-freezing space".
                  See :ref:`hpxml_locations` for descriptions.
  .. [#dryer_fueltype] FuelType choices are "natural gas", "fuel oil", "fuel oil 1", "fuel oil 2", "fuel oil 4", "fuel oil 5/6", "diesel", "propane", "kerosene", "coal", "coke", "bituminous coal", "anthracite coal", "electricity", "wood", or "wood pellets".
  .. [#dryer_drying] DryingMethod choices are "conventional", "condensing", "heat pump", or "other".
  .. [#dryer_cef] If neither CombinedEnergyFactor nor EnergyFactor provided, the following default values representing a standard clothes dryer from 2006 will be used:
                  CombinedEnergyFactor = 3.01.
                  If EnergyFactor (EF) provided instead of CombinedEnergyFactor (CEF), it will be converted using the following equation based on the `Interpretation on ANSI/RESNET/ICC 301-2014 Clothes Dryer CEF <https://www.resnet.us/wp-content/uploads/No.-301-2014-10-Section-4.2.2.5.2.8-Clothes-Dryer-CEF-Rating.pdf>`_:
                  CEF = EF / 1.15.
                  CEF may be found using the manufacturer’s data sheet, the `California Energy Commission Appliance Database <https://cacertappliances.energy.ca.gov/Pages/ApplianceSearch.aspx>`_, the `EPA ENERGY STAR website <https://www.energystar.gov/productfinder/>`_, or another reputable source.
  .. [#dryer_vented] If Vented not provided, defaults to false if DryingMethod is "condensing" or "heat pump", otherwise true.
  .. [#dryer_ventflow] VentedFlowRate default based on the `2010 BAHSP <https://www1.eere.energy.gov/buildings/publications/pdfs/building_america/house_simulation.pdf>`_.
                       Only used (and defaulted) if Vented is true.
  .. [#dryer_sch] If not provided (and :ref:`schedules_detailed` not used), then :ref:`schedules_default` are used.

Clothes dryer energy use is calculated per `ANSI/RESNET/ICC 301-2025 Section 402.2.8.2.8 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2.8.2.8>`_, including `RESNET HERS Addendum 81 <https://www.resnet.us/wp-content/uploads/Addendum81_mcd1.1.27.pdf>`_ and `RESNET HERS Addendum 90f <https://www.resnet.us/wp-content/uploads/Addendum-90f-Service-Hot-Water.pdf>`_.

HPXML Dishwasher
****************

A single dishwasher can be entered as a ``/HPXML/Building/BuildingDetails/Appliances/Dishwasher``.
If not entered, the simulation will not include a dishwasher.

  ======================================================================  =======  ===========  =========================  =========================  ==========================  ==============================================
  Element                                                                 Type     Units        Constraints                Required                   Default                     Notes
  ======================================================================  =======  ===========  =========================  =========================  ==========================  ==============================================
  ``SystemIdentifier``                                                    id                                               Yes                                                    Unique identifier
  ``IsSharedAppliance``                                                   boolean                                          No                         false                       Whether it serves multiple dwelling units [#dishwash_shared]_
  ``Location``                                                            string                See [#dishwash_loc]_       No                         conditioned space           Location
  ``RatedAnnualkWh`` or ``EnergyFactor``                                  double   kWh/yr or #  > 0                        No                         See [#dishwash_annualkwh]_  EnergyGuide label consumption/efficiency
  ``AttachedToWaterHeatingSystem`` or ``AttachedToHotWaterDistribution``  idref                 See [#dishwash_waterhtr]_  See [#dishwash_waterhtr]_                              ID of attached water heater or distribution system
  ``extension/UsageMultiplier``                                           double                >= 0                       No                         1.0                         Multiplier on energy & hot water usage
  ``extension/WeekdayScheduleFractions``                                  array                                            No                         See [#dishwash_sch]_        24 comma-separated weekday fractions, starting with 12-1 AM
  ``extension/WeekendScheduleFractions``                                  array                                            No                         See [#dishwash_sch]_        24 comma-separated weekend fractions, starting with 12-1 AM
  ``extension/DailyScheduleMultipliers``                                  array                                            No                         See [#dishwash_sch]_        7 comma-separated daily multipliers, starting with Sunday
  ``extension/MonthlyScheduleMultipliers``                                array                                            No                         See [#dishwash_sch]_        12 comma-separated monthly multipliers, starting with January
  ======================================================================  =======  ===========  =========================  =========================  ==========================  ==============================================

  .. [#dishwash_shared] For example, a dishwasher in a shared mechanical room of a MF building.
                        IsSharedAppliance can only be true if ResidentialFacilityType is "single-family attached" or "apartment unit".
  .. [#dishwash_loc] Location choices are "conditioned space", "basement - conditioned", "basement - unconditioned", "garage", "other housing unit", "other heated space", "other multifamily buffer space", or "other non-freezing space".
                     See :ref:`hpxml_locations` for descriptions.
  .. [#dishwash_annualkwh] If neither RatedAnnualkWh nor EnergyFactor provided, the following default values representing a standard dishwasher from 2006 will be used, based on `ANSI/RESNET/ICC 301-2025 Table 402.2.8.2.9 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2.8.2.9_Tbl402.2.8.2.9>`_:
                           RatedAnnualkWh = 467,
                           LabelElectricRate = 0.12,
                           LabelGasRate = 1.09,
                           LabelAnnualGasCost = 33.12,
                           LabelUsage = 4,
                           PlaceSettingCapacity = 12.
                           If EnergyFactor (EF) provided instead of RatedAnnualkWh, it will be converted using the following equation based on `ANSI/RESNET/ICC 301-2014 <https://codes.iccsafe.org/content/document/843>`_:
                           RatedAnnualkWh = 215.0 / EF.
  .. [#dishwash_waterhtr] AttachedToWaterHeatingSystem must reference a ``WaterHeatingSystem``; AttachedToHotWaterDistribution must reference a ``HotWaterDistribution``.
                          AttachedToWaterHeatingSystem (or AttachedToHotWaterDistribution) only required if IsSharedAppliance is true.
  .. [#dishwash_sch] If not provided (and :ref:`schedules_detailed` not used), then :ref:`schedules_default` are used.

If the RatedAnnualkWh or EnergyFactor is provided, a complete set of EnergyGuide label information is entered in ``Dishwasher``.

  ========================  =======  =======  ===========  ========  =======  ==================================
  Element                   Type     Units    Constraints  Required  Default  Notes
  ========================  =======  =======  ===========  ========  =======  ==================================
  ``PlaceSettingCapacity``  integer  #        > 0          Yes                Number of place settings
  ``LabelElectricRate``     double   $/kWh    > 0          Yes                EnergyGuide label electricity rate
  ``LabelGasRate``          double   $/therm  > 0          Yes                EnergyGuide label natural gas rate
  ``LabelAnnualGasCost``    double   $        > 0          Yes                EnergyGuide label annual gas cost
  ``LabelUsage``            double   cyc/wk   > 0          Yes                EnergyGuide label number of cycles
  ========================  =======  =======  ===========  ========  =======  ==================================

Dishwasher energy use and hot water use is calculated per `ANSI/RESNET/ICC 301-2025 Section 402.2.8.2.9 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2.8.2.9>`_, including `RESNET HERS Addendum 81 <https://www.resnet.us/wp-content/uploads/Addendum81_mcd1.1.27.pdf>`_ and `RESNET HERS Addendum 90f <https://www.resnet.us/wp-content/uploads/Addendum-90f-Service-Hot-Water.pdf>`_.
If NumberofResidents is provided, then the number of cycles from Equation 3 of `Estimating Daily Domestic Hot-Water Use in North American Homes <http://www.fsec.ucf.edu/en/publications/pdf/fsec-pf-464-15.pdf>`_ is substituted into the ANSI/RESNET/ICC 301 equations.

HPXML Refrigerators
*******************

Each refrigerator can be entered as a ``/HPXML/Building/BuildingDetails/Appliances/Refrigerator``.
If not entered, the simulation will not include a refrigerator.

  =============================================  =======  ======  ==================  ======================  ========================  ======================================
  Element                                        Type     Units   Constraints         Required                Default                   Notes
  =============================================  =======  ======  ==================  ======================  ========================  ======================================
  ``SystemIdentifier``                           id                                   Yes                                               Unique identifier
  ``Location``                                   string           See [#fridge_loc]_  No                      See [#fridge_loc]_        Location
  ``RatedAnnualkWh``                             double   kWh/yr  > 0                 No                      See [#fridge_annualkwh]_  Annual consumption
  ``PrimaryIndicator``                           boolean                              See [#fridge_primary]_                            Primary refrigerator?
  ``extension/UsageMultiplier``                  double           >= 0                No                      1.0                       Multiplier on energy use
  ``extension/WeekdayScheduleFractions``         array            See [#fridge_sch]_  No                      See [#fridge_sch]_        24 comma-separated weekday fractions, starting with 12-1 AM
  ``extension/WeekendScheduleFractions``         array                                No                      See [#fridge_sch]_        24 comma-separated weekend fractions, starting with 12-1 AM
  ``extension/DailyScheduleMultipliers``         array                                No                      See [#fridge_sch]_        7 comma-separated daily multipliers, starting with Sunday
  ``extension/MonthlyScheduleMultipliers``       array                                No                      See [#fridge_sch]_        12 comma-separated monthly multipliers, starting with January
  ``extension/ConstantScheduleCoefficients``     array                                No                      See [#fridge_coef]_       24 comma-separated constant coefficients, starting with 12-1 AM
  ``extension/TemperatureScheduleCoefficients``  array                                No                      See [#fridge_coef]_       24 comma-separated temperature coefficients, starting with 12-1 AM
  =============================================  =======  ======  ==================  ======================  ========================  ======================================

  .. [#fridge_loc] Location choices are "conditioned space", "basement - conditioned", "basement - unconditioned", "garage", "other housing unit", "other heated space", "other multifamily buffer space", or "other non-freezing space".
                   See :ref:`hpxml_locations` for descriptions.
                   If Location not provided and is the *primary* refrigerator, defaults to "conditioned space".
                   If Location not provided and is a *secondary* refrigerator, defaults to the first present space type: "garage", "basement - unconditioned", "basement - conditioned", or "conditioned space".
  .. [#fridge_annualkwh] If RatedAnnualkWh not provided and is the *primary* refrigerator, it will be defaulted to represent a standard refrigerator from 2006 based on `ANSI/RESNET/ICC 301-2025 Table 402.2.8.1.1 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2.8.1.1_Tbl402.2.8.1.1>`_:
                         RatedAnnualkWh = 637.0 + 18.0 * NumberofBedrooms.
                         If RatedAnnualkWh not provided and is a *secondary* refrigerator, defaults to 243.6.
  .. [#fridge_primary] If multiple refrigerators are specified, there must be exactly one refrigerator described with PrimaryIndicator=true.
  .. [#fridge_sch] Either schedule fraction inputs (WeekdayScheduleFractions/WeekendScheduleFractions/DailyScheduleMultipliers/MonthlyScheduleMultipliers) or schedule coefficient inputs (ConstantScheduleCoefficients/TemperatureScheduleCoefficients) may be used, but not both.
                   If schedule fraction inputs not provided (and :ref:`schedules_detailed` not used), then :ref:`schedules_default` are used, but only if at least one schedule fraction input (WeekdayScheduleFractions/WeekendScheduleFractions/DailyScheduleMultipliers/MonthlyScheduleMultipliers) is provided; otherwise schedule coefficients are used by default.
  .. [#fridge_coef] If schedule coefficients not provided (and :ref:`schedules_detailed` or schedule fractions not used), then :ref:`schedules_default` are used.
                    Schedule coefficients are the default when no schedule inputs are provided.

.. note::

  Refrigerator energy use is affected by its ambient temperature when ConstantScheduleCoefficients and TemperatureScheduleCoefficients are used (the default), in which case hourly energy for refrigerators is determined per `ANSI/RESNET/ICC 301-2025 Equation 4-34 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2.8.2.10_Tbl402.2.8.2.10>`_.

HPXML Freezers
**************

Each standalone freezer can be entered as a ``/HPXML/Building/BuildingDetails/Appliances/Freezer``.
If not entered, the simulation will not include a standalone freezer.

  =============================================  ======  ======  ===================  ========  ===========================  ======================================
  Element                                        Type    Units   Constraints          Required  Default                      Notes
  =============================================  ======  ======  ===================  ========  ===========================  ======================================
  ``SystemIdentifier``                           id                                   Yes                                    Unique identifier
  ``Location``                                   string          See [#freezer_loc]_  No        See [#freezer_loc]_          Location
  ``RatedAnnualkWh``                             double  kWh/yr  > 0                  No        319.8 [#freezer_annualkwh]_  Annual consumption
  ``extension/UsageMultiplier``                  double          >= 0                 No        1.0                          Multiplier on energy use
  ``extension/WeekdayScheduleFractions``         array           See [#freezer_sch]_  No        See [#freezer_sch]_          24 comma-separated weekday fractions, starting with 12-1 AM
  ``extension/WeekendScheduleFractions``         array                                No        See [#freezer_sch]_          24 comma-separated weekend fractions, starting with 12-1 AM
  ``extension/DailyScheduleMultipliers``         array                                No        See [#freezer_sch]_          7 comma-separated daily multipliers, starting with Sunday
  ``extension/MonthlyScheduleMultipliers``       array                                No        See [#freezer_sch]_          12 comma-separated monthly multipliers, starting with January
  ``extension/ConstantScheduleCoefficients``     array                                No                                     24 comma-separated constant coefficients, starting with 12-1 AM
  ``extension/TemperatureScheduleCoefficients``  array                                No                                     24 comma-separated temperature coefficients, starting with 12-1 AM
  =============================================  ======  ======  ===================  ========  ===========================  ======================================

  .. [#freezer_loc] Location choices are "conditioned space", "basement - conditioned", "basement - unconditioned", "garage", "other housing unit", "other heated space", "other multifamily buffer space", or "other non-freezing space".
                    See :ref:`hpxml_locations` for descriptions.
                    If not provided, defaults to "garage" if present, otherwise "basement - unconditioned" if present, otherwise "basement - conditioned" if present, otherwise "conditioned space".
  .. [#freezer_annualkwh] RatedAnnualkWh default based on the `2010 BAHSP <https://www1.eere.energy.gov/buildings/publications/pdfs/building_america/house_simulation.pdf>`_.
  .. [#freezer_sch] Either schedule fraction inputs (WeekdayScheduleFractions/WeekendScheduleFractions/DailyScheduleMultipliers/MonthlyScheduleMultipliers) or schedule coefficient inputs (ConstantScheduleCoefficients/TemperatureScheduleCoefficients) may be used, but not both.
                    If schedule coefficient inputs are used, both ConstantScheduleCoefficients and TemperatureScheduleCoefficients must be provided.
                    If schedule fraction inputs not provided (and :ref:`schedules_detailed` or schedule coefficients not used), then :ref:`schedules_default` are used.

.. note::

  Freezer energy use is affected by its ambient temperature when ConstantScheduleCoefficients and TemperatureScheduleCoefficients are used, in which case hourly energy for freezers is determined per `ANSI/RESNET/ICC 301-2025 Equation 4-34 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2.8.2.10_Tbl402.2.8.2.10>`_.

.. _hpxml_dehumidifier:

HPXML Dehumidifier
******************

Each dehumidifier can be entered as a ``/HPXML/Building/BuildingDetails/Appliances/Dehumidifier``.
If not entered, the simulation will not include a dehumidifier.

  ==============================================  ======  ==========  =============================  ========  =======  ========================================
  Element                                         Type    Units       Constraints                    Required  Default  Notes
  ==============================================  ======  ==========  =============================  ========  =======  ========================================
  ``SystemIdentifier``                            id                                                 Yes                Unique identifier
  ``Type``                                        string              See [#dehum_type]_             Yes                Type of dehumidifier
  ``Location``                                    string              conditioned space              Yes                Location of dehumidifier
  ``Capacity``                                    double  pints/day   > 0                            Yes                Dehumidification capacity
  ``IntegratedEnergyFactor`` or ``EnergyFactor``  double  liters/kWh  > 0                            Yes                Rated efficiency
  ``DehumidistatSetpoint``                        double  frac        >= 0, <= 1 [#dehum_setpoint]_  Yes                Relative humidity setpoint
  ``FractionDehumidificationLoadServed``          double  frac        >= 0, <= 1 [#dehum_fracload]_  Yes                Fraction of dehumidification load served
  ==============================================  ======  ==========  =============================  ========  =======  ========================================

  .. [#dehum_type] Type choices are "portable" or "whole-home".
  .. [#dehum_setpoint] If multiple dehumidifiers are entered, they must all have the same setpoint or an error will be generated.
  .. [#dehum_fracload] The sum of all ``FractionDehumidificationLoadServed`` (across all Dehumidifiers) must be less than or equal to 1.

.. note::

  Dehumidifiers are currently modeled as located within conditioned space; the model is not suited for a dehumidifier in, e.g., a wet basement or crawlspace where there is significant moisture from the ground.
  Therefore the dehumidifier Location is currently restricted to "conditioned space".
  Like an HVAC system, the dehumidifier operates as needed to maintain the RH setpoint for the conditioned space.

HPXML Cooking Range/Oven
************************

A single cooking range can be entered as a ``/HPXML/Building/BuildingDetails/Appliances/CookingRange``.
If not entered, the simulation will not include a cooking range/oven.

  ========================================  =======  =====  ========================  ========  ===================  ======================================
  Element                                   Type     Units  Constraints               Required  Default              Notes
  ========================================  =======  =====  ========================  ========  ===================  ======================================
  ``SystemIdentifier``                      id                                        Yes                            Unique identifier
  ``Location``                              string          See [#cooking_loc]_       No        conditioned space    Location
  ``FuelType``                              string          See [#cooking_fueltype]_  Yes                            Fuel type
  ``IsInduction``                           boolean                                   No        false                Induction range?
  ``extension/UsageMultiplier``             double          >= 0                      No        1.0                  Multiplier on energy use
  ``extension/WeekdayScheduleFractions``    array                                     No        See [#cooking_sch]_  24 comma-separated weekday fractions, starting with 12-1 AM
  ``extension/WeekendScheduleFractions``    array                                     No        See [#cooking_sch]_  24 comma-separated weekend fractions, starting with 12-1 AM
  ``extension/DailyScheduleMultipliers``    array                                     No        See [#cooking_sch]_  7 comma-separated daily multipliers, starting with Sunday
  ``extension/MonthlyScheduleMultipliers``  array                                     No        See [#cooking_sch]_  12 comma-separated monthly multipliers, starting with January
  ========================================  =======  =====  ========================  ========  ===================  ======================================

  .. [#cooking_loc] Location choices are "conditioned space", "basement - conditioned", "basement - unconditioned", "garage", "other housing unit", "other heated space", "other multifamily buffer space", or "other non-freezing space".
                    See :ref:`hpxml_locations` for descriptions.
  .. [#cooking_fueltype] FuelType choices are "natural gas", "fuel oil", "fuel oil 1", "fuel oil 2", "fuel oil 4", "fuel oil 5/6", "diesel", "propane", "kerosene", "coal", "coke", "bituminous coal", "anthracite coal", "electricity", "wood", or "wood pellets".
  .. [#cooking_sch] If not provided (and :ref:`schedules_detailed` not used), then :ref:`schedules_default` are used.

If a cooking range is specified, a single oven is also entered as a ``/HPXML/Building/BuildingDetails/Appliances/Oven``.

  ====================  =======  =====  ===========  ========  =======  ================
  Element               Type     Units  Constraints  Required  Default  Notes
  ====================  =======  =====  ===========  ========  =======  ================
  ``SystemIdentifier``  id                           Yes                Unique identifier
  ``IsConvection``      boolean                      No        false    Convection oven?
  ====================  =======  =====  ===========  ========  =======  ================

Cooking range/oven energy use is calculated per `ANSI/RESNET/ICC 301-2025 Section 402.2.8.2.7 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2.8.2.7>`_.
If NumberofResidents provided, this will be adjusted using the equations from RECS in :ref:`building_occupancy`.

HPXML Lighting & Ceiling Fans
-----------------------------

Lighting and ceiling fans are entered in ``/HPXML/Building/BuildingDetails/Lighting``.

HPXML Lighting
**************

Lighting is described using multiple ``LightingGroup`` elements for each location (interior, exterior, or garage).
If no LightingGroup elements are provided for a given location (e.g., exterior), the simulation will not include that lighting use.

Lighting can be specified in one of two ways:

- :ref:`lighting_fractions`
- :ref:`lighting_annual_energy`

With either lighting specification, additional information can be entered in ``/HPXML/Building/BuildingDetails/Lighting``.

  ================================================  ======  =====  ===========  ========  ====================  ===============================================
  Element                                           Type    Units  Constraints  Required  Default               Notes
  ================================================  ======  =====  ===========  ========  ====================  ===============================================
  ``extension/InteriorUsageMultiplier``             double         >= 0         No        1.0                   Multiplier on interior lighting use
  ``extension/GarageUsageMultiplier``               double         >= 0         No        1.0                   Multiplier on garage lighting use
  ``extension/ExteriorUsageMultiplier``             double         >= 0         No        1.0                   Multiplier on exterior lighting use
  ``extension/InteriorWeekdayScheduleFractions``    array                       No        See [#lighting_sch]_  24 comma-separated interior weekday fractions, starting with 12-1 AM
  ``extension/InteriorWeekendScheduleFractions``    array                       No        See [#lighting_sch]_  24 comma-separated interior weekend fractions, starting with 12-1 AM
  ``extension/InteriorDailyScheduleMultipliers``    array                       No        See [#lighting_sch]_  7 comma-separated interior daily multipliers, starting with Sunday
  ``extension/InteriorMonthlyScheduleMultipliers``  array                       No        See [#lighting_sch]_  12 comma-separated interior monthly multipliers, starting with January
  ``extension/GarageWeekdayScheduleFractions``      array                       No        See [#lighting_sch]_  24 comma-separated garage weekday fractions, starting with 12-1 AM
  ``extension/GarageWeekendScheduleFractions``      array                       No        See [#lighting_sch]_  24 comma-separated garage weekend fractions, starting with 12-1 AM
  ``extension/GarageDailyScheduleMultipliers``      array                       No        See [#lighting_sch]_  7 comma-separated garage daily multipliers, starting with Sunday
  ``extension/GarageMonthlyScheduleMultipliers``    array                       No        See [#lighting_sch]_  12 comma-separated garage monthly multipliers, starting with January
  ``extension/ExteriorWeekdayScheduleFractions``    array                       No        See [#lighting_sch]_  24 comma-separated exterior weekday fractions, starting with 12-1 AM
  ``extension/ExteriorWeekendScheduleFractions``    array                       No        See [#lighting_sch]_  24 comma-separated exterior weekend fractions, starting with 12-1 AM
  ``extension/ExteriorDailyScheduleMultipliers``    array                       No        See [#lighting_sch]_  7 comma-separated exterior daily multipliers, starting with Sunday
  ``extension/ExteriorMonthlyScheduleMultipliers``  array                       No        See [#lighting_sch]_  12 comma-separated exterior monthly multipliers, starting with January
  ================================================  ======  =====  ===========  ========  ====================  ===============================================

  .. [#lighting_sch] If not provided (and :ref:`schedules_detailed` not used), then :ref:`schedules_default` are used.

.. _lighting_fractions:

Lighting Type Fractions
~~~~~~~~~~~~~~~~~~~~~~~

If specifying lighting type fractions, three ``/HPXML/Building/BuildingDetails/Lighting/LightingGroup`` elements (one for each possible ``LightingType``) are entered for each lighting location:

  =============================  =======  =====  =================================  ========  =======  ===========================================================================
  Element                        Type     Units  Constraints                        Required  Default  Notes
  =============================  =======  =====  =================================  ========  =======  ===========================================================================
  ``SystemIdentifier``           id                                                 Yes                Unique identifier
  ``LightingType``               element         See [#lightfrac_type]_             Yes                Lighting type
  ``Location``                   string          See [#lightfrac_loc]_              Yes                Lighting location
  ``FractionofUnitsInLocation``  double   frac   >= 0, <= 1 [#lightfrac_fraction]_  Yes                Fraction of light fixtures in the location with the specified lighting type
  =============================  =======  =====  =================================  ========  =======  ===========================================================================

  .. [#lightfrac_type] LightingType child element choices are ``LightEmittingDiode``, ``CompactFluorescent``, or ``FluorescentTube``.
  .. [#lightfrac_loc] Location choices are "interior", "garage", or "exterior".
                      Garage lighting is ignored if the building has no garage specified elsewhere.
  .. [#lightfrac_fraction] The sum of FractionofUnitsInLocation for a given Location (e.g., interior) must be less than or equal to 1.
                           If the fractions sum to less than 1, the remainder is assumed to be incandescent lighting.

  Interior, exterior, and garage lighting energy use is calculated per `ANSI/RESNET/ICC 301-2025 Sections 402.2.8.2.2-4 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2.8.2.2>`_.
  If NumberofResidents is provided and zero (i.e., the dwelling unit is unoccupied), no lighting energy use will be modeled.

.. _lighting_annual_energy:

Annual Energy Consumption
~~~~~~~~~~~~~~~~~~~~~~~~~

If specifying annual energy consumption, a single ``/HPXML/Building/BuildingDetails/Lighting/LightingGroup`` element is entered for each lighting location:

  ================================  ======  ======  ====================  ========  =======  ===================
  Element                           Type    Units   Constraints           Required  Default  Notes
  ================================  ======  ======  ====================  ========  =======  ===================
  ``SystemIdentifier``              id                                    Yes                Unique identifier
  ``Location``                      string          See [#lightkwh_loc]_  Yes                Lighting location
  ``Load[Units="kWh/year"]/Value``  double  kWh/yr  >= 0                  Yes                Lighting energy use
  ================================  ======  ======  ====================  ========  =======  ===================

  .. [#lightkwh_loc] Location choices are "interior", "garage", or "exterior".
                     Garage lighting is ignored if the building has no garage specified elsewhere.

Exterior Holiday Lighting
~~~~~~~~~~~~~~~~~~~~~~~~~

If exterior holiday lighting is specified, additional information is entered in ``/HPXML/Building/BuildingDetails/Lighting/extension/ExteriorHolidayLighting``.

  ===============================  =======  =======  ===========  ========  ====================  ============================================
  Element                          Type     Units    Constraints  Required  Default               Notes
  ===============================  =======  =======  ===========  ========  ====================  ============================================
  ``Load[Units="kWh/day"]/Value``  double   kWh/day  >= 0         No        See [#holiday_load]_  Holiday lighting energy use per day
  ``PeriodBeginMonth``             integer           >= 1, <= 12  No        11 (November)         Holiday lighting start date [#holiday_begin]_
  ``PeriodBeginDayOfMonth``        integer           >= 1, <= 31  No        24                    Holiday lighting start date
  ``PeriodEndMonth``               integer           >= 1, <= 12  No        1 (January)           Holiday lighting end date
  ``PeriodEndDayOfMonth``          integer           >= 1, <= 31  No        6                     Holiday lighting end date
  ``WeekdayScheduleFractions``     array                          No        See [#holiday_sch]_   24 comma-separated holiday weekday fractions, starting with 12-1 AM
  ``WeekendScheduleFractions``     array                          No        See [#holiday_sch]_   24 comma-separated holiday weekend fractions, starting with 12-1 AM
  ``DailyScheduleMultipliers``     array                          No        See [#holiday_sch]_   7 comma-separated holiday daily multipliers, starting with Sunday
  ``MonthlyScheduleMultipliers``   array                          No        See [#holiday_sch]_   12 comma-separated holiday monthly multipliers, starting with January [#holiday_monthly]_
  ===============================  =======  =======  ===========  ========  ====================  ============================================

  .. [#holiday_load] If Value not provided, defaults to 1.1 kWh/day for single-family detached and 0.55 kWh/day for others.
                     If NumberofResidents is provided and zero (i.e., the dwelling unit is unoccupied), defaults to 0.
  .. [#holiday_begin] If :ref:`schedules_detailed` include a ``lighting_exterior_holiday`` column, the period is not used; holiday lighting is on whenever the column is non-zero.
                      Annual holiday lighting energy is then Value * the number of days with non-zero values, distributed according to the schedule.
  .. [#holiday_sch] If not provided (and :ref:`schedules_detailed` not used), then :ref:`schedules_default` are used.
  .. [#holiday_monthly] Monthly multipliers only apply between the holiday lighting period begin/end dates; e.g., with the default period, only the November, December, and January values are used.

HPXML Ceiling Fans
******************

A single ceiling fan can be entered as a ``/HPXML/Building/BuildingDetails/Lighting/CeilingFan``; use ``Count`` to describe multiple similar ceiling fans.
If not entered, the simulation will not include a ceiling fan.

  ===================================================================  =======  ==========  ===========  ========  =======================  ==============================
  Element                                                              Type     Units       Constraints  Required  Default                  Notes
  ===================================================================  =======  ==========  ===========  ========  =======================  ==============================
  ``SystemIdentifier``                                                 id                                Yes                                Unique identifier
  ``Airflow[FanSpeed="medium"]/Efficiency`` and/or ``LabelEnergyUse``  double   cfm/W or W  > 0          No        See [#ceilfan_eff]_      Efficiency at medium speed or EnergyGuide label average energy use
  ``Count``                                                            integer              > 0          No        See [#ceilfan_count]_    Number of similar ceiling fans
  ``extension/WeekdayScheduleFractions``                               array                             No        See [#ceilfan_daysch]_   24 comma-separated weekday fractions, starting with 12-1 AM
  ``extension/WeekendScheduleFractions``                               array                             No        See [#ceilfan_daysch]_   24 comma-separated weekend fractions, starting with 12-1 AM
  ``extension/DailyScheduleMultipliers``                               array                             No        See [#ceilfan_daysch]_   7 comma-separated daily multipliers, starting with Sunday
  ``extension/MonthlyScheduleMultipliers``                             array                             No        See [#ceilfan_mnthsch]_  12 comma-separated monthly multipliers, starting with January
  ===================================================================  =======  ==========  ===========  ========  =======================  ==============================

  .. [#ceilfan_eff] If Efficiency and LabelEnergyUse not provided, LabelEnergyUse defaults to 42.6 W based on `ANSI/RESNET/ICC 301-2025 Section 402.3.8.2.12 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.3.8.2.12>`_.
                    If both are provided, LabelEnergyUse will be used in the model.
  .. [#ceilfan_count] If Count not provided, defaults to NumberofBedrooms + 1 based on `ANSI/RESNET/ICC 301-2025 Section 402.3.8.2.12 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.3.8.2.12>`_.
  .. [#ceilfan_daysch] If not provided (and :ref:`schedules_detailed` not used), then :ref:`schedules_default` are used.
  .. [#ceilfan_mnthsch] If not provided (and :ref:`schedules_detailed` not used), defaults based on monthly average outdoor temperatures per `ANSI/RESNET/ICC 301-2025 Section 402.3.8.2.12 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.3.8.2.12>`_.

Ceiling fan energy use is calculated per `ANSI/RESNET/ICC 301-2025 Section 402.3.8.2.12 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.3.8.2.12>`_.

.. note::

  A reduced cooling setpoint can be specified for hours when ceiling fans are operating.
  See :ref:`hvac_control` for more information.

HPXML Pools & Permanent Spas
----------------------------

HPXML Pools
***********

A single pool can be entered as a ``/HPXML/Building/BuildingDetails/Pools/Pool``.
If not entered, the simulation will not include a pool.

  ====================  ======  =====  =================  ========  =======  =================
  Element               Type    Units  Constraints        Required  Default  Notes
  ====================  ======  =====  =================  ========  =======  =================
  ``SystemIdentifier``  id                                Yes                Unique identifier
  ``Type``              string         See [#pool_type]_  Yes                Pool type
  ====================  ======  =====  =================  ========  =======  =================

  .. [#pool_type] Type choices are "in ground", "on ground", "above ground", "other", "unknown", or "not present".
                  If "not present" is entered, the simulation will not include a pool.
                  Any other value entered will indicate the presence of a pool; the specific value chosen does not affect the energy model.

Pool Pump
~~~~~~~~~

If a pool is specified, a single pool pump can be entered as a ``Pool/Pumps/Pump``.
If not entered, the simulation will not include a pool pump.

  ========================================  ======  ======  =====================  ========  =====================  ======================================
  Element                                   Type    Units   Constraints            Required  Default                Notes
  ========================================  ======  ======  =====================  ========  =====================  ======================================
  ``SystemIdentifier``                      id                                     Yes                              Unique identifier
  ``Type``                                  string          See [#poolpump_type]_  Yes                              Pool pump type
  ``Load[Units="kWh/year"]/Value``          double  kWh/yr  >= 0                   No        See [#poolpump_load]_  Pool pump energy use
  ``extension/UsageMultiplier``             double          >= 0                   No        1.0                    Multiplier on pool pump energy use
  ``extension/WeekdayScheduleFractions``    array                                  No        See [#poolpump_sch]_   24 comma-separated weekday fractions, starting with 12-1 AM
  ``extension/WeekendScheduleFractions``    array                                  No        See [#poolpump_sch]_   24 comma-separated weekend fractions, starting with 12-1 AM
  ``extension/DailyScheduleMultipliers``    array                                  No        See [#poolpump_sch]_   7 comma-separated daily multipliers, starting with Sunday
  ``extension/MonthlyScheduleMultipliers``  array                                  No        See [#poolpump_sch]_   12 comma-separated monthly multipliers, starting with January
  ========================================  ======  ======  =====================  ========  =====================  ======================================

  .. [#poolpump_type] Type choices are "single speed", "multi speed", "variable speed", "variable flow", "other", "unknown", or "not present".
                      If "not present" is entered, the simulation will not include a pool pump.
                      Any other value entered will indicate the presence of a pool pump; the specific value chosen does not affect the energy model.
  .. [#poolpump_load] If Value not provided, defaults based on the `2010 BAHSP <https://www1.eere.energy.gov/buildings/publications/pdfs/building_america/house_simulation.pdf>`_: 158.6 / 0.070 * (0.5 + 0.25 * NumberofBedrooms / 3 + 0.25 * ConditionedFloorArea / 1920).
                      If NumberofResidents is provided and not zero, this value will be adjusted using the equations from RECS in :ref:`building_occupancy`.
                      If NumberofResidents is provided and zero (i.e., the dwelling unit is unoccupied), the default value will be assigned zero.
  .. [#poolpump_sch] If not provided (and :ref:`schedules_detailed` not used), then :ref:`schedules_default` are used.

Pool Heater
~~~~~~~~~~~

If a pool is specified, a pool heater can be entered as a ``Pool/Heater``.
If not entered, the simulation will not include a pool heater.

  ================================================  ======  ==================  ====================  ========  ====================  ======================================
  Element                                           Type    Units               Constraints           Required  Default               Notes
  ================================================  ======  ==================  ====================  ========  ====================  ======================================
  ``SystemIdentifier``                              id                                                Yes                             Unique identifier
  ``Type``                                          string                      See [#poolhtr_type]_  Yes                             Pool heater type
  ``Load[Units="kWh/year" or "therm/year"]/Value``  double  kWh/yr or therm/yr  >= 0                  No        See [#poolhtr_year]_  Pool heater energy use
  ``extension/UsageMultiplier``                     double                      >= 0                  No        1.0                   Multiplier on pool heater energy use
  ``extension/WeekdayScheduleFractions``            array                                             No        See [#poolhtr_sch]_   24 comma-separated weekday fractions, starting with 12-1 AM
  ``extension/WeekendScheduleFractions``            array                                             No        See [#poolhtr_sch]_   24 comma-separated weekend fractions, starting with 12-1 AM
  ``extension/DailyScheduleMultipliers``            array                                             No        See [#poolhtr_sch]_   7 comma-separated daily multipliers, starting with Sunday
  ``extension/MonthlyScheduleMultipliers``          array                                             No        See [#poolhtr_sch]_   12 comma-separated monthly multipliers, starting with January
  ================================================  ======  ==================  ====================  ========  ====================  ======================================

  .. [#poolhtr_type] Type choices are "not present", "gas fired", "electric resistance", or "heat pump".
                     If "not present" is entered, the simulation will not include a pool heater.
                     Any other value entered will indicate the presence of a pool heater; the specific value chosen affects only the default kWh/year and therm/year values as described below.
  .. [#poolhtr_year] If Value not provided, defaults as follows:

                     \- **gas fired [therm/year]**: 3.0 / 0.014 * (0.5 + 0.25 * NumberofBedrooms / 3 + 0.25 * ConditionedFloorArea / 1920) (based on the `2010 BAHSP <https://www1.eere.energy.gov/buildings/publications/pdfs/building_america/house_simulation.pdf>`_)

                     \- **electric resistance [kWh/year]**: 8.3 / 0.004 * (0.5 + 0.25 * NumberofBedrooms / 3 + 0.25 * ConditionedFloorArea / 1920) (based on the `2010 BAHSP <https://www1.eere.energy.gov/buildings/publications/pdfs/building_america/house_simulation.pdf>`_)

                     \- **heat pump [kWh/year]**: (electric resistance [kWh/year]) / 5.0 (based on an average COP of 5 from `Energy Saver <https://www.energy.gov/energysaver/heat-pump-swimming-pool-heaters>`_)

                     If NumberofResidents is provided and not zero, this value will be adjusted using the equations from RECS in :ref:`building_occupancy`.
                     If NumberofResidents is provided and zero (i.e., the dwelling unit is unoccupied), the default value will be assigned zero.

  .. [#poolhtr_sch] If not provided (and :ref:`schedules_detailed` not used), then :ref:`schedules_default` are used.

HPXML Permanent Spas
********************

A single permanent spa can be entered as a ``/HPXML/Building/BuildingDetails/Spas/PermanentSpa``.
If not entered, the simulation will not include a permanent spa.

  ====================  ======  =====  ================  ========  =======  =================
  Element               Type    Units  Constraints       Required  Default  Notes
  ====================  ======  =====  ================  ========  =======  =================
  ``SystemIdentifier``  id                               Yes                Unique identifier
  ``Type``              string         See [#spa_type]_  Yes                Permanent spa type
  ====================  ======  =====  ================  ========  =======  =================

  .. [#spa_type] Type choices are "in ground", "on ground", "above ground", "other", "unknown", or "not present".
                 If "not present" is entered, the simulation will not include a permanent spa.
                 Any other value entered will indicate the presence of a permanent spa; the specific value chosen does not affect the energy model.

Permanent Spa Pump
~~~~~~~~~~~~~~~~~~

If a permanent spa is specified, a single permanent spa pump can be entered as a ``PermanentSpa/Pumps/Pump``.
If not entered, the simulation will not include a permanent spa pump.

  ========================================  ======  ======  ====================  ========  ====================  ======================================
  Element                                   Type    Units   Constraints           Required  Default               Notes
  ========================================  ======  ======  ====================  ========  ====================  ======================================
  ``SystemIdentifier``                      id                                    Yes                             Unique identifier
  ``Type``                                  string          See [#spapump_type]_  Yes                             Permanent spa pump type
  ``Load[Units="kWh/year"]/Value``          double  kWh/yr  >= 0                  No        See [#spapump_load]_  Permanent spa pump energy use
  ``extension/UsageMultiplier``             double          >= 0                  No        1.0                   Multiplier on permanent spa pump energy use
  ``extension/WeekdayScheduleFractions``    array                                 No        See [#spapump_sch]_   24 comma-separated weekday fractions, starting with 12-1 AM
  ``extension/WeekendScheduleFractions``    array                                 No        See [#spapump_sch]_   24 comma-separated weekend fractions, starting with 12-1 AM
  ``extension/DailyScheduleMultipliers``    array                                 No        See [#spapump_sch]_   7 comma-separated daily multipliers, starting with Sunday
  ``extension/MonthlyScheduleMultipliers``  array                                 No        See [#spapump_sch]_   12 comma-separated monthly multipliers, starting with January
  ========================================  ======  ======  ====================  ========  ====================  ======================================

  .. [#spapump_type] Type choices are "single speed", "multi speed", "variable speed", "variable flow", "other", "unknown", or "not present".
                     If "not present" is entered, the simulation will not include a permanent spa pump.
                     Any other value entered will indicate the presence of a permanent spa pump; the specific value chosen does not affect the energy model.
  .. [#spapump_load] If Value not provided, defaults based on the `2010 BAHSP <https://www1.eere.energy.gov/buildings/publications/pdfs/building_america/house_simulation.pdf>`_: 59.5 / 0.059 * (0.5 + 0.25 * NumberofBedrooms / 3 + 0.25 * ConditionedFloorArea / 1920).
                     If NumberofResidents is provided and not zero, this value will be adjusted using the equations from RECS in :ref:`building_occupancy`.
                     If NumberofResidents is provided and zero (i.e., the dwelling unit is unoccupied), the default value will be assigned zero.
  .. [#spapump_sch] If not provided (and :ref:`schedules_detailed` not used), then :ref:`schedules_default` are used.

Permanent Spa Heater
~~~~~~~~~~~~~~~~~~~~

If a permanent spa is specified, a permanent spa heater can be entered as a ``PermanentSpa/Heater``.
If not entered, the simulation will not include a permanent spa heater.

  ================================================  ======  ==================  ===================  ========  ===================  =======================================
  Element                                           Type    Units               Constraints          Required  Default              Notes
  ================================================  ======  ==================  ===================  ========  ===================  =======================================
  ``SystemIdentifier``                              id                                               Yes                            Unique identifier
  ``Type``                                          string                      See [#spahtr_type]_  Yes                            Permanent spa heater type
  ``Load[Units="kWh/year" or "therm/year"]/Value``  double  kWh/yr or therm/yr  >= 0                 No        See [#spahtr_year]_  Permanent spa heater energy use
  ``extension/UsageMultiplier``                     double                      >= 0                 No        1.0                  Multiplier on permanent spa heater energy use
  ``extension/WeekdayScheduleFractions``            array                                            No        See [#spahtr_sch]_   24 comma-separated weekday fractions, starting with 12-1 AM
  ``extension/WeekendScheduleFractions``            array                                            No        See [#spahtr_sch]_   24 comma-separated weekend fractions, starting with 12-1 AM
  ``extension/DailyScheduleMultipliers``            array                                            No        See [#spahtr_sch]_   7 comma-separated daily multipliers, starting with Sunday
  ``extension/MonthlyScheduleMultipliers``          array                                            No        See [#spahtr_sch]_   12 comma-separated monthly multipliers, starting with January
  ================================================  ======  ==================  ===================  ========  ===================  =======================================

  .. [#spahtr_type] Type choices are "not present", "gas fired", "electric resistance", or "heat pump".
                    If "not present" is entered, the simulation will not include a permanent spa heater.
                    Any other value entered will indicate the presence of a permanent spa heater; the specific value chosen affects only the default kWh/year and therm/year values as described below.
  .. [#spahtr_year] If Value not provided, defaults as follows:

                    \- **gas fired [therm/year]**: 0.87 / 0.011 * (0.5 + 0.25 * NumberofBedrooms / 3 + 0.25 * ConditionedFloorArea / 1920) (based on the `2010 BAHSP <https://www1.eere.energy.gov/buildings/publications/pdfs/building_america/house_simulation.pdf>`_)

                    \- **electric resistance [kWh/year]**: 49.0 / 0.048 * (0.5 + 0.25 * NumberofBedrooms / 3 + 0.25 * ConditionedFloorArea / 1920) (based on the `2010 BAHSP <https://www1.eere.energy.gov/buildings/publications/pdfs/building_america/house_simulation.pdf>`_)

                    \- **heat pump [kWh/year]** = (electric resistance) / 5.0 (based on an average COP of 5 from `Energy Saver <https://www.energy.gov/energysaver/heat-pump-swimming-pool-heaters>`_)

                    If NumberofResidents is provided and not zero, this value will be adjusted using the equations from RECS in :ref:`building_occupancy`.
                    If NumberofResidents is provided and zero (i.e., the dwelling unit is unoccupied), the default value will be assigned zero.

  .. [#spahtr_sch] If not provided (and :ref:`schedules_detailed` not used), then :ref:`schedules_default` are used.

HPXML Misc Loads
----------------

Miscellaneous loads are entered in ``/HPXML/Building/BuildingDetails/MiscLoads``.

.. _plug_loads:

HPXML Plug Loads
****************

Each type of plug load can be entered as a ``/HPXML/Building/BuildingDetails/MiscLoads/PlugLoad``.

It is required to include miscellaneous plug loads (PlugLoadType="other"), which represents all residual plug loads not explicitly captured elsewhere.
It is common to include television plug loads (PlugLoadType="TV other"), which represents all television energy use in the home.
It is less common to include the other plug load types, as they are less frequently found in homes.
If not entered, the simulation will not include that type of plug load.

  ========================================  ======  ======  =================  ====================  =====================  ========================================================
  Element                                   Type    Units   Constraints        Required              Default                Notes
  ========================================  ======  ======  =================  ====================  =====================  ========================================================
  ``SystemIdentifier``                      id                                 Yes                                          Unique identifier
  ``PlugLoadType``                          string          See [#plug_type]_  Yes                                          Type of plug load
  ``Load[Units="kWh/year"]/Value``          double  kWh/yr  >= 0               No                    See [#plug_load]_      Annual electricity consumption
  ``extension/FracSensible``                double          >= 0, <= 1         No                    See [#plug_fracsens]_  Fraction that is sensible heat gain to conditioned space
  ``extension/FracLatent``                  double          >= 0, <= 1         See [#plug_fraclat]_  See [#plug_fraclat]_   Fraction that is latent heat gain to conditioned space
  ``extension/UsageMultiplier``             double          >= 0               No                    1.0                    Multiplier on electricity use
  ``extension/WeekdayScheduleFractions``    array                              No                    See [#plug_sch]_       24 comma-separated weekday fractions, starting with 12-1 AM
  ``extension/WeekendScheduleFractions``    array                              No                    See [#plug_sch]_       24 comma-separated weekend fractions, starting with 12-1 AM
  ``extension/DailyScheduleMultipliers``    array                              No                    See [#plug_sch]_       7 comma-separated daily multipliers, starting with Sunday
  ``extension/MonthlyScheduleMultipliers``  array                              No                    See [#plug_sch]_       12 comma-separated monthly multipliers, starting with January
  ========================================  ======  ======  =================  ====================  =====================  ========================================================

  .. [#plug_type] PlugLoadType choices are "other", "TV other", "well pump", or "electric vehicle charging".
  .. [#plug_load] If Value not provided, defaults as follows when NumberofResidents is not provided:

                  \- **other**: 0.91 * ConditionedFloorArea (based on `ANSI/RESNET/ICC 301-2025 Table 402.2.8.1.1 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2.8.1.1_Tbl402.2.8.1.1>`_)

                  \- **TV other**: 413.0 + 69.0 * NumberofBedrooms (based on `ANSI/RESNET/ICC 301-2025 Table 402.2.8.1.1 <https://codes.iccsafe.org/content/RESNET3012025V1.0/chapter-4-energy-rating-calculation-procedures#RESNET3012025V1.0_Ch04_Sec402.2.8.1.1_Tbl402.2.8.1.1>`_)

                  \- **well pump**: 50.8 / 0.127 * (0.5 + 0.25 * NumberofBedrooms / 3 + 0.25 * ConditionedFloorArea / 1920) (based on the `2010 BAHSP <https://www1.eere.energy.gov/buildings/publications/pdfs/building_america/house_simulation.pdf>`_)

                  \- **electric vehicle charging**: 2390.1 (calculated using AnnualMiles * kWhPerMile * FractionChargedAtHome / (ChargerEfficiency * BatteryEfficiency) where AnnualMiles=11000, kWhPerMile=0.22, FractionChargedAtHome=0.8, ChargerEfficiency=0.9, and BatteryEfficiency=0.9). If this plug load type is specified, it will take precedence over an EV specified in :ref:`hpxml_vehicles`.

                  If NumberofResidents is provided and not zero, the following defaults are used instead:

                  \- **other** (single-family detached): 786.9 + 241.8 * NumberofResidents + 0.33 * ConditionedFloorArea (based on `RECS 2020 <https://www.eia.gov/consumption/residential/data/2020/>`_)

                  \- **other** (single-family attached): 654.9 + 206.5 * NumberofResidents + 0.21 * ConditionedFloorArea (based on `RECS 2020 <https://www.eia.gov/consumption/residential/data/2020/>`_)

                  \- **other** (apartment unit): 706.6 + 149.3 * NumberofResidents + 0.10 * ConditionedFloorArea (based on `RECS 2020 <https://www.eia.gov/consumption/residential/data/2020/>`_)

                  \- **other** (manufactured home): 1795.1 (based on `RECS 2020 <https://www.eia.gov/consumption/residential/data/2020/>`_)

                  \- **TV other** (single-family detached): 334.0 + 92.2 * NumberofResidents + 0.06 * ConditionedFloorArea (based on `RECS 2020 <https://www.eia.gov/consumption/residential/data/2020/>`_)

                  \- **TV other** (single-family attached): 283.9 + 80.1 * NumberofResidents + 0.07 * ConditionedFloorArea (based on `RECS 2020 <https://www.eia.gov/consumption/residential/data/2020/>`_)

                  \- **TV other** (apartment unit): 190.3 + 81.0 * NumberofResidents + 0.11 * ConditionedFloorArea (based on `RECS 2020 <https://www.eia.gov/consumption/residential/data/2020/>`_)

                  \- **TV other** (manufactured home): 99.9 + 129.6 * NumberofResidents + 0.21 * ConditionedFloorArea (based on `RECS 2020 <https://www.eia.gov/consumption/residential/data/2020/>`_)

                  \- **well pump**: Same as above, but this value will be adjusted using the equations from RECS in :ref:`building_occupancy`.

                  \- **electric vehicle charging**: Same as above

                  If NumberofResidents is provided and zero (i.e., the dwelling unit is unoccupied), the default value will be assigned zero.

  .. [#plug_fracsens] If FracSensible not provided, defaults as:

                      \- **other**: 0.855

                      \- **TV other**: 1.0

                      \- **well pump**: 0.0

                      \- **electric vehicle charging**: 0.0

                      The remaining fraction (i.e., 1.0 - FracSensible - FracLatent) must be >= 0 and is assumed to be heat gain outside conditioned space and thus lost.

  .. [#plug_fraclat] FracLatent only required if FracSensible is provided.
                     If not provided, defaults as:

                     \- **other**: 0.045

                     \- **TV other**: 0.0

                     \- **well pump**: 0.0

                     \- **electric vehicle charging**: 0.0

  .. [#plug_sch] If not provided (and :ref:`schedules_detailed` not used), then :ref:`schedules_default` are used.

.. _fuel_loads:

HPXML Fuel Loads
****************

Each fuel load can be entered as a ``/HPXML/Building/BuildingDetails/MiscLoads/FuelLoad``.

It is less common to include fuel load types, as they are less frequently found in homes.
If not entered, the simulation will not include that type of fuel load.

  ========================================  ======  ========  =========================  ========================  =========================  ========================================================
  Element                                   Type    Units     Constraints                Required                  Default                    Notes
  ========================================  ======  ========  =========================  ========================  =========================  ========================================================
  ``SystemIdentifier``                      id                                           Yes                                                  Unique identifier
  ``FuelLoadType``                          string            See [#fuelload_type]_      Yes                                                  Type of fuel load
  ``Load[Units="therm/year"]/Value``        double  therm/yr  >= 0                       No                        See [#fuelload_load]_      Annual fuel consumption
  ``FuelType``                              string            See [#fuelload_fueltype]_  Yes                                                  Fuel type
  ``extension/FracSensible``                double            >= 0, <= 1                 No                        See [#fuelload_fracsens]_  Fraction that is sensible heat gain to conditioned space
  ``extension/FracLatent``                  double            >= 0, <= 1                 See [#fuelload_fraclat]_  See [#fuelload_fraclat]_   Fraction that is latent heat gain to conditioned space
  ``extension/UsageMultiplier``             double            >= 0                       No                        1.0                        Multiplier on fuel use
  ``extension/WeekdayScheduleFractions``    array                                        No                        See [#fuelload_sch]_       24 comma-separated weekday fractions, starting with 12-1 AM
  ``extension/WeekendScheduleFractions``    array                                        No                        See [#fuelload_sch]_       24 comma-separated weekend fractions, starting with 12-1 AM
  ``extension/DailyScheduleMultipliers``    array                                        No                        See [#fuelload_sch]_       7 comma-separated daily multipliers, starting with Sunday
  ``extension/MonthlyScheduleMultipliers``  array                                        No                        See [#fuelload_sch]_       12 comma-separated monthly multipliers, starting with January
  ========================================  ======  ========  =========================  ========================  =========================  ========================================================

  .. [#fuelload_type] FuelLoadType choices are "grill", "fireplace", or "lighting".
  .. [#fuelload_load] If Value not provided, calculated based on the `2010 BAHSP <https://www1.eere.energy.gov/buildings/publications/pdfs/building_america/house_simulation.pdf>`_:

                      \- **grill**: 0.87 / 0.029 * (0.5 + 0.25 * NumberofBedrooms / 3 + 0.25 * ConditionedFloorArea / 1920)

                      \- **fireplace**: 1.95 / 0.032 * (0.5 + 0.25 * NumberofBedrooms / 3 + 0.25 * ConditionedFloorArea / 1920)

                      \- **lighting**: 0.22 / 0.012 * (0.5 + 0.25 * NumberofBedrooms / 3 + 0.25 * ConditionedFloorArea / 1920)

                      If NumberofResidents is provided and not zero, this value will be adjusted using the equations from RECS in :ref:`building_occupancy`.
                      If NumberofResidents is provided and zero (i.e., the dwelling unit is unoccupied), the default value will be assigned zero.

  .. [#fuelload_fueltype] FuelType choices are "natural gas", "fuel oil", "fuel oil 1", "fuel oil 2", "fuel oil 4", "fuel oil 5/6", "diesel", "propane", "kerosene", "coal", "coke", "bituminous coal", "anthracite coal", "wood", or "wood pellets".
  .. [#fuelload_fracsens] If FracSensible not provided, defaults to 0.5 for fireplace and 0.0 for all other types.
                          The remaining fraction (i.e., 1.0 - FracSensible - FracLatent) must be >= 0 and is assumed to be heat gain outside conditioned space and thus lost.
  .. [#fuelload_fraclat] FracLatent only required if FracSensible is provided.
                         If not provided, defaults to 0.1 for fireplace and 0.0 for all other types.
  .. [#fuelload_sch] If not provided (and :ref:`schedules_detailed` not used), then :ref:`schedules_default` are used.

.. _hpxml_locations:

Locations
---------

The various locations used in an HPXML file are defined as follows:

  ==============================  ===============================================================  =========================================================  =================
  Value                           Description                                                      Temperature                                                Building Type
  ==============================  ===============================================================  =========================================================  =================
  outside                         Ambient environment                                              Weather data                                               Any
  ground                                                                                           EnergyPlus foundation model calculation                    Any
  conditioned space               Above-grade conditioned space maintained at setpoint             EnergyPlus thermal zone calculation                        Any
  attic - vented                                                                                   EnergyPlus thermal zone calculation                        Any
  attic - unvented                                                                                 EnergyPlus thermal zone calculation                        Any
  basement - conditioned          Below-grade conditioned space maintained at setpoint             EnergyPlus thermal zone calculation                        Any
  basement - unconditioned                                                                         EnergyPlus thermal zone calculation                        Any
  crawlspace - vented                                                                              EnergyPlus thermal zone calculation                        Any
  crawlspace - unvented           Use for a "conditioned" crawlspace too [#loc_crawlunv]_          EnergyPlus thermal zone calculation                        Any
  garage                          Unconditioned garage (not shared parking garage) [#loc_garage]_  EnergyPlus thermal zone calculation                        Any
  manufactured home underbelly    Underneath the belly, ambient environment                        Weather data                                               Manufactured only
  manufactured home belly         Within the belly                                                 Weighted avg of 85% conditioned space/15% outside          Manufactured only
  other housing unit              E.g., conditioned adjacent unit or conditioned corridor          Same as conditioned space                                  SFA/MF only
  other heated space              E.g., shared laundry/equipment space                             Avg of conditioned space/outside; min of heating setpoint  SFA/MF only
  other multifamily buffer space  E.g., enclosed unconditioned stairwell                           Avg of conditioned space/outside; min of 50F               SFA/MF only
  other non-freezing space        E.g., shared parking garage ceiling                              Floats with outside; minimum of 40F                        SFA/MF only
  other exterior                  Equipment outside (e.g., water heater or HVAC unit)              Weather data                                               Any
  exterior wall                   Ducts in exterior wall                                           Avg of conditioned space/outside                           Any
  under slab                      Ducts under slab (ground)                                        EnergyPlus foundation model calculation                    Any
  roof deck                       Ducts on roof deck (outside)                                     Weather data                                               Any
  ==============================  ===============================================================  =========================================================  =================

  .. [#loc_crawlunv] OpenStudio-HPXML does not model "conditioned" crawlspaces that actively maintain setpoint since that is unlikely to occur in practice.
                     Conditioned crawlspaces should be described as unvented crawlspaces, in which the crawlspace temperature will be calculated by EnergyPlus based on how well it's insulated.
                     If the crawlspace is well-insulated, its temperature will approach the above-grade conditioned space temperature.
  .. [#loc_garage] OpenStudio-HPXML does not model "conditioned" or "heated" garages.
                   Many conditioned garages are not conditioned 24/7, rather they are only conditioned for short periods when occupants are in them and turn on the space conditioning equipment, so it is best to assume an unconditioned garage.
                   However, if a garage was converted into livable space, then "conditioned space" should be used instead.

.. note::

  All conditioned space in a dwelling unit (i.e., "conditioned space" and "basement - conditioned") is modeled as a single thermal zone, in which a single air temperature/humidity is calculated for each timestep.

Defaults
--------

A large number of elements in the HPXML file are optional and can be defaulted.
Default values, equations, and logic are described throughout this documentation.

For example, suppose a HPXML file has a refrigerator defined as follows:

.. code-block:: XML

  <Refrigerator>
    <SystemIdentifier id='Refrigerator1'/>
  </Refrigerator>

Default values would be used for the refrigerator energy use, location, and schedule:

.. code-block:: XML

  <Refrigerator>
    <SystemIdentifier id='Refrigerator1'/>
    <Location dataSource='software'>conditioned space</Location>
    <RatedAnnualkWh dataSource='software'>691.0</RatedAnnualkWh>
    <PrimaryIndicator dataSource='software'>true</PrimaryIndicator>
    <extension>
      <UsageMultiplier dataSource='software'>1.0</UsageMultiplier>
      <ConstantScheduleCoefficients dataSource='software'>-0.487, -0.340, -0.370, -0.361, -0.515, -0.684, -0.471, -0.159, -0.079, -0.417, -0.411, -0.386, -0.240, -0.314, -0.160, -0.121, -0.469, -0.412, -0.091, 0.077, -0.118, -0.247, -0.445, -0.544</ConstantScheduleCoefficients>
      <TemperatureScheduleCoefficients dataSource='software'>0.019, 0.016, 0.017, 0.016, 0.018, 0.021, 0.019, 0.015, 0.015, 0.019, 0.018, 0.018, 0.016, 0.017, 0.015, 0.015, 0.020, 0.020, 0.017, 0.014, 0.016, 0.017, 0.019, 0.020</TemperatureScheduleCoefficients>
    </extension>
  </Refrigerator>

These defaults will be reflected in the EnergyPlus simulation results.

.. note::

  The OpenStudio-HPXML workflow generally treats missing *elements* differently than missing *values*.
  For example, if there is no ``Refrigerator`` element defined, the simulation will proceed without refrigerator energy use.
  On the other hand, if there is a ``Refrigerator`` element but with no values defined (i.e., no ``Location`` or ``RatedAnnualkWh``), it is assumed that a refrigerator exists but its properties are unknown, so they will be defaulted in the model.

See :ref:`hpxml_defaults` for information on how default values can be inspected.

Validating & Debugging
----------------------

When running HPXML files, errors may occur because:

#. An HPXML file provided is invalid (either relative to the HPXML schema or the EnergyPlus Use Case).
#. An unexpected EnergyPlus simulation error occurred.

If an error occurs, first look in the ``run.log`` for details.
If there are no errors in that log file, then the error may be in the EnergyPlus simulation -- see ``eplusout.err``.

Contact us if you can't figure out the cause of an error.
