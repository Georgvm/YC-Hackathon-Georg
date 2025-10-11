//
//  PhysicsHelpers.swift
//  YC-Hackathon-Georg
//
//  Physics calculation utilities for rocket simulation
//

import Foundation
import simd
import SceneKit

// MARK: - Drag Force

func dragForce(vel: simd_float3, cfg: RocketConfig) -> simd_float3 {
    let v = simd_length(vel)
    if v < 1e-3 { return .zero }
    
    let dir = -vel / v
    let q = 0.5 * cfg.airDensity * v * v  // dynamic pressure
    return dir * (q * cfg.Cd * cfg.area)
}

// MARK: - Wind Velocity

func windVelocity(t: Float, cfg: RocketConfig) -> simd_float3 {
    guard cfg.windEnabled else { return .zero }
    
    // Simple sinusoidal gust
    let gustMag = cfg.gustMax * sin(t / cfg.gustTime * 2 * .pi)
    let gustDir: simd_float3 = simd_normalize([0.6, 0, -0.8])
    return cfg.windAtGround + gustDir * gustMag
}

// MARK: - Fuel Consumption

// Rocket mass update from thrust (T) and Isp: m_dot = - T / (Isp * g0)
func consumeFuel(thrustN: Float, dt: Float, cfg: RocketConfig, rt: RocketRuntime) {
    let mdot = max(0, thrustN) / (cfg.isp * cfg.g0)
    rt.fuelMass = max(0, rt.fuelMass - mdot * dt)
}

func currentMass(cfg: RocketConfig, rt: RocketRuntime) -> Float {
    cfg.dryMass + rt.fuelMass
}

// MARK: - Gimbal Limiter

func limitGimbal(desiredWorld: simd_float3, rocketUp: simd_float3, maxDeg: Float) -> simd_float3 {
    let maxRad = maxDeg * .pi / 180
    let dot = simd_dot(rocketUp, desiredWorld)
    let angle = acos(clamp(dot, min: -1, max: 1))
    
    if angle <= maxRad { return desiredWorld }
    
    // Rotate rocketUp toward desiredWorld by maxRad
    let axis = simd_normalize(simd_cross(rocketUp, desiredWorld))
    let rot = simd_float3x3(simd_quatf(angle: maxRad, axis: axis))
    return simd_normalize(rot * rocketUp)
}

// MARK: - Utility Functions

func clamp<T: Comparable>(_ value: T, min minValue: T, max maxValue: T) -> T {
    return min(max(value, minValue), maxValue)
}

