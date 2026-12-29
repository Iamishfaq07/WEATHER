"use client";
import { useEffect, useState } from "react";
import type { components } from "./api";
type Manifest = components["schemas"]["Radar"];
export function Radar() {
  const [data, setData] = useState<Manifest>();
  const [index, seek] = useState(0);
  const [error, fail] = useState(false);
  const [broken, missing] = useState<number>();
  const [now, setNow] = useState(Date.now());
  const [play, playing] = useState(false);
  useEffect(() => {
    const abort = new AbortController();
    const timer = setInterval(() => setNow(Date.now()), 30000);
    fetch("/api/pilot/radar", {
      cache: "no-store",
      signal: AbortSignal.any([abort.signal, AbortSignal.timeout(7000)]),
    })
      .then(async (res) => {
        const r: Manifest = await res.json();
        if (
          !res.ok ||
          r.kind !== "radar_observation" ||
          !r.frames?.length ||
          r.frames.some((f) => f.time * 1000 > Date.now())
        )
          throw Error();
        seek(r.frames.length - 1);
        setData(r);
      })
      .catch(() => fail(true));
    return () => {
      clearInterval(timer);
      abort.abort();
    };
  }, []);
  useEffect(() => {
    if (!play || !data) return;
    const t = setInterval(
      () => seek((i) => (i + 1) % data.frames.length),
      1000,
    );
    return () => clearInterval(t);
  }, [play, data]);
  if (!data)
    return (
      <p>
        {error
          ? "Past radar unavailable. Coverage is unverified."
          : "Loading stored radar…"}
      </p>
    );
  const frame = data.frames[index];
  const stamp = (ms: number) =>
    new Date(ms).toLocaleString("en-IN", {
      timeZone: "Asia/Kolkata",
      dateStyle: "medium",
      timeStyle: "short",
    }) + " IST";
  return (
    <section className="radar">
      <h2>Past radar · coverage unverified</h2>
      <div className="radarMap">
        <img
          key={frame.time}
          src={"/api/pilot/radar/" + frame.time + ".png"}
          alt="Past radar reflectivity. Blank areas may lack coverage."
          onError={() => missing(frame.time)}
        />
        <span style={{ left: "59.46%", top: "9.6%" }}>• Srinagar</span>
        <span style={{ left: "61.58%", top: "67.4%" }}>• Jammu</span>
        {broken === frame.time && (
          <span style={{ left: "15%", top: "45%" }}>Frame unavailable</span>
        )}
        <b>
          {stamp(frame.time * 1000)}
          <br />
          Weather data by RainViewer
        </b>
      </div>
      <div className="modes">
        <button aria-pressed={play} onClick={() => playing(!play)}>
          {play ? "Pause" : "Play"}
        </button>
        <input
          aria-label="Past radar hour"
          aria-valuetext={stamp(frame.time * 1000)}
          type="range"
          min="0"
          max={data.frames.length - 1}
          value={index}
          onChange={(e) => {
            playing(false);
            seek(Number(e.target.value));
          }}
        />
        <strong>│ NOW</strong>
      </div>
      <p>Reflectivity · rain / snow</p>
      <div className="modes">
        {[
          ["20", "#00a3e0", "#7fbfff"],
          ["40", "#ffaa00", "#2f6fff"],
          ["50", "#c10000", "#0f4fff"],
        ].map(([v, c, s]) => (
          <span key={v}>
            <i style={{ background: c }} />
            <i style={{ background: s }} /> {v} dBZ
          </span>
        ))}
      </div>
      <p>
        {now >= Date.parse(data.valid_until) ? "Expired · " : ""}Retrieved{" "}
        {stamp(Date.parse(data.retrieved_at))} · valid to{" "}
        {stamp(Date.parse(data.valid_until))}. Blank areas may lack coverage.
      </p>
    </section>
  );
}
