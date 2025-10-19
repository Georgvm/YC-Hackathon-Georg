/**
 * Copyright 2024 Google LLC
 * 
 * Main App - PipeCat Version
 * Uses PipeCat client to connect to Gemini via server instead of direct WebSocket
 */

import { useEffect, useMemo, useRef, useState } from "react";
import "./App.scss";
import { PipecatProvider, usePipecatContext } from "./contexts/PipecatContext";
import SidePanel from "./components/side-panel/SidePanel";
import { Altair } from "./components/altair/Altair";
import RocketControl from "./components/rocket-control/RocketControl";
import cn from "classnames";
import { RocketAPI } from "./lib/rocket-api";

// Note: With PipeCat, you don't need the Gemini API key in frontend
// The server handles the Gemini connection

function ControlTrayPipecat() {
  const { connected, connect, disconnect, volume } = usePipecatContext();
  const connectButtonRef = useRef<HTMLButtonElement>(null);

  useEffect(() => {
    if (!connected && connectButtonRef.current) {
      connectButtonRef.current.focus();
    }
  }, [connected]);

  return (
    <section className="control-tray">
      <nav className={cn("actions-nav", { disabled: !connected })}>
        {/* Microphone control - handled by PipeCat/Daily automatically */}
        <div className="action-button no-action outlined">
          <div style={{ fontSize: '0.7rem' }}>
            {connected ? `🎤 Live` : `🎤 Off`}
          </div>
        </div>

        {/* Volume indicator */}
        <div className="action-button no-action outlined">
          <div style={{ fontSize: '0.7rem' }}>
            Vol: {Math.round(volume * 100)}%
          </div>
        </div>
      </nav>

      <div className={cn("connection-container", { connected })}>
        <div className="connection-button-container">
          <button
            ref={connectButtonRef}
            className={cn("action-button connect-toggle", { connected })}
            onClick={connected ? disconnect : connect}
          >
            <span className="material-symbols-outlined filled">
              {connected ? "pause" : "play_arrow"}
            </span>
          </button>
        </div>
        <span className="text-indicator">
          {connected ? "Connected to PipeCat" : "Ready"}
        </span>
      </div>
    </section>
  );
}

function AppContent() {
  const videoRef = useRef<HTMLVideoElement>(null);
  const [videoStream, setVideoStream] = useState<MediaStream | null>(null);
  
  const rocketAPI = useMemo(() => new RocketAPI(), []);
  const { sessionId } = usePipecatContext();

  // Set rocket API session when available
  useEffect(() => {
    if (sessionId && rocketAPI.getSessionId() !== sessionId) {
      rocketAPI.setSessionId(sessionId);
      console.log("🚀 RocketAPI connected to session:", sessionId);
    }
  }, [sessionId, rocketAPI]);

  return (
    <div className="streaming-console">
      <SidePanel />
      <main>
        <div className="main-app-area">
          {/* Rocket Control Interface */}
          <RocketControl rocketAPI={rocketAPI} />
          
          {/* Altair Visualization - Keep for other demos */}
          <Altair />
          
          <video
            className={cn("stream", {
              hidden: !videoRef.current || !videoStream,
            })}
            ref={videoRef}
            autoPlay
            playsInline
          />
        </div>

        {/* Simplified control tray for PipeCat */}
        <ControlTrayPipecat />
      </main>
    </div>
  );
}

function App() {
  return (
    <div className="App">
      <PipecatProvider serverUrl="http://localhost:7860">
        <AppContent />
      </PipecatProvider>
    </div>
  );
}

export default App;

