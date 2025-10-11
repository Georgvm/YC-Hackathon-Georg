//
//  StateEstimation.swift
//  YC-Hackathon-Georg
//
//  Complementary filter for attitude and position estimation
//

import Foundation
import simd

// MARK: - Attitude & Position Filter

final class AttPosFilter {
    var vel: simd_float3 = .zero
    var pos: simd_float3 = .zero
    var alt: Float = 0
    var upWorld: simd_float3 = [0, 1, 0]
    
    func step(imu: IMUSample, gps: GPSSample?, dt: Float) {
        // Attitude: assume upWorld ≈ -accel (when thrust small). Blend slowly.
        let accelMag = simd_length(imu.accel)
        if accelMag > 1e-3 {
            let upMeas = simd_normalize(-imu.accel)
            let alpha: Float = 0.05
            upWorld = simd_normalize(upWorld * (1 - alpha) + upMeas * alpha)
        }
        
        // Position & velocity (dead reckoning + GPS/baro correction)
        pos += vel * dt
        
        if let g = gps {
            // Blend GPS position (lateral only)
            let alpha: Float = 0.1
            pos = pos * (1 - alpha) + [g.pos.x, pos.y, g.pos.z] * alpha
            // Blend barometer altitude
            alt = 0.9 * alt + 0.1 * g.alt
            pos.y = alt
        }
    }
    
    func reset() {
        vel = .zero
        pos = .zero
        alt = 0
        upWorld = [0, 1, 0]
    }
}

