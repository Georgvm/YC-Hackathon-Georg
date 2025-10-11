//
//  RocketController.swift
//  YC-Hackathon-Georg
//
//  Differential thrust control for realistic 2D rocket landing
//

import Foundation
import SceneKit
import simd

// MARK: - Rocket Controller

final class RocketController {
    var cfg = RocketConfig()
    var rt: RocketRuntime
    private var frameCount = 0
    
    init() {
        rt = RocketRuntime(cfg: cfg)
    }
    
    func update(rocket: SCNNode, target: SCNNode, engineManager: EngineManager, dt: Double) {
        guard let body = rocket.physicsBody else {
            print("⚠️ Missing physics body!")
            return
        }
        
        let dtf = Float(max(1e-3, min(dt, 1/30.0)))  // Clamp dt for stability
        frameCount += 1
        
        // === STATE ESTIMATION (2D only - X and Y axes) ===
        let rocketPos = rocket.presentation.simdPosition
        let padPos = target.presentation.simdPosition
        let velocity = simd_float3(body.velocity)
        
        // Altitude (Y-axis)
        let altitude = max(rocketPos.y - padPos.y, 0)
        
        // Lateral position and velocity (X-axis only, ignore Z)
        let lateralOffset = rocketPos.x - padPos.x
        let lateralDistance = abs(lateralOffset)
        let lateralVelocity = velocity.x
        
        // Get rocket orientation - tilt around Z-axis for 2D motion
        let transform = rocket.presentation.simdWorldTransform
        var rocketUp = simd_float3(transform.columns.1.x, transform.columns.1.y, transform.columns.1.z)
        let upLength = simd_length(rocketUp)
        if upLength > 0.001 {
            rocketUp = rocketUp / upLength
        } else {
            rocketUp = [0, 1, 0]
        }
        
        let worldUp: simd_float3 = [0, 1, 0]
        let tiltAngle = acos(clamp(simd_dot(rocketUp, worldUp), min: -1, max: 1)) * 180 / .pi
        
        // Determine tilt direction (left vs right)
        let tiltDirection = rocketUp.x  // Positive = tilted right, negative = tilted left
        
        // Update telemetry
        rt.altitude = altitude
        rt.verticalSpeed = velocity.y
        rt.horizontalSpeed = lateralVelocity
        rt.horizontalPos = rocketPos.x
        rt.lateralError = lateralDistance
        rt.tiltDeg = tiltAngle
        
        // Debug output (first 5 frames)
        if frameCount <= 5 {
            print("🔍 Frame \(frameCount):")
            print("   Position: X=\(rocketPos.x), Y=\(rocketPos.y) (Z locked at 0)")
            print("   Velocity: X=\(velocity.x), Y=\(velocity.y)")
            print("   Altitude: \(altitude)m, Lateral: \(lateralDistance)m")
            print("   Tilt: \(tiltAngle)°")
        }
        
        // === PHASE MANAGEMENT (Realistic SpaceX-like phases) ===
        updatePhase(altitude: altitude, lateralDistance: lateralDistance, 
                   verticalSpeed: velocity.y, lateralSpeed: lateralVelocity, tiltAngle: tiltAngle)
        
        // === CONTROL MODE: Manual or Automatic ===
        if rt.controlMode == .manual {
            // Manual mode: User directly controls individual engines
            for (i, engine) in engineManager.engines.enumerated() {
                engine.setThrust(rt.manualEngineThrusts[i])
            }
            
            if frameCount % 60 == 0 {
                print("🔧 MANUAL MODE - Engine thrusts: L=\(rt.manualEngineThrusts[0])N, C=\(rt.manualEngineThrusts[1])N, R=\(rt.manualEngineThrusts[2])N")
            }
        } else {
            // Automatic mode: PID control with differential thrust
            computeAutomaticControl(
                rocket: rocket,
                body: body,
                engineManager: engineManager,
                altitude: altitude,
                lateralOffset: lateralOffset,
                lateralVelocity: lateralVelocity,
                velocity: velocity,
                rocketUp: rocketUp,
                tiltAngle: tiltAngle,
                tiltDirection: tiltDirection,
                dtf: dtf
            )
        }
        
        // === APPLY THRUST FORCES ===
        applyEngineForces(rocket: rocket, body: body, engineManager: engineManager)
        
        // === FUEL CONSUMPTION ===
        if rt.phase != .landed {
            let totalThrust = engineManager.getTotalThrust()
            let mdot = max(0, totalThrust) / (cfg.isp * cfg.g0)
            rt.fuelMass = max(0, rt.fuelMass - mdot * dtf)
            body.mass = CGFloat(cfg.dryMass + rt.fuelMass)
        }
        
        // === AERODYNAMICS (2D - X and Y only) ===
        if cfg.windEnabled {
            let windVel = simd_float3(cfg.windAtGround.x, cfg.windAtGround.y, 0)  // No Z wind
            let relativeVel = velocity - windVel
            let speed = simd_length(relativeVel)
            
            if speed > 0.1 {
                let dragDir = -relativeVel / speed
                let dynamicPressure = 0.5 * cfg.airDensity * speed * speed
                let dragForce = dragDir * (dynamicPressure * cfg.Cd * cfg.area)
                body.applyForce(SCNVector3(dragForce.x, dragForce.y, 0), asImpulse: false)
            }
        }
        
        // Periodic status
        let logInterval = altitude < 2.0 ? 20 : 60
        if frameCount % logInterval == 0 {
            let totalThrust = engineManager.getTotalThrust()
            print("🚀 Frame \(frameCount): Alt=\(String(format: "%.2f", altitude))m, X=\(String(format: "%.2f", rocketPos.x))m, Vz=\(String(format: "%.2f", velocity.y))m/s, Vx=\(String(format: "%.2f", velocity.x))m/s, Thrust=\(String(format: "%.0f", totalThrust))N")
        }
    }
    
