// ============================================================================
// DIVING CLUB MANAGEMENT SYSTEM
// Member B — MongoDB Queries: Q4 (Incidents) & Q5 (Wildlife Aggregation)
// File: mongo/queries_B.js
// ============================================================================

const database = db.getSiblingDB("diving_club");

// ----------------------------------------------------------------------------
// Q4: Retrieve trip reports with non-empty incident_logs
// ----------------------------------------------------------------------------
print("\n=== Q4: Trip reports with incidents (count + sample 5) ===");
const incidentCount = database.trip_reports.countDocuments({
  "incident_logs.0": { $exists: true }
});
print("Total reports with incidents:", incidentCount);

const incidentSample = database.trip_reports.find(
  { "incident_logs.0": { $exists: true } },
  {
    _id: 0,
    report_id: 1,
    trip_id: 1,
    "site.name": 1,
    "instructor.full_name": 1,
    incident_logs: 1
  }
).limit(5).toArray();

printjson(incidentSample);

// ----------------------------------------------------------------------------
// Q5: Aggregation — Count wildlife sightings per site and species
// ----------------------------------------------------------------------------
print("\n=== Q5: Top 10 wildlife sightings by site and species ===");
const wildlifeStats = database.trip_reports.aggregate([
  { $unwind: "$wildlife_sightings" },
  {
    $group: {
      _id: {
        site_id: "$site.site_id",
        site_name: "$site.name",
        species: "$wildlife_sightings.species"
      },
      total_sightings: { $sum: 1 },
      total_individuals: { $sum: "$wildlife_sightings.count" },
      avg_depth_m: { $avg: "$wildlife_sightings.depth_m" }
    }
  },
  { $sort: { total_sightings: -1, total_individuals: -1 } },
  { $limit: 10 },
  {
    $project: {
      _id: 0,
      site_name: "$_id.site_name",
      species: "$_id.species",
      total_sightings: 1,
      total_individuals: 1,
      avg_depth_m: { $round: ["$avg_depth_m", 1] }
    }
  }
]).toArray();

printjson(wildlifeStats);