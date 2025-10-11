//
//  RocketConfig.swift
//  YC-Hackathon-Georg
//
//  Core configuration and runtime state for rocket simulation
//

import Foundation
import simd
import SceneKit

// MARK: - Phase Enum

enum Phase: String {
    case approach
    case descend
    case touchdown
    case landed
}

// MARK: - Rocket Configuration

struct RocketConfig {
    // Mass & propellant
    var dryMass: Float = 220.0        // kg
    var fuelMass0: Float = 120.0      // kg
    var isp: Float = 260.0            // s (effective specific impulse)
    var g0: Float = 9.81              // m/s^2
    
    // Engine & gimbal
    var maxThrust: Float = 9000.0     // N
    var minThrust: Float = 1200.0     // N  (idle; prevents instant cutoff oscillations)
    var maxGimbalDeg: Float = 6.0     // ± degrees
    
    // Aerodynamics
    var Cd: Float = 0.35              // coefficient of drag
    var area: Float = .pi * pow(0.3, 2) // frontal area (m^2)
    var airDensity: Float = 1.225     // kg/m^3 at sea level
    
    // Wind
    var windAtGround: simd_float3 = [1.2, 0, -0.7] // m/s steady component
    var gustMax: Float = 3.0          // m/s peak gust
    var gustTime: Float = 4.0         // s characteristic gust period
    var windEnabled: Bool = false     // OFF by default - toggle for wind effects
    
    // Controllers (tune live) - REDUCED for stability
    var lateralPID = PID(kp: 15, ki: 0, kd: 8)      // Lateral position control (smoother)
    var verticalPD  = PD1(kp: 180, kd: 90)          // Vertical velocity control
    var attitudePID = PID(kp: 80, ki: 0, kd: 40)    // Attitude/tilt control (much softer)
    
    // Limits & safety
    var maxTiltDegForTouchdown: Float = 7.0
    var maxVzTouchdown: Float = 0.8   // m/s downward
    var maxLateralErrTouchdown: Float = 0.35
    var hoverAltitude: Float = 4.0
    
    // Stability Assist: 0 = no help (hardcore), 100 = max stabilization (always recovers)
    var stabilityAssist: Float = 100.0  // Default: maximum help for beginners
    
    // Trajectory Profile Selection
    var trajectoryProfile: String = "balanced"  // conservative, balanced, aggressive, fuel_efficient
    var landingAggressiveness: Float = 50.0    // 0-100% speed multiplier for descent
}

// MARK: - Rocket Runtime State

final class RocketRuntime {
    var fuelMass: Float
    var phase: Phase = .approach
    var lastUpdate: TimeInterval?
    var nozzleGimbalWorld: simd_float3 = [0, 1, 0]   // desired thrust direction in world
    var thrustCmdN: Float = 0
    
    // Manual engine control
    var manualMode: Bool = false
    var manualThrust: Float = 0
    
    // Sensor state
    var imu = IMUSim()
    var filter = AttPosFilter()
    
    // Telemetry (for HUD)
    var altitude: Float = 0
    var verticalSpeed: Float = 0
    var tiltDeg: Float = 0
    var lateralError: Float = 0
    
    // Trajectory guidance
    var trajectoryGuidance: TrajectoryGuidance
    
    init(cfg: RocketConfig) {
        fuelMass = cfg.fuelMass0
        trajectoryGuidance = TrajectoryGuidance(
            profileName: cfg.trajectoryProfile,
            aggressiveness: cfg.landingAggressiveness
        )
    }
    
    func reset(cfg: RocketConfig) {
        fuelMass = cfg.fuelMass0
        phase = .approach
        lastUpdate = nil
        nozzleGimbalWorld = [0, 1, 0]
        thrustCmdN = 0
        manualMode = false
        manualThrust = 0
        imu = IMUSim()
        filter = AttPosFilter()
        altitude = 0
        verticalSpeed = 0
        tiltDeg = 0
        lateralError = 0
        trajectoryGuidance = TrajectoryGuidance(
            profileName: cfg.trajectoryProfile,
            aggressiveness: cfg.landingAggressiveness
        )
    }
}