    // MARK: - Phase Management
    
    private func updatePhase(altitude: Float, lateralDistance: Float, verticalSpeed: Float, lateralSpeed: Float, tiltAngle: Float) {
        switch rt.phase {
        case .boostback:
            // Transition to entry when we're getting closer to pad laterally
            if lateralDistance < 10.0 {
                rt.phase = .entry
                print("📍 Phase → ENTRY (slowing down)")
            }
            
        case .entry:
            // Transition to landing burn when close and slowing down
            if lateralDistance < 3.0 && altitude < 12.0 {
                rt.phase = .landing
                print("📍 Phase → LANDING BURN")
            }
            
        case .landing:
            // Transition to touchdown when very close
            if altitude < 1.0 && abs(verticalSpeed) < 1.0 && lateralDistance < 0.5 {
                rt.phase = .touchdown
                print("📍 Phase → TOUCHDOWN")
            }
            
        case .touchdown:
            // Final landing criteria
            if altitude < 0.4 && abs(verticalSpeed) < 0.3 && lateralDistance < 0.3 && tiltAngle < 8.0 {
                rt.phase = .landed
                print("✅ LANDED SUCCESSFULLY!")
                print("   Final: Alt=\(String(format: "%.2f", altitude))m, Vz=\(String(format: "%.2f", verticalSpeed))m/s, Tilt=\(String(format: "%.1f", tiltAngle))°")
            }
            
        case .landed:
            // Stay landed
            break
        }
    }
    
    // MARK: - Automatic Control (Differential Thrust)
    
