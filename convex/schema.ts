import { defineSchema, defineTable } from "convex/server";
import { v } from "convex/values";

export default defineSchema({
  rocket_sessions: defineTable({
    sessionId: v.string(),
    isActive: v.boolean(),
    mode: v.union(v.literal("standalone"), v.literal("api_controlled")),
    lastHeartbeat: v.number(),
    createdAt: v.number(),
  }).index("by_session", ["sessionId"]),
  
  telemetry_data: defineTable({
    sessionId: v.string(),
    timestamp: v.number(),
    altitude: v.number(),
    verticalSpeed: v.number(),
    tiltAngle: v.number(),
    lateralError: v.number(),
    thrust: v.number(),
    windEffect: v.boolean(),
    targetHoverHeight: v.number(),
    maxEnginePower: v.number(),
    coordinates: v.object({
      x: v.number(),
      y: v.number(),
      z: v.number(),
    }),
    phase: v.string(),
    // Mass tracking for fuel consumption during flight
    currentMass: v.number(),
    fuelMass: v.number(),
    dryMass: v.number(),
    fuelPercentage: v.number(),
  }).index("by_session_time", ["sessionId", "timestamp"]),
  
  commands: defineTable({
    sessionId: v.string(),
    commandType: v.union(
      v.literal("preset"),
      v.literal("parameter_adjustment")
    ),
    command: v.string(),
    parameters: v.any(),
    executed: v.boolean(),
    timestamp: v.number(),
    executedAt: v.optional(v.number()),
    errorMessage: v.optional(v.string()),
  }).index("by_session_pending", ["sessionId", "executed"]),
  
  flight_logs: defineTable({
    sessionId: v.string(),
    startTime: v.number(),
    endTime: v.optional(v.number()),
    finalStatus: v.optional(v.string()),
    telemetryCount: v.number(),
    commandsExecuted: v.number(),
  }).index("by_start_time", ["startTime"]),
});
