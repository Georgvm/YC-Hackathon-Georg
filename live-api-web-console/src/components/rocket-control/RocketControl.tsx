/**
 * Rocket Control Component
 * Displays telemetry data and provides session management for rocket control
 */

import { useEffect, useState } from 'react';
import { RocketAPI, RocketTelemetry } from '../../lib/rocket-api';
import './rocket-control.scss';

interface RocketControlProps {
  rocketAPI: RocketAPI;
}

const HARDCODED_SESSION_ID = 'rocket_12345';

export default function RocketControl({ rocketAPI }: RocketControlProps) {
  const [sessionId, setSessionId] = useState<string | null>(null);
  const [telemetry, setTelemetry] = useState<RocketTelemetry | null>(null);
  const [isConnected, setIsConnected] = useState(false);

  // Auto-connect to hardcoded session on mount
  useEffect(() => {
    if (!rocketAPI.getSessionId()) {
      rocketAPI.setSessionId(HARDCODED_SESSION_ID);
      setSessionId(HARDCODED_SESSION_ID);
      console.log(
        '🔒 Auto-connected to hardcoded session:',
        HARDCODED_SESSION_ID
      );
    }
  }, [rocketAPI]);

  // Poll telemetry when connected
  useEffect(() => {
    if (!sessionId) {
      setIsConnected(false);
      return;
    }

    setIsConnected(true);

    const interval = setInterval(async () => {
      try {
        const data = await rocketAPI.getTelemetryRaw();
        if (data) {
          setTelemetry(data);
        }
      } catch (error) {
        console.error('Error fetching telemetry:', error);
      }
    }, 100); // 10Hz

    return () => clearInterval(interval);
  }, [sessionId, rocketAPI]);

  const handleConnect = () => {
    rocketAPI.setSessionId(HARDCODED_SESSION_ID);
    setSessionId(HARDCODED_SESSION_ID);
    console.log('✅ Connected to session:', HARDCODED_SESSION_ID);
  };

  const handleDisconnect = () => {
    setSessionId(null);
    setTelemetry(null);
    console.log('❌ Disconnected from session');
  };

  const copyToClipboard = () => {
    navigator.clipboard
      .writeText(HARDCODED_SESSION_ID)
      .then(() => alert('Session ID copied to clipboard!'))
      .catch((err) => console.error('Failed to copy:', err));
  };

  const getPhaseColor = (phase: string): string => {
    switch (phase) {
      case 'landed':
        return '#4caf50';
      case 'crashed':
        return '#f44336';
      case 'boostback':
        return '#2196f3';
      case 'entry':
        return '#00bcd4';
      case 'landing':
        return '#ff9800';
      case 'touchdown':
        return '#9c27b0';
      default:
        return '#757575';
    }
  };

  const getEngineColor = (enabled: boolean): string => {
    return enabled ? '#4caf50' : '#f44336';
  };

  return (
    <div className='rocket-control'>
      <div className='rocket-header'>
        <h2>🚀 Rocket Control</h2>
      </div>

      <div className='session-control'>
        <div className='session-info'>
          <div
            className={`status-indicator ${isConnected ? 'connected' : 'disconnected'}`}
          >
            ● {isConnected ? 'Connected' : 'Ready'}
          </div>
          <div className='session-id'>
            <span className='label'>Session:</span>
            <code>{HARDCODED_SESSION_ID}</code>
            <button className='copy-button' onClick={copyToClipboard}>
              📋
            </button>
          </div>
        </div>
        {!isConnected && (
          <button className='create-button' onClick={handleConnect}>
            Connect to Session
          </button>
        )}
        {isConnected && (
          <button className='disconnect-button' onClick={handleDisconnect}>
            Disconnect
          </button>
        )}
      </div>

      {isConnected && telemetry && (
        <>
          <div className='telemetry-panel'>
            <h3>Flight Telemetry</h3>
            <div className='telemetry-grid'>
              <div className='telemetry-item'>
                <div className='telemetry-label'>Altitude</div>
                <div className='telemetry-value'>
                  {telemetry.altitude.toFixed(2)} m
                </div>
              </div>

              <div className='telemetry-item'>
                <div className='telemetry-label'>Vertical Speed</div>
                <div className='telemetry-value'>
                  {telemetry.verticalSpeed.toFixed(2)} m/s
                </div>
              </div>

              <div className='telemetry-item'>
                <div className='telemetry-label'>Horizontal Speed</div>
                <div className='telemetry-value'>
                  {telemetry.horizontalSpeed !== undefined
                    ? telemetry.horizontalSpeed.toFixed(2)
                    : '0.00'}{' '}
                  m/s
                </div>
              </div>

              <div className='telemetry-item'>
                <div className='telemetry-label'>Horizontal Position</div>
                <div className='telemetry-value'>
                  {telemetry.horizontalPosition !== undefined
                    ? telemetry.horizontalPosition.toFixed(2)
                    : '0.00'}{' '}
                  m
                </div>
              </div>

              <div className='telemetry-item'>
                <div className='telemetry-label'>Tilt Angle</div>
                <div className='telemetry-value'>
                  {telemetry.tiltAngle.toFixed(1)}°
                </div>
              </div>

              <div className='telemetry-item'>
                <div className='telemetry-label'>Total Thrust</div>
                <div className='telemetry-value'>
                  {telemetry.thrust.toFixed(0)} N
                </div>
              </div>

              <div className='telemetry-item'>
                <div className='telemetry-label'>Phase</div>
                <div
                  className='telemetry-value phase'
                  style={{ color: getPhaseColor(telemetry.phase) }}
                >
                  {telemetry.phase.toUpperCase()}
                </div>
              </div>

              <div className='telemetry-item'>
                <div className='telemetry-label'>Fuel</div>
                <div className='telemetry-value'>
                  {telemetry.fuelPercentage.toFixed(1)}%
                </div>
              </div>

              <div className='telemetry-item'>
                <div className='telemetry-label'>Control Mode</div>
                <div className='telemetry-value'>
                  {telemetry.controlMode?.toUpperCase() || 'AUTO'}
                </div>
              </div>
            </div>
          </div>

          {/* Engine Status Panel - Always show with fallback */}
          <div className='telemetry-panel'>
            <h3>
              Multi-Engine Status (
              {telemetry.controlMode?.toUpperCase() || 'AUTO'} mode)
            </h3>
            {telemetry.engines && telemetry.engines.length > 0 ? (
              <div className='engine-grid'>
                {telemetry.engines.map((engine, idx) => (
                  <div key={idx} className='engine-item'>
                    <div className='engine-header'>
                      <span className='engine-name'>
                        {['Left', 'Center', 'Right'][idx]} Engine
                      </span>
                      <span
                        className='engine-status'
                        style={{ color: getEngineColor(engine.isEnabled) }}
                      >
                        {engine.isEnabled ? '● ENABLED' : '● DISABLED'}
                      </span>
                    </div>
                    <div className='engine-thrust'>
                      {engine.currentThrust.toFixed(0)} N
                    </div>
                    <div className='engine-detail'>
                      Target: {engine.targetThrust.toFixed(0)} N (
                      {engine.thrustPercent.toFixed(1)}%)
                    </div>
                    <div className='engine-bar'>
                      <div
                        className='engine-bar-fill'
                        style={{
                          width: `${engine.thrustPercent}%`,
                          backgroundColor: engine.isEnabled
                            ? '#4caf50'
                            : '#f44336',
                        }}
                      />
                    </div>
                  </div>
                ))}
              </div>
            ) : (
              <div className='no-engine-data'>
                <p>⚠️ Engine data not available from this session</p>
                <p
                  style={{
                    fontSize: '0.85rem',
                    color: '#888',
                    marginTop: '0.5rem',
                  }}
                >
                  Restart the iOS app to enable per-engine telemetry
                </p>
              </div>
            )}
          </div>
        </>
      )}

      {isConnected && !telemetry && (
        <div className='no-telemetry'>
          <p>Waiting for telemetry data...</p>
        </div>
      )}

      {!isConnected && (
        <div className='instructions'>
          <h3>Getting Started</h3>
          <p>
            Connected to hardcoded demo session
            <br />
            Click "Connect to Session" to start viewing telemetry
            <br />
            Use voice commands like "start landing" or "check telemetry"
          </p>
        </div>
      )}
    </div>
  );
}