    private func computeAutomaticControl(
        rocket: SCNNode,
        body: SCNPhysicsBody,
        engineManager: EngineManager,
        altitude: Float,
        lateralOffset: Float,
        lateralVelocity: Float,
        velocity: simd_float3,
        rocketUp: simd_float3,
        tiltAngle: Float,
        tiltDirection: Float,
        dtf: Float
    ) {
        let mass = cfg.dryMass + rt.fuelMass
        let gravity = cfg.g0
        let worldUp: simd_float3 = [0, 1, 0]
        
        // === VERTICAL CONTROL (Total Thrust) ===
        let desiredVz = computeDesiredVerticalVelocity(altitude: altitude)
        let vError = desiredVz - velocity.y
        
        // Hover thrust (compensate for gravity and tilt)
        let hoverThrust = mass * gravity / max(0.2, simd_dot(rocketUp, worldUp))
        
        // PD control for vertical velocity
        var kp: Float = cfg.verticalPD.kp
        var kd: Float = cfg.verticalPD.kd
        
        // Gentler control at low altitude
        if altitude < 2.0 {
            let altitudeFactor = altitude / 2.0
            kp *= (0.6 + 0.4 * altitudeFactor)
            kd *= (0.7 + 0.3 * altitudeFactor)
        }
        
        let correction = kp * vError + kd * (-velocity.y) / max(dtf, 0.001)
        var totalThrust = hoverThrust + correction * mass
        
        // Clamp total thrust
        let maxTotalThrust = cfg.engineMaxThrust * Float(cfg.numEngines)
        totalThrust = clamp(totalThrust, min: cfg.minThrust * Float(cfg.numEngines), max: maxTotalThrust)
        
        // === LATERAL CONTROL (Differential Thrust for X-axis positioning) ===
        // How much differential thrust do we need to move sideways?
        let lateralError = -lateralOffset  // Negative because we want to go toward pad
        let desiredLateralAccel = cfg.lateralPID.kp * lateralError + cfg.lateralPID.kd * (-lateralVelocity)
        
        // Differential thrust creates lateral force when rocket is tilted
        // More aggressive during early phases, gentler during landing
        var lateralGain: Float = 1.0
        switch rt.phase {
        case .boostback:
            lateralGain = 2.0  // Very aggressive horizontal movement
        case .entry:
            lateralGain = 1.5  // Still moving horizontally
        case .landing:
            lateralGain = 1.0  // Balanced
        case .touchdown:
            lateralGain = 0.5  // Very gentle
        case .landed:
            lateralGain = 0.0
        }
        
        let lateralDifferential = desiredLateralAccel * mass * lateralGain
        
        // === ATTITUDE CONTROL (Tilt Correction via Differential Thrust) ===
        // Differential thrust also creates torque to correct tilt
        let tiltError = tiltDirection  // Positive = tilted right, need to correct left
        
        let angVel = simd_float3(body.angularVelocity.x, body.angularVelocity.y, body.angularVelocity.z)
        let angularSpeed = angVel.z  // Z-axis rotation for 2D
        
        let attitudeDifferential = cfg.attitudePID.kp * (-tiltError) + cfg.attitudePID.kd * (-angularSpeed)
        
        // === COMBINE INTO INDIVIDUAL ENGINE COMMANDS ===
        // Total differential = lateral control + attitude control
        let differential = lateralDifferential + attitudeDifferential * 100  // Scale attitude control
        
        // Distribute thrust among engines
        // Engine 0 = Left, Engine 1 = Center, Engine 2 = Right
        let baseThrust = totalThrust / 3.0
        
        var engineThrusts: [Float] = [
            baseThrust - differential,  // Left engine
            baseThrust,                  // Center engine (neutral)
            baseThrust + differential    // Right engine
        ]
        
        // Clamp each engine individually
        for i in 0..<3 {
            engineThrusts[i] = clamp(engineThrusts[i], min: 0, max: cfg.engineMaxThrust)
            
            // Respect engine enabled state
            if !engineManager.engines[i].isEnabled {
                engineThrusts[i] = 0
            }
        }
        
        // Set engine targets
        for (i, engine) in engineManager.engines.enumerated() {
            engine.setThrust(engineThrusts[i])
        }
        
        // Store for telemetry
        rt.engineThrusts = engineThrusts
        rt.totalThrustCmd = engineThrusts.reduce(0, +)
        
        // Debug output
        if frameCount % 120 == 0 {
            print("💡 Auto Control: Total=\(String(format: "%.0f", totalThrust))N, Diff=\(String(format: "%.0f", differential))N")
            print("   Engines: L=\(String(format: "%.0f", engineThrusts[0]))N, C=\(String(format: "%.0f", engineThrusts[1]))N, R=\(String(format: "%.0f", engineThrusts[2]))N")
        }
    }
    
    // MARK: - Desired Vertical Velocity
    
    private func computeDesiredVerticalVelocity(altitude: Float) -> Float {
        switch rt.phase {
        case .boostback:
            // Moderate descent while focusing on lateral movement
            return -1.5
            
        case .entry:
            // Progressive slowdown based on altitude
            if altitude > 8.0 {
                return -2.0  // Fast descent
            } else if altitude > 5.0 {
                return -1.2  // Slowing down
            } else {
                return -0.8  // Gentle descent
            }
            
        case .landing:
            // Slow, controlled descent
            if altitude > 3.0 {
                return -0.8
            } else if altitude > 1.5 {
                return -0.5
            } else {
                return -0.3
            }
            
        case .touchdown:
            // Very gentle final approach
            return -0.15
            
        case .landed:
            return 0
        }
    }
    
    // MARK: - Apply Engine Forces
    
    private func applyEngineForces(rocket: SCNNode, body: SCNPhysicsBody, engineManager: EngineManager) {
        guard rt.phase != .landed else { return }
        
        // Each engine applies force at its position
        for engine in engineManager.engines {
            if engine.currentThrust > 0.1 && engine.isEnabled {
                // Use LOCAL position for proper torque calculation
                // SceneKit's applyForce(at:) expects position in node's local coordinate system
                let localPos = SCNVector3(engine.position.x, engine.position.y, engine.position.z)
                
                // Force direction: straight up in world space (Y+)
                // The differential thrust creates torque naturally due to off-center application
                // Torque = force × lever_arm (cross product)
                let forceDir = simd_float3(0, 1, 0)
                let force = forceDir * engine.currentThrust
                
                body.applyForce(SCNVector3(force.x, force.y, force.z), at: localPos, asImpulse: false)
            }
        }
    }
    
    // MARK: - Reset
    
    func reset(rocket: SCNNode, engineManager: EngineManager, initialPosition: simd_float3) {
        rt.reset(cfg: cfg)
        frameCount = 0
        
        // Reset rocket position and physics
        rocket.simdPosition = initialPosition
        rocket.simdEulerAngles = .zero
        
        if let body = rocket.physicsBody {
            body.velocity = SCNVector3Zero
            body.angularVelocity = SCNVector4Zero
            body.mass = CGFloat(cfg.dryMass + cfg.fuelMass0)
            body.angularDamping = 0.35
        }
        
        // Reset engines
        engineManager.reset()
        
        print("🔄 Simulation reset - Rocket at: \(initialPosition)")
    }
}
