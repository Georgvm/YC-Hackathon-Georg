/**
 * Copyright 2024 Google LLC
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */

import { useEffect, useMemo, useRef, useState } from "react";
import "./App.scss";
import { LiveAPIProvider } from "./contexts/LiveAPIContext";
import SidePanel from "./components/side-panel/SidePanel";
import { Altair } from "./components/altair/Altair";
import ControlTray from "./components/control-tray/ControlTray";
import RocketControl from "./components/rocket-control/RocketControl";
import CrewPanel from "./components/crew/CrewPanel";
import cn from "classnames";
import { LiveClientOptions } from "./types";
import { RocketAPI } from "./lib/rocket-api";
import { getRocketToolDeclarations, executeRocketFunction, ROCKET_SYSTEM_INSTRUCTIONS } from "./lib/rocket-tools";
import { useLiveAPIContext } from "./contexts/LiveAPIContext";

const API_KEY = process.env.REACT_APP_GEMINI_API_KEY as string;
if (typeof API_KEY !== "string") {
  throw new Error("set REACT_APP_GEMINI_API_KEY in .env");
}

const apiOptions: LiveClientOptions = {
  apiKey: API_KEY,
};

function AppContent() {
  // this video reference is used for displaying the active stream, whether that is the webcam or screen capture
  // feel free to style as you see fit
  const videoRef = useRef<HTMLVideoElement>(null);
  // either the screen capture, the video or null, if null we hide it
  const [videoStream, setVideoStream] = useState<MediaStream | null>(null);
  
  const { client, setConfig } = useLiveAPIContext();
  const rocketAPI = useMemo(() => new RocketAPI(), []);

  // Set up rocket control tools and system instructions
  useEffect(() => {
    const toolDeclarations = getRocketToolDeclarations();
    
    setConfig({
      systemInstruction: {
        parts: [{ text: ROCKET_SYSTEM_INSTRUCTIONS }]
      },
      tools: [{ functionDeclarations: toolDeclarations }],
    });

    // Set up tool call handler
    client.setToolCallHandler(async (functionName, args) => {
      console.log(`🚀 Tool call: ${functionName}`, args);
      return await executeRocketFunction(rocketAPI, functionName, args);
    });
  }, [client, setConfig, rocketAPI]);

  return (
    <div className="streaming-console">
      <SidePanel />
      <main>
        <div className="main-app-area">
          {/* Rocket Control Interface */}
          <RocketControl rocketAPI={rocketAPI} />
          
          {/* Altair Visualization */}
          <Altair />

          {/* AI Crew Control (no avatar) */}
          <div style={{ marginTop: 16 }}>
            <CrewPanel />
          </div>
          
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
        >
          {/* put your own buttons here */}
        </ControlTray>
      </main>
    </div>
  );
}

function App() {
  return (
    <div className="App">
      <LiveAPIProvider options={apiOptions}>
        <AppContent />
      </LiveAPIProvider>
    </div>
  );
}

export default App;
