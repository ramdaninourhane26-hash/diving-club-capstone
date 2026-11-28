
// ============================================================================
// DIVING CLUB MANAGEMENT SYSTEM
// Member A — MongoDB Queries: Q1 (Site Reports),
// Q2 (Wildlife Search) & Q3 (Sea and Weather Conditions)
// File: mongo/queries_A.js
// ============================================================================

const database = db.getSiblingDB("diving_club");

// ----------------------------------------------------------------------------
// Q1: Retrieve diving reports for a specific site
// Uses index: { "site.site_id": 1 }
// ----------------------------------------------------------------------------

print("\n=== Q1: Diving reports for a specific site ===");

const selectedSiteId = 1;

const siteReports = database.trip_reports.find(
  { "site.site_id": selectedSiteId },
  {
    _id: 0,
    report_id: 1,
    trip_id: 1,
    trip_date: 1,
    trip_type: 1,
    "site.name": 1,
    "site.difficulty": 1,
    "instructor.full_name": 1,
    participants_summary: 1
  }
).sort({ trip_date: -1 }).limit(5).toArray();

print("Selected site ID:", selectedSiteId);
print("Number of reports returned:", siteReports.length);
printjson(siteReports);


// ----------------------------------------------------------------------------
// Q2: Search for reports containing a specific wildlife species
// Uses index: { "wildlife_sightings.species": 1 }
// ----------------------------------------------------------------------------

print("\n=== Q2: Wildlife species search ===");

const selectedSpecies = "Caretta caretta (Sea Turtle)";

const wildlifeReports = database.trip_reports.find(
  { "wildlife_sightings.species": selectedSpecies },
  {
    _id: 0,
    report_id: 1,
    trip_date: 1,
    "site.name": 1,
    wildlife_sightings: 1
  }
).limit(5).toArray();

print("Selected species:", selectedSpecies);
print("Number of reports returned:", wildlifeReports.length);
printjson(wildlifeReports);


// ----------------------------------------------------------------------------
// Q3: Find trips with good underwater visibility and warm water
// Uses compound index:
// { "sea_conditions.visibility_m": 1,
//   "sea_conditions.water_temperature_c": 1 }
// ----------------------------------------------------------------------------

print("\n=== Q3: Diving trips with favorable sea conditions ===");

const favorableConditions = database.trip_reports.find(
  {
    "sea_conditions.visibility_m": { $gte: 15 },
    "sea_conditions.water_temperature_c": { $gte: 20, $lte: 27 }
  },
  {
    _id: 0,
    report_id: 1,
    trip_date: 1,
    "site.name": 1,
    "sea_conditions.visibility_m": 1,
    "sea_conditions.water_temperature_c": 1,
    "sea_conditions.current": 1,
    "weather_observations.wind": 1,
    "weather_observations.sky": 1
  }
).limit(10).toArray();

print("Number of reports returned:", favorableConditions.length);
printjson(favorableConditions);


// ============================================================================
// END OF MEMBER A QUERIES
// ============================================================================
