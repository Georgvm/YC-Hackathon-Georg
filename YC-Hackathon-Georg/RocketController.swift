//
//  RocketController.swift
//  YC-Hackathon-Georg
//
//  Main guidance, attitude, and throttle control logic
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
    
    func update(rocket: SCNNode, target: SCNNode, dt: Double) {
        guard let body = rocket.physicsBody,
              let nozzle = rocket.childNode(withName: "nozzle", recursively: false) else {
            print("⚠️ Missing physics body or nozzle!")
            return
        }
        
        let dtf = Float(max(1e-3, min(dt, 1/30.0)))  // Clamp dt for stability
        frameCount += 1
        
        // Get raw state values
        let rocketPos = rocket.presentation.simdPosition
        let padPos = target.presentation.simdPosition
        let velocity = simd_float3(body.velocity)
        
        // Calculate altitude (simple and direct)
        let altitude = max(rocketPos.y - padPos.y, 0)
        let lateralOffset = simd_float3(rocketPos.x - padPos.x, 0, rocketPos.z - padPos.z)
        let lateralDistance = simd_length(lateralOffset)
        
        // Get rocket orientation (world up vector from transform)
        let transform = rocket.presentation.simdWorldTransform
        var rocketUp = simd_float3(transform.columns.1.x, transform.columns.1.y, transform.columns.1.z)
        let upLength = simd_length(rocketUp)
        if upLength > 0.001 {
            rocketUp = rocketUp / upLength  // Safe normalize
        } else {
            rocketUp = [0, 1, 0]  // Default up if something goes wrong
        }
        
        let worldUp: simd_float3 = [0, 1, 0]
        let tiltAngle = acos(clamp(simd_dot(rocketUp, worldUp), min: -1, max: 1)) * 180 / .pi
        
        // Update telemetry
        rt.altitude = altitude
        rt.verticalSpeed = velocity.y
        rt.lateralError = lateralDistance
        rt.tiltDeg = tiltAngle
        
        // Debug output (first 5 frames)
        if frameCount <= 5 {
            print("🔍 Frame \(frameCount):")
            print("   Position: \(rocketPos)")
            print("   Velocity: \(velocity)")
            print("   Altitude: \(altitude)m")
            print("   Lateral: \(lateralDistance)m")
            print("   Tilt: \(tiltAngle)°")
        }
        
        // === PHASE MANAGEMENT ===
        if rt.phase == .approach && lateralDistance < 1.5 {
            rt.phase = .descend
            print("📍 Phase → DESCEND")
        }
        if rt.phase == .descend && altitude < 0.6 && abs(velocity.y) < 0.8 && lateralDistance < 0.3 {
            rt.phase = .touchdown
            print("📍 Phase → TOUCHDOWN")
        }
        // More forgiving landing criteria
        if rt.phase == .touchdown && altitude < 0.4 && abs(velocity.y) < 0.25 && tiltAngle < 6.0 {
            rt.phase = .landed
            print("✅ LANDED SUCCESSFULLY! Engines shutdown.")
            print("   Final: Alt=\(String(format: "%.2f", altitude))m, Vz=\(String(format: "%.2f", velocity.y))m/s, Tilt=\(String(format: "%.1f", tiltAngle))°")
        }
        
        // === STABILITY ASSIST SCALING ===
        let assistLevel = cfg.stabilityAssist / 100.0  // 0.0 to 1.0
        
        // Emergency threshold: 10° at assist=100, 20° at assist=50, disabled at assist=0
        let emergencyTiltThreshold: Float = assistLevel > 0.01 ? (20.0 - assistLevel * 10.0) : 1000.0
        let isEmergency = tiltAngle > emergencyTiltThreshold
        
        if isEmergency && frameCount % 30 == 0 {
            print("⚠️ EMERGENCY: Tilt \(String(format: "%.1f", tiltAngle))° - Assist \(Int(cfg.stabilityAssist))% Active!")
        }
        
        // === GUIDANCE → desired thrust direction ===
        var desiredThrustDir = worldUp
        
        // Scale tilt sensitivity by assist level
        let safeTiltLimit: Float = 10.0 - assistLevel * 5.0  // 5° at assist=100, 10° at assist=0
        
        // Add lateral correction ONLY if not in emergency mode and tilt is reasonable
        if !isEmergency && tiltAngle < safeTiltLimit && lateralDistance > 0.01 {
            let lateralCorrection = -lateralOffset / lateralDistance * 0.3
            desiredThrustDir = simd_normalize(worldUp + lateralCorrection * 0.05)
        }
        // If tilted but not emergency, reduce lateral corrections progressively
        else if !isEmergency && lateralDistance > 0.01 {
            let reductionFactor = max(0, (safeTiltLimit - tiltAngle) / safeTiltLimit)
            let lateralCorrection = -lateralOffset / lateralDistance * 0.2 * reductionFactor
            desiredThrustDir = simd_normalize(worldUp + lateralCorrection * 0.03)
        }
        // Emergency mode: point straight up!
        // (desiredThrustDir already = worldUp)
        
        // Apply gimbal limit
        let gimbalLimitRad = cfg.maxGimbalDeg * .pi / 180
        let angleBetween = acos(clamp(simd_dot(rocketUp, desiredThrustDir), min: -1, max: 1))
        if angleBetween > gimbalLimitRad {
            // Limit the tilt
            let axis = simd_normalize(simd_cross(rocketUp, desiredThrustDir))
            if simd_length(axis) > 0.001 {
                let rot = simd_quatf(angle: gimbalLimitRad, axis: axis)
                desiredThrustDir = simd_normalize(simd_act(rot, rocketUp))
            }
        }
        
        rt.nozzleGimbalWorld = desiredThrustDir
        
        // === THROTTLE CONTROL ===
        let mass = cfg.dryMass + rt.fuelMass
        let gravity = cfg.g0
        
        // Desired vertical velocity based on phase and altitude (progressive descent)
        let desiredVz: Float
        switch rt.phase {
        case .approach:
            // Descend toward hover altitude
            let altError = altitude - cfg.hoverAltitude
            desiredVz = -clamp(altError * 0.8, min: 0.3, max: 2.0)
        case .descend:
            // Progressively slower as we get closer to ground (but not too slow!)
            if altitude > 5.0 {
                desiredVz = -1.5  // Fast initial descent
            } else if altitude > 3.0 {
                desiredVz = -1.0  // Moderate descent
            } else if altitude > 1.5 {
                desiredVz = -0.7  // Slowing down
            } else if altitude > 0.8 {
                desiredVz = -0.4  // Getting gentle
            } else {
                desiredVz = -0.25  // Final approach
            }
        case .touchdown:
            // Ultra-gentle touchdown
            desiredVz = -0.2
        case .landed:
            desiredVz = 0
        }
        
        // PD control for vertical velocity (softer at low altitude)
        let vError = desiredVz - velocity.y
        let hoverThrust = mass * gravity / max(0.2, simd_dot(rocketUp, worldUp))
        
        // Reduce control gains at low altitude for smoother landing
        var kp: Float = cfg.verticalPD.kp
        var kd: Float = cfg.verticalPD.kd
        
        if altitude < 2.0 {
            // Progressively gentler control as we approach ground
            let altitudeFactor = altitude / 2.0  // 0 at ground, 1 at 2m
            kp *= (0.6 + 0.4 * altitudeFactor)  // 60%-100% of normal gain
            kd *= (0.7 + 0.3 * altitudeFactor)  // 70%-100% of normal gain
        }
        
        let correction = kp * vError + kd * (-velocity.y - 0) / max(dtf, 0.001)
        
        var thrust = hoverThrust + correction * mass
        
        // Gentle throttle reduction for final approach (below 1m)
        if altitude < 1.0 && rt.phase != .landed {
            // Smoothly reduce max thrust as we get closer
            let thrustReductionFactor = 0.85 + 0.15 * altitude  // 85%-100%
            let reducedMaxThrust = cfg.maxThrust * thrustReductionFactor
            thrust = clamp(thrust, min: cfg.minThrust, max: reducedMaxThrust)
        } else {
            thrust = clamp(thrust, min: cfg.minThrust, max: cfg.maxThrust)
        }
        
        // MANUAL MODE OVERRIDE or automatic shutdown when landed
        if rt.manualMode {
            thrust = rt.manualThrust
        } else if rt.phase == .landed {
            thrust = 0
        }
        
        rt.thrustCmdN = thrust
        
        if frameCount <= 5 {
            print("   Thrust: \(thrust)N, Mass: \(mass)kg, DVz: \(desiredVz)m/s")
        }
        
        // === ATTITUDE CONTROL ===
        
        // AT 100% ASSIST: ROTATION LOCKED - Simply disable all rotation!
        if assistLevel >= 0.99 {
            if frameCount == 10 {
                print("🔒 ROTATION LOCKED - Rocket orientation fixed upright!")
            }
            
            // Directly force upright orientation and stop all rotation
            rocket.simdEulerAngles = .zero  // Lock rotation to perfectly upright
            body.angularVelocity = SCNVector4Zero  // Stop all spinning
        }
        // NORMAL ATTITUDE CONTROL (< 100% assist)
        else {
            let attitudeError = simd_cross(rocketUp, desiredThrustDir)
            let errorMag = simd_length(attitudeError)
            
            var torque = simd_float3.zero
            if errorMag > 0.001 {
                // Use the tunable gains from config
                var kpAtt: Float = cfg.attitudePID.kp
                var kdAtt: Float = cfg.attitudePID.kd
                
                // Scale recovery strength by assist level
                if isEmergency {
                    // At assist=99: ~3x boost, at assist=50: 1.5x boost, at assist=0: no boost
                    let emergencyBoost = 1.0 + assistLevel * 2.0
                    kpAtt *= emergencyBoost
                    kdAtt *= emergencyBoost * 1.5  // Even more damping
                }
                // Progressive gain boost for moderate tilts (scaled by assist)
                else if tiltAngle > 5.0 {
                    let tiltBasedBoost = 1.0 + (tiltAngle - 5.0) / 20.0
                    let assistScaledBoost = 1.0 + (tiltBasedBoost - 1.0) * assistLevel
                    kpAtt *= assistScaledBoost
                    kdAtt *= assistScaledBoost
                }
                
                let angVel = simd_float3(body.angularVelocity.x, body.angularVelocity.y, body.angularVelocity.z)
                let angSpeed = simd_length(angVel)
                
                // Add strong damping to prevent oscillations
                torque = attitudeError * kpAtt - angVel * kdAtt
                
                // Spin brake (strength scaled by assist level)
                let spinThreshold: Float = 0.5 / (1.0 + assistLevel)  // Lower threshold at high assist
                if angSpeed > spinThreshold {
                    let brakeStrength = 30.0 * (1.0 + assistLevel * 2.0)  // Up to 3x at assist=100
                    torque = torque - angVel * (angSpeed * brakeStrength)
                }
                
                // Limit maximum torque (scales with assist)
                let baseTorque: Float = 200.0
                let maxTorque: Float = baseTorque * (1.0 + assistLevel * 0.5)  // Up to 300 at assist=100
                let torqueMag = simd_length(torque)
                if torqueMag > maxTorque {
                    torque = (torque / torqueMag) * maxTorque
                }
            }
            
            body.applyTorque(SCNVector4(torque.x, torque.y, torque.z, 1.0), asImpulse: false)
        }
        
        // === APPLY MAIN THRUST ===
        // Only apply thrust if not landed
        if rt.phase != .landed {
            let nozzleWorldPos = nozzle.presentation.worldPosition
            let thrustForce = desiredThrustDir * thrust
            body.applyForce(SCNVector3(thrustForce), at: nozzleWorldPos, asImpulse: false)
        }
        
        // === FUEL CONSUMPTION ===
        // Only consume fuel if engines are running
        if rt.phase != .landed {
            let mdot = max(0, thrust) / (cfg.isp * cfg.g0)
            rt.fuelMass = max(0, rt.fuelMass - mdot * dtf)
            body.mass = CGFloat(mass)
        }
        
        // === AERODYNAMICS ===
        if cfg.windEnabled {
            let windVel = cfg.windAtGround
            let relativeVel = velocity - windVel
            let speed = simd_length(relativeVel)
            
            if speed > 0.1 {
                let dragDir = -relativeVel / speed
                let dynamicPressure = 0.5 * cfg.airDensity * speed * speed
                let dragForce = dragDir * (dynamicPressure * cfg.Cd * cfg.area)
                body.applyForce(SCNVector3(dragForce), asImpulse: false)
            }
        }
        
        // === ADAPTIVE DAMPING (scaled by assist level) ===
        var angDamping: CGFloat = 0.5 + CGFloat(assistLevel * 0.2)  // Base: 0.5-0.7 depending on assist
        
        // AT 100% ASSIST: MAXIMUM DAMPING - Acts like it's locked in place
        if assistLevel >= 0.99 {
            angDamping = 0.98  // Nearly perfect stabilization
        } else if rt.phase == .touchdown {
            angDamping = 0.9
        } else if isEmergency {
            // At assist=99: 0.95, at assist=50: 0.75, at assist=0: 0.5
            angDamping = CGFloat(0.5 + assistLevel * 0.45)
        } else if tiltAngle > 5.0 {
            let tiltIncrease = CGFloat((tiltAngle - 5.0) / 50.0) * CGFloat(assistLevel)
            angDamping = angDamping + tiltIncrease
        }
        
        body.angularDamping = angDamping
        body.damping = CGFloat(0.1 + assistLevel * 0.15)  // Linear damping also scales
        
        // Periodic status (more frequent at low altitude)
        let logInterval = altitude < 2.0 ? 20 : 60
        if frameCount % logInterval == 0 {
            print("🚀 Frame \(frameCount): Alt=\(String(format: "%.2f", altitude))m, Vz=\(String(format: "%.2f", velocity.y))m/s, DVz=\(String(format: "%.2f", desiredVz))m/s, Thrust=\(String(format: "%.0f", thrust))N")
        }
    }
    
    func reset(rocket: SCNNode, initialPosition: simd_float3) {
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
        
        print("🔄 Simulation reset - Rocket at: \(initialPosition)")
    }
}
