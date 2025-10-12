//
//  TrajectoryLibrary.swift
//  YC-Hackathon-Georg
//
//  Trajectory library-based landing guidance system
//  Pre-computed landing profiles with continuous selection and replanning
//

import Foundation
import simd

// MARK: - Trajectory Profile

/// A pre-computed landing trajectory profile
struct TrajectoryProfile {
    let name: String
    let description: String
    
    // Velocity profile: maps altitude ranges to target vertical velocities
    let velocityPoints: [(altitude: Float, targetVz: Float)]
    
    // Lateral correction strength (0.0 = gentle, 1.0 = aggressive)
    let lateralCorrectionStrength: Float
    
    // Preferred hover altitude for this profile
    let hoverAltitude: Float
    
    // Descent aggressiveness multiplier
    let aggressiveness: Float
    
    /// Get target vertical velocity for given altitude
    func targetVerticalVelocity(altitude: Float) -> Float {
        // Handle edge cases
        guard !velocityPoints.isEmpty else { return -0.5 }
        
        // Below lowest point - use lowest target
        if altitude <= velocityPoints.first!.altitude {
            return velocityPoints.first!.targetVz
        }
        
        // Above highest point - use highest target
        if altitude >= velocityPoints.last!.altitude {
            return velocityPoints.last!.targetVz
        }
        
        // Find surrounding points for interpolation
        for i in 0..<(velocityPoints.count - 1) {
            let lower = velocityPoints[i]
            let upper = velocityPoints[i + 1]
            
            if altitude >= lower.altitude && altitude <= upper.altitude {
                // Linear interpolation
                let t = (altitude - lower.altitude) / (upper.altitude - lower.altitude)
                return lower.targetVz + t * (upper.targetVz - lower.targetVz)
            }
        }
        
        return -0.5 // Fallback
    }
}

// MARK: - Profile Library

struct TrajectoryLibrary {
    
    /// Conservative profile: Slow, safe descent with high hover
    static let conservative = TrajectoryProfile(
        name: "conservative",
        description: "Slow and steady - prioritizes safety over speed",
        velocityPoints: [
            (altitude: 0.0, targetVz: -0.2),   // Very gentle final touchdown
            (altitude: 0.8, targetVz: -0.25),  // Ultra-gentle approach
            (altitude: 1.5, targetVz: -0.4),   // Slow final descent
            (altitude: 3.0, targetVz: -0.6),   // Gentle mid-descent
            (altitude: 5.0, targetVz: -0.8),   // Moderate descent
            (altitude: 8.0, targetVz: -1.0),   // Initial descent
            (altitude: 15.0, targetVz: -1.0)   // Max descent rate
        ],
        lateralCorrectionStrength: 0.3,
        hoverAltitude: 5.0,
        aggressiveness: 0.3
    )
    
    /// Balanced profile: Medium speed, good for demonstrations
    static let balanced = TrajectoryProfile(
        name: "balanced",
        description: "Balanced approach - good speed and stability",
        velocityPoints: [
            (altitude: 0.0, targetVz: -0.2),   // Gentle touchdown
            (altitude: 0.8, targetVz: -0.3),   // Final approach
            (altitude: 1.5, targetVz: -0.5),   // Slowing down
            (altitude: 3.0, targetVz: -0.9),   // Moderate descent
            (altitude: 5.0, targetVz: -1.3),   // Medium speed
            (altitude: 8.0, targetVz: -1.6),   // Faster descent
            (altitude: 15.0, targetVz: -1.8)   // Initial fast approach
        ],
        lateralCorrectionStrength: 0.5,
        hoverAltitude: 4.0,
        aggressiveness: 0.5
    )
    
    /// Aggressive profile: Fast landing, minimal hover time
    static let aggressive = TrajectoryProfile(
        name: "aggressive",
        description: "Fast landing - experienced pilots only",
        velocityPoints: [
            (altitude: 0.0, targetVz: -0.25),  // Still gentle touchdown
            (altitude: 0.8, targetVz: -0.4),   // Quick final
            (altitude: 1.5, targetVz: -0.8),   // Fast approach
            (altitude: 3.0, targetVz: -1.5),   // Rapid descent
            (altitude: 5.0, targetVz: -2.0),   // Very fast
            (altitude: 8.0, targetVz: -2.3),   // Maximum speed
            (altitude: 15.0, targetVz: -2.5)   // Aggressive approach
        ],
        lateralCorrectionStrength: 0.7,
        hoverAltitude: 3.0,
        aggressiveness: 0.8
    )
    
    /// Fuel-efficient profile: Optimized for minimum fuel consumption
    static let fuelEfficient = TrajectoryProfile(
        name: "fuel_efficient",
        description: "Fuel-optimized - minimal hover, efficient descent",
        velocityPoints: [
            (altitude: 0.0, targetVz: -0.2),   // Gentle final
            (altitude: 0.8, targetVz: -0.35),  // Controlled approach
            (altitude: 1.5, targetVz: -0.7),   // Steady descent
            (altitude: 3.0, targetVz: -1.2),   // Efficient mid-descent
            (altitude: 5.0, targetVz: -1.6),   // Optimal speed
            (altitude: 8.0, targetVz: -1.8),   // Fast initial
            (altitude: 15.0, targetVz: -2.0)   // Quick start to minimize hover
        ],
        lateralCorrectionStrength: 0.4,
        hoverAltitude: 3.5,
        aggressiveness: 0.6
    )
    
