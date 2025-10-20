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
        
        // Disable fuel burning visual when landed
        if rt.hasJustLanded {
            engineManager.setAllFuelBurning(enabled: false)
            rt.hasJustLanded = false  // Reset flag
            print("🔥 Fuel burning visual OFF - rocket has landed")
        }
        
        // === CONTROL MODE: Manual or Automatic ===
        if rt.controlMode == .manual {
            // Manual mode: User directly controls individual engines with physics
            body.isAffectedByGravity = true  // Enable gravity for realistic physics
            
            for (i, engine) in engineManager.engines.enumerated() {
                engine.setThrust(rt.manualEngineThrusts[i])
            }
            
            if frameCount % 60 == 0 {
                print("🔧 MANUAL MODE - Engine thrusts: L=\(rt.manualEngineThrusts[0])N, C=\(rt.manualEngineThrusts[1])N, R=\(rt.manualEngineThrusts[2])N")
            }
            
            // Apply thrust forces in manual mode
            applyEngineForces(rocket: rocket, body: body, engineManager: engineManager)
        } else {
            // Automatic mode: Simple line-following (direct movement toward pad)
            // Disable gravity so rocket follows path smoothly (no physics)
            body.isAffectedByGravity = false
            
            moveRocketAlongPath(
                rocket: rocket,
                body: body,
                rocketPos: rocketPos,
                padPos: padPos,
                altitude: altitude,
                lateralDistance: lateralDistance,
                dtf: dtf
            )
            
            // Turn off all engines in auto mode (not using physics-based control)
            for engine in engineManager.engines {
                engine.setThrust(0)
            }
        }
        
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
                rt.hasJustLanded = true  // Flag for fuel burning disable
                print("✅ LANDED SUCCESSFULLY!")
                print("   Final: Alt=\(String(format: "%.2f", altitude))m, Vz=\(String(format: "%.2f", verticalSpeed))m/s, Tilt=\(String(format: "%.1f", tiltAngle))°")
            }
            
        case .landed:
            // Stay landed
            break
        }
    }
    
    // MARK: - Automatic Control (Smooth Curved Trajectory)
    
    private func moveRocketAlongPath(
        rocket: SCNNode,
        body: SCNPhysicsBody,
        rocketPos: simd_float3,
        padPos: simd_float3,
        altitude: Float,
        lateralDistance: Float,
        dtf: Float
    ) {
        // Target position: hover point above the landing pad
        // Using a consistent target height prevents the curve from dipping too low at the end
        let targetHeight: Float = 1.5  // Hover at 1.5m - low enough to land, high enough to stay safe
        let targetPos = simd_float3(padPos.x, padPos.y + targetHeight, padPos.z)
        let distance = simd_length(targetPos - rocketPos)
        
        // Check if we've reached the hover point - then descend to land
        let lateralDist = abs(rocketPos.x - padPos.x)
        
        // If already at hover point and aligned, perform gentle final descent
        if lateralDist < 0.5 && altitude < 2.0 && altitude > 0.3 {
            // Smoothly descend to landing (scaled by time scale for slower motion)
            let descentSpeed: Float = 0.5 * cfg.timeScale  // m/s gentle descent, scaled for slower landing
            let descentVelocity = simd_float3(0, -descentSpeed, 0)
            body.velocity = SCNVector3(descentVelocity.x, descentVelocity.y, descentVelocity.z)
            rocket.simdEulerAngles = simd_float3(0, 0, 0)  // Keep upright
            body.angularVelocity = SCNVector4Zero
            
            if frameCount % 30 == 0 {
                print("🛬 Final descent - Alt: \(String(format: "%.2f", altitude))m")
            }
            return
        }
        
        // Final touchdown check
        if lateralDist < 0.5 && altitude < 0.4 {
            body.velocity = SCNVector3Zero
            body.angularVelocity = SCNVector4Zero
            rocket.simdPosition = simd_float3(padPos.x, padPos.y + 0.2, padPos.z)
            rocket.simdEulerAngles = simd_float3(0, 0, 0)
            rt.phase = .landed
            print("✅ AUTO LANDING COMPLETE - Landed at pad center!")
            return
        }
        
        // === SMOOTH CURVED TRAJECTORY (Quadratic Bezier Curve) ===
        // Initialize starting position if needed
        if rt.trajectoryStartPos == .zero {
            rt.trajectoryStartPos = rocketPos
            rt.trajectoryTime = 0.0
            print("🎯 Starting curved trajectory from: \(rocketPos) to hover height: 1.5m above pad")
        }
        
        // Calculate total path length for time estimation
        let totalDistance = simd_length(targetPos - rt.trajectoryStartPos)
        
        // Bezier curve: P(t) = (1-t)² * P0 + 2(1-t)t * P1 + t² * P2
        let P0 = rt.trajectoryStartPos  // Start position
        let P2 = targetPos               // End position (pad)
        
        // Control point: create a gentle arc that stays safely above ground
        // Calculate actual midpoint between start and end
        let midpointX = (P0.x + P2.x) / 2.0
        
        // Set control point height to ensure curve ALWAYS stays above both start and end points
        // Use the HIGHER of the two points, then add margin for a safe arc
        let maxHeight = max(P0.y, P2.y)  // Highest point (start or end)
        let safeMargin: Float = 4.0      // Minimum height above the highest point
        let controlHeight = maxHeight + safeMargin  // Always arcs upward from both points
        
        let P1 = simd_float3(midpointX, controlHeight, 0)  // Control point with safe height
        
        // Calculate speed based on distance remaining (scaled by time scale for slower motion)
        var speed: Float = 4.0 * cfg.timeScale  // Base speed, scaled for slower landing
        if distance < 5.0 {
            speed = 2.5 * cfg.timeScale
        }
        if distance < 2.0 {
            speed = 1.2 * cfg.timeScale
        }
        if distance < 1.0 {
            speed = 0.6 * cfg.timeScale
        }
        
        // Advance time parameter along curve
        // Speed affects how fast we move along the parametric curve
        let timeIncrement = (speed * dtf) / max(totalDistance, 1.0)
        rt.trajectoryTime += timeIncrement
        let t = clamp(rt.trajectoryTime, min: 0.0, max: 1.0)
        
        // Calculate current point on Bezier curve
        let oneMinusT = 1.0 - t
        let curvePoint = oneMinusT * oneMinusT * P0 + 
                         2.0 * oneMinusT * t * P1 + 
                         t * t * P2
        
        // Calculate tangent direction (derivative of Bezier curve) for rotation
        let tangent = 2.0 * oneMinusT * (P1 - P0) + 2.0 * t * (P2 - P1)
        let tangentLength = simd_length(tangent)
        let direction = tangentLength > 0.001 ? tangent / tangentLength : simd_float3(0, -1, 0)
        
        // DIRECTLY PLACE rocket ON the curve (with safety check to never go below landing pad)
        // Ensure we NEVER go below the landing pad height (with safety margin)
        let groundLevel: Float = -0.31  // Ground plane height
        let padHeight: Float = P2.y      // Landing pad target height
        let minAllowedHeight = max(groundLevel + 0.5, padHeight)  // At least 0.5m above ground OR pad height
        
        let safeHeight = max(curvePoint.y, minAllowedHeight)
        let safeCurvePoint = simd_float3(curvePoint.x, safeHeight, curvePoint.z)
        rocket.simdPosition = safeCurvePoint
        
        // Debug if we had to apply safety constraint
        if safeHeight != curvePoint.y && frameCount % 30 == 0 {
            print("⚠️ Safety constraint applied! Curve wanted Y=\(curvePoint.y), forced to Y=\(safeHeight)")
        }
        
        // Set velocity along the curve tangent for smooth motion
        let velocity = direction * speed
        body.velocity = SCNVector3(velocity.x, velocity.y, velocity.z)
        
        // Tilt rocket in direction of travel, but gradually straighten throughout the entire trajectory
        var tiltAngle: Float = 0.0
        
        if distance > 1.0 {
            // Calculate base tilt from trajectory direction
            let baseTilt = atan2(direction.x, max(0.001, direction.y)) * 0.4  // Max ~23° tilt
            
            // Gradually reduce tilt based on progress along the curve (t goes from 0 to 1)
            // At t=0 (start): full tilt
            // At t=0.5 (halfway): 50% tilt
            // At t=1 (end): 0% tilt
            let progressReduction = 1.0 - t  // Goes from 1.0 at start to 0.0 at end
            
            // Also reduce based on distance for final approach
            let distanceReduction = distance > 5.0 ? 1.0 : max((distance - 1.0) / 4.0, 0.0)
            
            // Combine both reductions (use the smaller one for smoother transition)
            let combinedReduction = min(progressReduction, distanceReduction)
            
            tiltAngle = baseTilt * combinedReduction
        } else {
            // Within 1m of landing: Force perfectly upright (0° tilt)
            tiltAngle = 0.0
        }
        
        rocket.simdEulerAngles = simd_float3(0, 0, -tiltAngle)
        body.angularVelocity = SCNVector4Zero
        
        // Update telemetry
        rt.engineThrusts = [0, 0, 0]
        rt.totalThrustCmd = 0
        
        // Debug output
        if frameCount % 60 == 0 {
            print("🎯 AUTO MODE - Following Curved Path:")
            print("   Progress: \(String(format: "%.1f", t * 100))%, Distance to target: \(String(format: "%.2f", distance))m")
            print("   Rocket position: X=\(String(format: "%.2f", safeCurvePoint.x)), Y=\(String(format: "%.2f", safeCurvePoint.y))")
            print("   Control point height: Y=\(String(format: "%.2f", P1.y)) (keeps curve safe)")
            print("   Speed: \(String(format: "%.2f", speed)) m/s, Tilt: \(String(format: "%.1f", tiltAngle * 180 / .pi))°")
        }
    }
    
    // MARK: - Desired Vertical Velocity
    
    private func computeDesiredVerticalVelocity(altitude: Float) -> Float {
        // All velocities scaled by timeScale for slower, more realistic-looking descent
        switch rt.phase {
        case .boostback:
            // Moderate descent while focusing on lateral movement
            return -1.5 * cfg.timeScale
            
        case .entry:
            // Progressive slowdown based on altitude
            if altitude > 8.0 {
                return -2.0 * cfg.timeScale  // Fast descent
            } else if altitude > 5.0 {
                return -1.2 * cfg.timeScale  // Slowing down
            } else {
                return -0.8 * cfg.timeScale  // Gentle descent
            }
            
        case .landing:
            // Slow, controlled descent
            if altitude > 3.0 {
                return -0.8 * cfg.timeScale
            } else if altitude > 1.5 {
                return -0.5 * cfg.timeScale
            } else {
                return -0.3 * cfg.timeScale
            }
            
        case .touchdown:
            // Very gentle final approach
            return -0.15 * cfg.timeScale
            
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
            body.isAffectedByGravity = true  // Will be disabled in auto mode
        }
        
        // Reset engines
        engineManager.reset()
        
        // Set to automatic mode for curved trajectory landing
        rt.controlMode = .automatic
        rt.manualEngineThrusts = [0, 0, 0]  // Clear manual inputs
        rt.trajectoryStartPos = .zero        // Will be set on first auto frame
        rt.trajectoryTime = 0.0
        
        print("🔄 Simulation reset - Rocket at: \(initialPosition)")
        print("✅ Automatic control mode activated - Smooth curved trajectory")
    }
    
    // MARK: - Reinitialize Trajectory
    
    func reinitializeTrajectory() {
        // Reset trajectory parameters so auto mode starts from current position
        rt.trajectoryStartPos = .zero
        rt.trajectoryTime = 0.0
        print("🎯 Trajectory reinitialized - Auto mode will start from current position")
    }
}
