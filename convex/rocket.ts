import { mutation, query } from "./_generated/server";
import { v } from "convex/values";

// Generate a unique session ID
function generateSessionId(): string {
  return `rocket_${Date.now()}_${Math.random().toString(36).substring(2, 11)}`;
}

// Session Management
export const createSession = mutation({
  args: { 
    mode: v.union(v.literal("standalone"), v.literal("api_controlled")) 
  },
  handler: async (ctx, args) => {
    const sessionId = generateSessionId();
    await ctx.db.insert("rocket_sessions", {
      sessionId,
      isActive: true,
      mode: args.mode,
      lastHeartbeat: Date.now(),
      createdAt: Date.now(),
    });
    
    // Create initial flight log entry
    await ctx.db.insert("flight_logs", {
      sessionId,
      startTime: Date.now(),
      telemetryCount: 0,
      commandsExecuted: 0,
    });
    
    return sessionId;
  },
});

export const updateHeartbeat = mutation({
  args: { sessionId: v.string() },
  handler: async (ctx, args) => {
    const session = await ctx.db
      .query("rocket_sessions")
      .withIndex("by_session", (q) => q.eq("sessionId", args.sessionId))
      .first();
    
    if (session) {
      await ctx.db.patch(session._id, {
        lastHeartbeat: Date.now(),
      });
    }
  },
});

export const endSession = mutation({
  args: { 
    sessionId: v.string(),
    finalStatus: v.optional(v.string())
  },
  handler: async (ctx, args) => {
    // Mark session as inactive
    const session = await ctx.db
      .query("rocket_sessions")
      .withIndex("by_session", (q) => q.eq("sessionId", args.sessionId))
      .first();
    
    if (session) {
      await ctx.db.patch(session._id, {
        isActive: false,
      });
    }
    
    // Update flight log
    const flightLog = await ctx.db
      .query("flight_logs")
      .filter((q) => q.eq(q.field("sessionId"), args.sessionId))
      .first();
    
    if (flightLog) {
      const telemetryCount = await ctx.db
        .query("telemetry_data")
        .filter((q) => q.eq(q.field("sessionId"), args.sessionId))
        .collect()
        .then(data => data.length);
      
      const commandsExecuted = await ctx.db
        .query("commands")
        .filter((q) => 
          q.and(
            q.eq(q.field("sessionId"), args.sessionId),
            q.eq(q.field("executed"), true)
          )
        )
        .collect()
        .then(data => data.length);
      
      await ctx.db.patch(flightLog._id, {
        endTime: Date.now(),
        finalStatus: args.finalStatus,
        telemetryCount,
        commandsExecuted,
      });
    }
  },
});

// Command Management
export const sendCommand = mutation({
  args: {
    sessionId: v.string(),
    commandType: v.union(v.literal("preset"), v.literal("parameter_adjustment")),
    command: v.string(),
    parameters: v.any(),
  },
  handler: async (ctx, args) => {
    await ctx.db.insert("commands", {
      ...args,
      executed: false,
      timestamp: Date.now(),
    });
  },
});

export const getPendingCommands = query({
  args: { sessionId: v.string() },
  handler: async (ctx, args) => {
    return await ctx.db
      .query("commands")
      .withIndex("by_session_pending", (q) => 
        q.eq("sessionId", args.sessionId).eq("executed", false)
      )
      .order("asc")
      .collect();
  },
});

export const markCommandExecuted = mutation({
  args: { 
    commandId: v.id("commands"),
    success: v.boolean(),
    errorMessage: v.optional(v.string())
  },
  handler: async (ctx, args) => {
    await ctx.db.patch(args.commandId, {
      executed: true,
      // Store execution result if needed
      ...(args.errorMessage && { errorMessage: args.errorMessage }),
      executedAt: Date.now(),
    });
  },
});

// Telemetry Management
export const streamTelemetry = mutation({
  args: {
    sessionId: v.string(),
    telemetryData: v.object({
      altitude: v.number(),
      verticalSpeed: v.number(),
      horizontalSpeed: v.optional(v.number()),        // NEW
      horizontalPosition: v.optional(v.number()),     // NEW
      tiltAngle: v.number(),
      lateralError: v.number(),
      thrust: v.number(),
      windEffect: v.boolean(),
      targetHoverHeight: v.number(),
      maxEnginePower: v.number(),
      coordinates: v.object({ 
        x: v.number(), 
        y: v.number(), 
        z: v.number() 
      }),
      phase: v.string(),
      currentMass: v.number(),
      fuelMass: v.number(),
      dryMass: v.number(),
      fuelPercentage: v.number(),
      engines: v.optional(v.array(v.object({     // NEW - Per-engine telemetry
        id: v.number(),
        currentThrust: v.number(),
        targetThrust: v.number(),
        isEnabled: v.boolean(),
        thrustPercent: v.number(),
      }))),
      controlMode: v.optional(v.string()),            // NEW
    }),
  },
  handler: async (ctx, args) => {
    await ctx.db.insert("telemetry_data", {
      sessionId: args.sessionId,
      timestamp: Date.now(),
      ...args.telemetryData,
    });
    
    // Update session heartbeat
    const session = await ctx.db
      .query("rocket_sessions")
      .withIndex("by_session", (q) => q.eq("sessionId", args.sessionId))
      .first();
    
    if (session) {
      await ctx.db.patch(session._id, {
        lastHeartbeat: Date.now(),
      });
    }
  },
});

export const getLatestTelemetry = query({
  args: { sessionId: v.string() },
  handler: async (ctx, args) => {
    return await ctx.db
      .query("telemetry_data")
      .withIndex("by_session_time", (q) => q.eq("sessionId", args.sessionId))
      .order("desc")
      .first();
  },
});

export const getTelemetryHistory = query({
  args: { 
    sessionId: v.string(),
    limit: v.optional(v.number())
  },
  handler: async (ctx, args) => {
    let query = ctx.db
      .query("telemetry_data")
      .withIndex("by_session_time", (q) => q.eq("sessionId", args.sessionId))
      .order("desc");
    
    if (args.limit) {
      query = query.take(args.limit);
    }
    
    return await query.collect();
  },
});

// Session Queries
export const getSession = query({
  args: { sessionId: v.string() },
  handler: async (ctx, args) => {
    return await ctx.db
      .query("rocket_sessions")
      .withIndex("by_session", (q) => q.eq("sessionId", args.sessionId))
      .first();
  },
});

export const getActiveSessions = query({
  handler: async (ctx) => {
    return await ctx.db
      .query("rocket_sessions")
      .filter((q) => q.eq(q.field("isActive"), true))
      .collect();
  },
});

// Flight Log Queries
export const getFlightLog = query({
  args: { sessionId: v.string() },
  handler: async (ctx, args) => {
    return await ctx.db
      .query("flight_logs")
      .filter((q) => q.eq(q.field("sessionId"), args.sessionId))
      .first();
  },
});

export const getRecentFlights = query({
  args: { limit: v.optional(v.number()) },
  handler: async (ctx, args) => {
    let query = ctx.db
      .query("flight_logs")
      .withIndex("by_start_time")
      .order("desc");
    
    if (args.limit) {
      query = query.take(args.limit);
    }
    
    return await query.collect();
  },
});