    /// Get profile by name
    static func profile(named name: String) -> TrajectoryProfile {
        switch name.lowercased() {
        case "conservative":
            return conservative
        case "balanced":
            return balanced
        case "aggressive":
            return aggressive
        case "fuel_efficient", "fuel-efficient":
            return fuelEfficient
        default:
            print("⚠️ Unknown profile '\(name)', using balanced")
            return balanced
        }
    }
    
    /// All available profiles
    static let allProfiles = [conservative, balanced, aggressive, fuelEfficient]
}

// MARK: - Trajectory Selector

struct TrajectorySelector {
    
    /// Select target velocity based on current state and profile
    /// Returns (targetVz, lateralCorrectionFactor)
    static func selectTarget(
        altitude: Float,
        verticalSpeed: Float,
        lateralError: Float,
        tiltAngle: Float,
        fuelPercent: Float,
        phase: Phase,
        profile: TrajectoryProfile,
        aggressiveness: Float // 0-100
    ) -> (targetVz: Float, lateralFactor: Float) {
        
        // Normalize aggressiveness to 0.0-1.0
        let aggNorm = clamp(aggressiveness / 100.0, min: 0.0, max: 1.0)
        
        // Get base target velocity from profile
        var baseTarget = profile.targetVerticalVelocity(altitude: altitude)
        
        // Apply aggressiveness multiplier to descent rate
        // aggNorm = 0.0 (gentle) → 0.7x speed
        // aggNorm = 0.5 (normal) → 1.0x speed  
        // aggNorm = 1.0 (max)    → 1.3x speed
        let speedMultiplier = 0.7 + aggNorm * 0.6
        baseTarget = baseTarget * speedMultiplier
        
        // Safety constraints based on current state
        var targetVz = baseTarget
        
        // If tilted significantly, slow down regardless of profile
        if tiltAngle > 8.0 {
            let safetyFactor = clamp((15.0 - tiltAngle) / 7.0, min: 0.3, max: 1.0)
            targetVz = targetVz * safetyFactor
        }
        
        // If lateral error is large, slow vertical descent to allow correction
        if lateralError > 2.0 {
            let lateralFactor = clamp(1.0 - (lateralError - 2.0) / 3.0, min: 0.5, max: 1.0)
            targetVz = targetVz * lateralFactor
        }
        
        // Low fuel warning - more conservative
        if fuelPercent < 20.0 && altitude > 2.0 {
            targetVz = targetVz * 0.8 // 20% slower to conserve fuel
        }
        
        // Phase-specific adjustments
        switch phase {
        case .boostback:
            // Normal profile behavior during boostback
            break
            
        case .entry:
            // Normal profile behavior during entry
            break
            
        case .landing:
            // Normal profile behavior during landing
            break
            
        case .touchdown:
            // Override for touchdown - always gentle regardless of profile
            targetVz = max(targetVz, -0.25)
            
        case .landed:
            targetVz = 0.0
        }
        
        // Smooth velocity changes - don't change too abruptly
        let maxDelta: Float = 0.3 // m/s per frame (at 60fps this is ~18 m/s²)
        let velocityError = targetVz - verticalSpeed
        if abs(velocityError) > maxDelta {
            targetVz = verticalSpeed + sign(velocityError) * maxDelta
        }
        
        // Calculate lateral correction factor
        // Blend profile's strength with aggressiveness
        let baseLateralFactor = profile.lateralCorrectionStrength
        let lateralFactor = baseLateralFactor * (0.7 + aggNorm * 0.3)
        
        return (targetVz: targetVz, lateralFactor: lateralFactor)
    }
    
    /// Helper function for sign
    private static func sign(_ value: Float) -> Float {
        return value >= 0 ? 1.0 : -1.0
    }
}

// MARK: - Trajectory Guidance State

/// Runtime state for trajectory guidance
class TrajectoryGuidance {
    var activeProfile: TrajectoryProfile
    var aggressiveness: Float // 0-100
    
    init(profileName: String = "balanced", aggressiveness: Float = 50.0) {
        self.activeProfile = TrajectoryLibrary.profile(named: profileName)
        self.aggressiveness = clamp(aggressiveness, min: 0.0, max: 100.0)
    }
    
    func setProfile(_ name: String) {
        activeProfile = TrajectoryLibrary.profile(named: name)
        print("📊 Trajectory profile set to: \(activeProfile.name)")
    }
    
    func setAggressiveness(_ level: Float) {
        aggressiveness = clamp(level, min: 0.0, max: 100.0)
        print("📊 Landing aggressiveness set to: \(Int(aggressiveness))%")
    }
    
    /// Get current target based on rocket state
    func getTarget(
        altitude: Float,
        verticalSpeed: Float,
        lateralError: Float,
        tiltAngle: Float,
        fuelPercent: Float,
        phase: Phase
    ) -> (targetVz: Float, lateralFactor: Float) {
        return TrajectorySelector.selectTarget(
            altitude: altitude,
            verticalSpeed: verticalSpeed,
            lateralError: lateralError,
            tiltAngle: tiltAngle,
            fuelPercent: fuelPercent,
            phase: phase,
            profile: activeProfile,
            aggressiveness: aggressiveness
        )
    }
}

