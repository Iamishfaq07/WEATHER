"use client";
import { Guide } from "./Language";
import { useEffect, useState } from "react";
import type { components } from "./api";
type Manifest = components["schemas"]["Radar"];
export function Radar() {
  const [data, setData] = useState<Manifest>();
  const [index, seek] = useState(0);
  const [error, fail] = useState(false);
  const [retry, reload] = useState(0);
  const [images, setImages] = useState<Record<number, string>>({});
  const [broken, missing] = useState(false);
  const [now, setNow] = useState(Date.now());
  const [play, playing] = useState(false);
  useEffect(() => {
    const abort = new AbortController();
    const timer = setInterval(() => setNow(Date.now()), 30000);
    const update = () => {
      if (document.hidden) return;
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
          if (abort.signal.aborted) return;
          fail(false);
          missing(false);
          playing(false);
          const available = r.frames.filter(
            (f) => r.tiles_available && r.tile_times?.includes(f.time),
          );
          seek(Math.max(0, available.length - 1));
          setImages((old) =>
            Object.fromEntries(
              Object.entries(old).filter(([key]) =>
                available.some((f) => String(f.time) === key),
              ),
            ),
          );
          setData(r);
        })
        .catch(() => {
          if (!abort.signal.aborted) fail(true);
        });
    };
    update();
    const poll = setInterval(update, 300000);
    document.addEventListener("visibilitychange", update);
    return () => {
      document.removeEventListener("visibilitychange", update);
      clearInterval(poll);
      clearInterval(timer);
      abort.abort();
    };
  }, [retry]);
  const frames =
    data?.frames.filter(
      (f) => data.tiles_available && data.tile_times?.includes(f.time),
    ) ?? [];
  const frame = frames[index];
  useEffect(() => {
    if (!frame || broken) return;
    let active = true;
    for (const i of new Set([
      index,
      (index + 1) % frames.length,
      (index + frames.length - 1) % frames.length,
    ])) {
      const time = frames[i].time;
      if (images[time]) continue;
      const img = new Image();
      img.onload = () => {
        if (active) setImages((old) => ({ ...old, [time]: img.src }));
      };
      img.onerror = () => {
        if (active && time === frame.time) {
          playing(false);
          missing(true);
        }
      };
      fetch("/api/pilot/radar/" + time + ".png", {
        cache: "no-store",
        signal: AbortSignal.timeout(7000),
      })
        .then(async (r) => {
          if (!r.ok) throw Error();
          const reader = new FileReader();
          reader.onload = () => {
            if (active) img.src = String(reader.result);
          };
          reader.onerror = () => img.dispatchEvent(new Event("error"));
          reader.readAsDataURL(await r.blob());
        })
        .catch(() => img.dispatchEvent(new Event("error")));
    }
    return () => {
      active = false;
    };
  }, [index, data, broken, retry]);
  useEffect(() => {
    if (!play || !frame || !images[frame.time]) return;
    const t = setInterval(() => seek((i) => (i + 1) % frames.length), 1000);
    return () => clearInterval(t);
  }, [play, data, index, images]);
  if (!data)
    return (
      <p>
        {error
          ? "Past radar unavailable. Coverage is unverified."
          : "Loading stored radar…"}
      </p>
    );

  const stamp = (ms: number) =>
    new Date(ms).toLocaleString("en-IN", {
      timeZone: "Asia/Kolkata",
      dateStyle: "medium",
      timeStyle: "short",
    }) + " IST";
  const age = (time: number) =>
    Math.max(0, Math.floor((now - time * 1000) / 60000));
  if (!frame || broken || !images[frame.time])
    return (
      <section className="radar">
        <h2>
          {!frame
            ? "Radar images disabled — J&K coverage unverified"
            : broken
              ? "Frame unavailable · coverage unverified"
              : "Loading past frame…"}
        </h2>
        <p>
          Weather data by RainViewer ·{" "}
          {now >= Date.parse(data.valid_until) ? "Expired · " : ""}Retrieved{" "}
          {stamp(Date.parse(data.retrieved_at))}
        </p>
        <p>
          {data.frames
            .map((f) => stamp(f.time * 1000) + " · " + age(f.time) + " min ago")
            .join(" / ")}
        </p>
        <button
          onClick={() => {
            missing(false);
            reload((v) => v + 1);
          }}
        >
          Retry
        </button>
      </section>
    );
  return (
    <section className="radar">
      <h2>Past radar · coverage unverified</h2>
      <Guide layer="radar" />
      <div className="radarMap">
        <img
          key={frame.time}
          src={images[frame.time]}
          alt="Past radar reflectivity. Blank areas may lack coverage."
          onError={() => {
            playing(false);
            missing(true);
          }}
        />
        <span style={{ left: "59.46%", top: "9.6%" }}>• Srinagar</span>
        <span style={{ left: "61.58%", top: "67.4%" }}>• Jammu</span>
        {broken && (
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
          max={frames.length - 1}
          value={index}
          onChange={(e) => {
            playing(false);
            seek(Number(e.target.value));
          }}
        />
        <strong>│ NOW · {age(frame.time)} min ago</strong>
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
            <i style={{ background: s }} /> {v} dBZ ·{" "}
            {v === "20" ? "light" : v === "40" ? "moderate" : "heavy"}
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
