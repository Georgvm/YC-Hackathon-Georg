//
//  RocketConfig.swift
//  YC-Hackathon-Georg
//
//  Core configuration and runtime state for rocket simulation
//

import Foundation
import simd
import SceneKit

// MARK: - Control Mode Enum

enum ControlMode: String {
    case manual     // User controls engines directly
    case automatic  // PID/control system manages engines
}

// MARK: - Landing Phase Enum

enum Phase: String {
    case boostback      // Initial horizontal movement toward pad
    case entry          // Slowing down both vertically and laterally
    case landing        // Final powered descent with precision control
    case touchdown      // Very close to ground, gentle final approach
    case landed         // Successfully on pad
}

// MARK: - Rocket Configuration

struct RocketConfig {
    // Mass & propellant
    var dryMass: Float = 220.0        // kg
    var fuelMass0: Float = 120.0      // kg
    var isp: Float = 260.0            // s (effective specific impulse)
    var g0: Float = 9.81              // m/s^2
    
    // Multi-Engine Configuration (differential thrust control)
    var numEngines: Int = 3           // Number of engines (3 for Starship-like)
    var engineMaxThrust: Float = 3000.0  // N per engine (total = 9000N with 3 engines)
    var minThrust: Float = 400.0      // N minimum per engine (idle)
    
    // Legacy params for compatibility (deprecated, use engineMaxThrust instead)
    var maxThrust: Float { return Float(numEngines) * engineMaxThrust }
    var maxGimbalDeg: Float = 6.0     // ± degrees (DEPRECATED - not used with differential thrust)
    
    // Aerodynamics
    var Cd: Float = 0.35              // coefficient of drag
    var area: Float = .pi * pow(0.3, 2) // frontal area (m^2)
    var airDensity: Float = 1.225     // kg/m^3 at sea level
    
    // Wind
    var windAtGround: simd_float3 = [1.2, 0, -0.7] // m/s steady component
    var gustMax: Float = 3.0          // m/s peak gust
    var gustTime: Float = 4.0         // s characteristic gust period
    var windEnabled: Bool = false     // OFF by default - toggle for wind effects
    
    // Controllers (tune live) - CONSERVATIVE for stability
    var lateralPID = PID(kp: 8, ki: 0, kd: 12)      // Lateral position control (gentle)
    var verticalPD  = PD1(kp: 60, kd: 120)          // Vertical velocity control (smooth descent)
    var attitudePID = PID(kp: 50, ki: 0, kd: 80)    // Attitude/tilt control (stable)
    
    // Limits & safety
    var maxTiltDegForTouchdown: Float = 7.0
    var maxVzTouchdown: Float = 0.8   // m/s downward
    var maxLateralErrTouchdown: Float = 0.35
    var hoverAltitude: Float = 4.0
    
    // Stability Assist: 0 = no help (hardcore), 100 = max stabilization (always recovers)
    var stabilityAssist: Float = 100.0  // Default: maximum help for beginners
    
    // Time scale factor: Lower values = slower simulation (creates illusion of greater height)
    // 1.0 = normal speed, 0.5 = half speed, 0.25 = very slow (like being much higher up)
    var timeScale: Float = 0.25  // 25% speed - ultra slow, dramatic high-altitude appearance
}

// MARK: - Rocket Runtime State

final class RocketRuntime {
    var fuelMass: Float
    var phase: Phase = .boostback
    var lastUpdate: TimeInterval?
    var controlMode: ControlMode = .automatic
    var hasJustLanded: Bool = false  // Flag to trigger fuel burning disable
    
    // Engine state (for differential thrust control)
    var engineThrusts: [Float] = [0, 0, 0]  // Individual engine thrust commands
    var totalThrustCmd: Float = 0            // Sum of all engines
    
    // Manual engine control
    var manualEngineThrusts: [Float] = [0, 0, 0]  // User-controlled thrust per engine
    
    // Sensor state
    var imu = IMUSim()
    var filter = AttPosFilter()
    
    // Telemetry (for HUD)
    var altitude: Float = 0
    var verticalSpeed: Float = 0
    var horizontalSpeed: Float = 0  // X-axis velocity
    var tiltDeg: Float = 0
    var lateralError: Float = 0      // X-axis distance to pad
    var horizontalPos: Float = 0     // X position
    
    // Trajectory tracking (for curved path in auto mode)
    var trajectoryStartPos: simd_float3 = .zero  // Starting position of current trajectory
    var trajectoryTime: Float = 0.0              // Time parameter (0 to 1) along curve
    
    init(cfg: RocketConfig) {
        fuelMass = cfg.fuelMass0
    }
    
    func reset(cfg: RocketConfig) {
        fuelMass = cfg.fuelMass0
        phase = .boostback
        lastUpdate = nil
        controlMode = .automatic
        hasJustLanded = false
        engineThrusts = [0, 0, 0]
        totalThrustCmd = 0
        manualEngineThrusts = [0, 0, 0]
        imu = IMUSim()
        filter = AttPosFilter()
        altitude = 0
        verticalSpeed = 0
        horizontalSpeed = 0
        tiltDeg = 0
        lateralError = 0
        horizontalPos = 0
        trajectoryStartPos = .zero
        trajectoryTime = 0.0
    }
}

