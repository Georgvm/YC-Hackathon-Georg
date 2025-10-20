import { useState } from react;
import { sendEngineCommand, Crew } from ../../lib/ai-bridge;

export default function CrewPanel() {
  const [crew, setCrew] = useState<Crew>(nav);
  const [engineId, setEngineId] = useState<number>(1);
  const [on, setOn] = useState<boolean>(true);
  const [busy, setBusy] = useState<boolean>(false);
  const [error, setError] = useState<string | null>(null);

  const handleSend = async () => {
    setBusy(true);
    setError(null);
    try {
      await sendEngineCommand(engineId, on, crew);
    } catch (e: any) {
      setError(e?.message ?? Failed);
    } finally {
      setBusy(false);
    }
  };

  return (
    <div style={{ display: flex, flexDirection: column, gap: 8 }}>
      <div style={{ fontWeight: 600 }}>AI Crew (no avatar):</div>
      <div style={{ display: flex, gap: 8 }}>
        <select value={crew} onChange={(e) => setCrew(e.target.value as Crew)}>
          <option value="nav">Nav</option>
          <option value="eng">Eng</option>
          <option value="ops">Ops</option>
        </select>
        <select value={engineId} onChange={(e) => setEngineId(Number(e.target.value))}>
          <option value={0}>Engine 0 (Left)</option>
          <option value={1}>Engine 1 (Center)</option>
          <option value={2}>Engine 2 (Right)</option>
        </select>
        <select value={on ? on : off} onChange={(e) => setOn(e.target.value === on)}>
          <option value="on">On</option>
          <option value="off">Off</option>
        </select>
        <button onClick={handleSend} disabled={busy}>
          {busy ? Sending… : Send}
        </button>
      </div>
      {error && <div style={{ color: red, fontSize: 12 }}>{error}</div>}
    </div>
  );
}
