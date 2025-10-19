/**
 * App.tsx - Minimal PipeCat Migration
 * 
 * CHANGES FROM ORIGINAL:
 * 1. Import PipecatProvider instead of LiveAPIProvider (line 19)
 * 2. Use usePipecatContext instead of useLiveAPIContext (line 28)
 * 3. Remove tool setup useEffect (lines 50-65) - now in Python server
 * 4. Change App wrapper provider (lines 101-109)
 * 
 * EVERYTHING ELSE IDENTICAL!
 */

import { useEffect, useMemo, useRef, useState } from "react";
import "./App.scss";
import { PipecatProvider, usePipecatContext } from "./contexts/PipecatContext";  // ← CHANGE 1
import SidePanel from "./components/side-panel/SidePanel";
import { Altair } from "./components/altair/Altair";
import ControlTray from "./components/control-tray/ControlTray";
import RocketControl from "./components/rocket-control/RocketControl";
import cn from "classnames";
import { RocketAPI } from "./lib/rocket-api";

function AppContent() {
  const videoRef = useRef<HTMLVideoElement>(null);
  const [videoStream, setVideoStream] = useState<MediaStream | null>(null);
  
  const { sessionId } = usePipecatContext();  // ← CHANGE 2: Just get sessionId
  const rocketAPI = useMemo(() => new RocketAPI(), []);

  // ← CHANGE 3: Replace tool setup with simple session sync
  useEffect(() => {
    if (sessionId) {
      rocketAPI.setSessionId(sessionId);
      console.log("🚀 Connected to rocket session:", sessionId);
    }
  }, [sessionId, rocketAPI]);
  // ← Tool declarations and function calling now handled by Python server!

  // Everything below this line is IDENTICAL to original
  return (
    <div className="streaming-console">
      <SidePanel />
      <main>
        <div className="main-app-area">
          <RocketControl rocketAPI={rocketAPI} />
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

        <ControlTray
          videoRef={videoRef}
          supportsVideo={true}
          onVideoStreamChange={setVideoStream}
          enableEditingSettings={true}
        />
      </main>
    </div>
  );
}

function App() {
  return (
    <div className="App">
      {/* ← CHANGE 4: PipeCat provider instead of LiveAPI */}
      <PipecatProvider serverUrl="http://localhost:7860">
        <AppContent />
      </PipecatProvider>
    </div>
  );
}

export default App;

