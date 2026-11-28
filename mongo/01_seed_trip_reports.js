// ============================================================================
// DIVING CLUB MANAGEMENT SYSTEM
// Member B — MongoDB Seed: 10,000 trip_reports documents
// File: mongo/01_seed_trip_reports.js
// ============================================================================

const dbName = "diving_club";
const database = db.getSiblingDB(dbName);

database.trip_reports.drop();

const sites = [
  { site_id: 1, name: "Baie de Collo",     difficulty: "easy",     max_depth: 18 },
  { site_id: 2, name: "Récif de Stora",    difficulty: "moderate", max_depth: 25 },
  { site_id: 3, name: "Grotte de Jijel",   difficulty: "advanced", max_depth: 35 },
  { site_id: 4, name: "Épave d'El Kala",   difficulty: "advanced", max_depth: 42 },
  { site_id: 5, name: "Cap Carbon Béjaïa", difficulty: "moderate", max_depth: 30 },
  { site_id: 6, name: "Crique de Tipaza",  difficulty: "easy",     max_depth: 12 }
];

const instructors = [
  { instructor_id: 1, full_name: "Ahmed Benali",  level: "M1" },
  { instructor_id: 2, full_name: "Sara Mansouri", level: "M2" },
  { instructor_id: 3, full_name: "Yacine Haddad", level: "M1" },
  { instructor_id: 4, full_name: "Lina Boudiaf",  level: "M2" },
  { instructor_id: 5, full_name: "Karim Saadi",   level: "M1" }
];

const speciesPool = [
  "Octopus vulgaris", "Epinephelus marginatus (Grouper)", "Muraena helena (Moray Eel)",
  "Diplodus sargus (White Seabream)", "Caretta caretta (Sea Turtle)",
  "Posidonia oceanica", "Coris julis (Rainbow Wrasse)", "Spirographis spallanzanii",
  "Scorpaena scrofa (Scorpionfish)", "Chromis chromis (Damselfish)"
];

const currents = ["none", "mild", "moderate", "strong"];
const winds = ["calm", "light_breeze", "moderate_wind", "gusty"];
const skies = ["clear", "partly_cloudy", "overcast"];
const incidentTypes = [
  "mask_flooding", "mild_ear_equalization_delay", "low_air_early_ascent",
  "buoyancy_loss", "minor_jellyfish_sting", "regulator_freeflow"
];

const TOTAL_DOCS = 10000;
const BATCH_SIZE = 1000;
let batch = [];

for (let i = 1; i <= TOTAL_DOCS; i++) {
  const site = sites[i % sites.length];
  const instructor = instructors[i % instructors.length];
  const isTraining = i % 3 === 0;
  const tripType = isTraining ? "training" : "exploration";

  // Pick 2 to 4 distinct wildlife sightings
  const sightingCount = 2 + (i % 3);
  const sightings = [];
  for (let s = 0; s < sightingCount; s++) {
    const sp = speciesPool[(i + s * 3) % speciesPool.length];
    sightings.push({
      species: sp,
      count: 1 + ((i + s) % 8),
      depth_m: Math.min(site.max_depth, 4 + ((i + s * 5) % Math.max(6, site.max_depth - 4)))
    });
  }

  // Pick 2 to 5 participants (diver_id 1..20)
  const partCount = 2 + (i % 4);
  const participants = [];
  for (let p = 0; p < partCount; p++) {
    const diverId = 1 + ((i + p * 2) % 20);
    participants.push({
      diver_id: diverId,
      full_name: `Diver ${diverId}`,
      role: isTraining ? "student" : (p === 0 ? "certified_diver" : "tourist"),
      max_depth_reached_m: isTraining
        ? Math.min(site.max_depth, 15 + (i % 20))
        : Math.min(12, 6 + (i % 7))
    });
  }

  // ~12% of trips have an incident log
  const incidents = [];
  if (i % 8 === 0) {
    incidents.push({
      type: incidentTypes[i % incidentTypes.length],
      severity: i % 24 === 0 ? "medium" : "low",
      diver_id: participants[0].diver_id,
      resolved_on_site: true,
      notes: "Handled according to CMAS safety protocol."
    });
  }

  // Spread dates across 2025-2026
  const tripDate = new Date(Date.UTC(2025, 0, 1 + (i % 650), 8 + (i % 4), 0, 0));

  batch.push({
    report_id: i,
    trip_id: i <= 10 ? i : 1000 + i,
    trip_date: tripDate,
    trip_type: tripType,
    site: site,
    instructor: instructor,
    participants_summary: participants,
    sea_conditions: {
      water_temperature_c: 15 + (i % 13),       // 15°C to 27°C
      visibility_m: 6 + (i % 20),               // 6m to 25m
      current: currents[i % currents.length],
      wave_height_m: Number((0.2 + (i % 15) * 0.1).toFixed(1))
    },
    weather_observations: {
      air_temperature_c: 18 + (i % 18),
      wind: winds[i % winds.length],
      sky: skies[i % skies.length]
    },
    wildlife_sightings: sightings,
    instructor_debriefing: {
      overall_rating: 3 + (i % 3),              // 3 to 5
      safety_compliance: incidents.length === 0 ? "excellent" : "reviewed",
      notes: isTraining
        ? "Skills practiced: buoyancy control, mask clearing, buddy check."
        : "Smooth exploration dive, good group cohesion."
    },
    incident_logs: incidents
  });

  if (batch.length === BATCH_SIZE) {
    database.trip_reports.insertMany(batch);
    batch = [];
  }
}

if (batch.length > 0) {
  database.trip_reports.insertMany(batch);
}

// Helpful indexes for Member A & Member B queries
database.trip_reports.createIndex({ "site.site_id": 1 });
database.trip_reports.createIndex({ "wildlife_sightings.species": 1 });
database.trip_reports.createIndex({ "sea_conditions.visibility_m": 1, "sea_conditions.water_temperature_c": 1 });

print("Seed complete. Total trip_reports:", database.trip_reports.countDocuments());