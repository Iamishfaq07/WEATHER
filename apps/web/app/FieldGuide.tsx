"use client";

import { useState, useEffect } from "react";
import type { components } from "./api";
import { towns } from "./Atlas";
type Model = components["schemas"]["Estimate"];
type Data = Model | components["schemas"]["Snapshot"];
const title = (name: string) => name[0].toUpperCase() + name.slice(1);
const stamp = (t: string) =>
  new Date(t).toLocaleString("en-IN", {
    day: "numeric",
    month: "short",
    hour: "numeric",
    minute: "2-digit",
    timeZone: "Asia/Kolkata",
  }) + " IST";
const temp = (n: number, us: boolean) =>
  (us ? n * 1.8 + 32 : n).toFixed(1) + (us ? " °F" : " °C");
const quantity = (n: number, us: boolean, snow = false) =>
  us
    ? (n / (snow ? 2.54 : 25.4)).toFixed(2) + " in"
    : n + (snow ? " cm" : " mm");
const vis = (m: number, us: boolean) =>
  us
    ? (m / 1609.344).toFixed(2) + " mi"
    : m < 1000
      ? m + " m"
      : m / 1000 + " km";
function leg(d: Data, i: number, us: boolean) {
  const a = d.travel_hours[i],
    b = d.travel_hours[i + 1],
    minimum = Math.min(a.visibility_m, b.visibility_m);
  return {
    minimum,
    text:
      stamp(a.time) +
      " – " +
      stamp(b.time) +
      " · " +
      quantity(b.precipitation_mm, us) +
      " · " +
      b.probability +
      "% · " +
      vis(minimum, us) +
      " visibility" +
      (b.snowfall_cm > 0
        ? " · " + quantity(b.snowfall_cm, us, true) + " snow"
        : ""),
  };
}
export function planQuestion(d: Data, query: string, us: boolean) {
  if (!d.field_guide || (!d.demo && Date.now() >= Date.parse(d.valid_until)))
    return;
  const m = query
    .trim()
    .match(
      /^(?:if i )?leave (?:at )?(noon|(?:1[0-2]|[1-9]) ?[ap]m)[, ]+(?:and )?(?:come back|return) (?:after )?([246]) (?:hours|h)(?: later)?[?.]?$/i,
    );
  if (!m) return;
  const h =
    m[1].toLowerCase() === "noon"
      ? 12
      : (parseInt(m[1]) % 12) + (/pm$/i.test(m[1]) ? 12 : 0);
  const i =
    ((h - new Date(Date.parse(d.as_of) + 330 * 60000).getUTCHours() + 23) %
      24) +
    1;
  return (
    "Next occurrence · one hour each way. Outward " +
    leg(d, i, us).text +
    ". Return " +
    leg(d, i + Number(m[2]), us).text
  );
}
function History({ model }: { model: Model }) {
  const [index, pick] = useState(0),
    [error, fail] = useState(false);
  const frames = model.snow_images ?? [],
    frame = frames[index];
  if (!frame) return <p>Satellite images unavailable.</p>;
  return (
    <>
      <h3>Snow cover · Kashmir region</h3>
      <label>
        NASA GIBS · MODIS Terra · UTC date{" "}
        <select
          value={index}
          onChange={(e) => {
            pick(Number(e.target.value));
            fail(false);
          }}
        >
          {frames.map((f, i) => (
            <option key={f.day} value={i}>
              {f.day}
            </option>
          ))}
        </select>
      </label>
      {error ? (
        <p>Image unavailable for this date.</p>
      ) : (
        <img
          alt={"Regional daily snow index · " + frame.day}
          src={"/api/pilot/snow/" + frame.day + ".png"}
          width={256}
          height={256}
          onError={() => fail(true)}
        />
      )}
      <small>
        {frame.source} · retrieved {stamp(frame.retrieved_at)}. Clouds and gaps
        can hide snow. North up · Kashmir region. Snow index from pale yellow
        (1) to red (100). Transparent areas include cloud, missing data and
        zero. No depth or fresh snow estimate.
      </small>
    </>
  );
}
function LastVisit({ model }: { model: Model }) {
  const [note, set] = useState("");
  useEffect(() => {
    const key =
      "seen-v1:" +
      model.place_id +
      ":" +
      model.grid_point.join(",") +
      ":" +
      model.elevation_m;
    try {
      const old = JSON.parse(localStorage.getItem(key) ?? "{}");
      if (old.at === model.retrieved_at) {
        set(old.note ?? "");
        return;
      }
      if (Date.parse(old.at) > Date.parse(model.retrieved_at)) return;
      const change = model.travel_hours
        .slice(1, 25)
        .find((h) => old.hours?.[h.time] && old.hours[h.time] !== h.condition);
      const text = change
        ? "Since " +
          stamp(old.at) +
          " · " +
          stamp(change.time) +
          " changed from " +
          old.hours[change.time] +
          " to " +
          change.condition
        : "";
      set(text);
      localStorage.setItem(
        key,
        JSON.stringify({
          at: model.retrieved_at,
          note: text,
          hours: Object.fromEntries(
            model.travel_hours.map((h) => [h.time, h.condition]),
          ),
        }),
      );
    } catch {}
  }, [model]);
  return note ? <p>{note} · Open-Meteo estimate</p> : null;
}
function Family({ model }: { model: Model }) {
  const [name, choose] = useState(""),
    [place, show] = useState<Model | null>(null);
  useEffect(() => {
    try {
      const id = localStorage.getItem("family-town");
      if (id && towns.includes(id)) choose(id);
    } catch {}
  }, []);
  useEffect(() => {
    let active = true;
    show(null);
    if (name)
      fetch("/api/pilot/weather/" + name, {
        cache: "no-store",
        signal: AbortSignal.timeout(8000),
      })
        .then((r) => (r.ok ? r.json() : null))
        .then((m) => {
          if (
            active &&
            m?.place_id === name &&
            m.kind === "model_estimate" &&
            m.demo === false &&
            m.source_id === "open-meteo-blend-v1" &&
            Date.parse(m.as_of) <= Date.now() &&
            Date.parse(m.valid_until) > Date.now() &&
            m.hourly?.length === 24
          )
            show(m);
        })
        .catch(() => {});
    return () => {
      active = false;
    };
  }, [name, model.retrieved_at]);
  return (
    <>
      <label>
        Family town{" "}
        <select
          value={name}
          onChange={(e) => {
            show(null);
            choose(e.target.value);
            try {
              localStorage.setItem("family-town", e.target.value);
            } catch {}
          }}
        >
          <option value="">Off</option>
          {towns.map((x) => (
            <option key={x} value={x}>
              {title(x)}
            </option>
          ))}
        </select>
      </label>
      {name &&
        (place && Date.now() < Date.parse(place.valid_until) ? (
          <p>
            {title(name)} ·{" "}
            {place.decisions.outlook ||
            place.decisions.air_episode ||
            place.decisions.frost
              ? "Check in at home"
              : "No current check-in trigger"}{" "}
            · Open-Meteo estimate · {stamp(place.as_of)}.{" "}
            {place.decisions.air_episode
              ? "CAMS model estimate, not a CPCB station."
              : ""}{" "}
            No message sent.
          </p>
        ) : (
          <p>No fresh family forecast loaded.</p>
        ))}
    </>
  );
}
export function FieldGuide({
  data: d,
  inches: us,
}: {
  data: Data;
  inches: boolean;
}) {
  const [tab, go] = useState(0),
    [offset, leave] = useState(2),
    [gap, delay] = useState(6),
    [level, move] = useState(9),
    [ridge, angle] = useState(0);
  const key = "return-v1:" + d.kind + ":" + d.place_id;
  const [pin, save] = useState("");
  useEffect(() => {
    try {
      save(localStorage.getItem(key) ?? "");
    } catch {}
  }, [key]);
  const pinned = d.travel_hours.findIndex((h) => h.time === pin);
  const g = d.field_guide;
  if (!g || d.travel_hours.length !== 48) return null;
  const rows = d.travel_hours,
    indices = [offset, offset + gap],
    legs = indices.map((i) => leg(d, i, us)),
    wet = indices.map((i) => rows[i + 1].precipitation_mm > 0);
  const best =
    g.departures.find((x) => x.delay === gap)?.suggested[offset - 1] ?? offset;
  const light = g.morning[ridge],
    s = d.demo ? null : d.snow_scenarios,
    b = g.stability;
  const grids = d.decisions.sites
    .filter(
      (s) =>
        ["gulmarg", "kongdoori", "apharwat"].includes(s.place) && s.grid_point,
    )
    .map((s) => String(s.grid_point));
  const msg = legs.some((x) => x.minimum < 1000)
    ? "Low visibility on the " +
      (legs[0].minimum < 1000 ? "way out." : "way back.")
    : indices.some((i) => rows[i + 1].snowfall_cm > 0)
      ? "Snow on your walk."
      : wet.every(Boolean)
        ? "Precipitation both ways."
        : wet[1]
          ? "Wet on the way home."
          : wet[0]
            ? "Wet on the way out."
            : "No measurable precipitation.";
  return (
    <section className="field">
      {!d.demo && <LastVisit model={d} />}
      {pinned >= 0 && pinned + 1 < rows.length && (
        <p>
          {d.demo ? "Fictional" : "Open-Meteo estimate"} · Saved return ·{" "}
          {leg(d, pinned, us).text}
        </p>
      )}
      <details>
        <summary>Plan my return · By elevation · Readings</summary>
        <div className="fieldTabs">
          {["Out & back", "By elevation", "Home", "Readings"].map((x, i) => (
            <button key={x} aria-pressed={tab === i} onClick={() => go(i)}>
              {x}
            </button>
          ))}
        </div>
        <small>
          {title(d.place_id)} ·{" "}
          {d.demo ? "Fictional demo" : "Open-Meteo estimate · CC BY 4.0"} ·{" "}
          {stamp(d.as_of)} · valid to {stamp(d.valid_until)}
        </small>
        {tab === 0 && (
          <>
            <h3 aria-live="polite">{msg}</h3>
            {legs.map((l, i) => (
              <div key={i} className="fieldRow">
                <b>{i ? "Return" : "Outward"}</b>
                <p>{l.text}</p>
              </div>
            ))}
            <div className="departureBars" aria-hidden="true">
              {Array.from({ length: 24 }, (_, i) => {
                const total =
                  rows[i + 2].precipitation_mm +
                  rows[i + gap + 2].precipitation_mm;
                return (
                  <i
                    key={i}
                    className={i + 1 === offset ? "picked" : ""}
                    style={{ height: 6 + Math.min(32, total * 8) }}
                  />
                );
              })}
            </div>
            <small>
              Both walks · total precipitation by departure, capped at{" "}
              {quantity(4, us)}
            </small>
            <label>
              Leave · {stamp(rows[offset].time)}
              <input
                type="range"
                min={1}
                max={24}
                value={offset}
                aria-valuetext={stamp(rows[offset].time)}
                onChange={(e) => leave(+e.target.value)}
              />
            </label>
            <div className="fieldTabs">
              Start back after{" "}
              {[2, 4, 6].map((n) => (
                <button
                  key={n}
                  aria-pressed={n === gap}
                  onClick={() => delay(n)}
                >
                  {n} h
                </button>
              ))}
            </div>
            {best !== offset ? (
              <button onClick={() => leave(best)}>
                Compare {stamp(rows[best].time)} →
              </button>
            ) : (
              <p>No better option within two hours on this scale.</p>
            )}
            <button
              onClick={() => {
                const value =
                  pin === rows[offset + gap].time
                    ? ""
                    : rows[offset + gap].time;
                try {
                  localStorage.setItem(key, value);
                  save(value);
                } catch {
                  save("");
                }
              }}
            >
              {pin === rows[offset + gap].time
                ? "Remove saved return"
                : "Save return on this device"}
            </button>
            <p>
              One hour each way at this point. Compares endpoint visibility,
              hazards, total precipitation and peak hourly chance. No route
              status.
            </p>
          </>
        )}
        {tab === 1 && (
          <>
            <h3>Gulmarg by height</h3>
            {new Set(grids).size < grids.length && (
              <p>
                Some heights share a model grid. These estimates are elevation
                adjusted, not independent.
              </p>
            )}
            <label>
              Hour ending · {stamp(rows[level].time)}
              <input
                type="range"
                min={1}
                max={24}
                value={level}
                onChange={(e) => move(+e.target.value)}
                aria-valuetext={stamp(rows[level].time)}
              />
            </label>
            {["apharwat", "kongdoori", "gulmarg"].map((name) => {
              const site = d.decisions.sites.find((x) => x.place === name),
                h = site?.series?.find(
                  (x) => Date.parse(x.time) === Date.parse(rows[level].time),
                );
              return (
                <div className="fieldRow" key={name}>
                  <b>{title(name)}</b>
                  {h && site ? (
                    <>
                      <p>
                        {us
                          ? Math.round(site.elevation_m * 3.28084) + " ft"
                          : site.elevation_m + " m"}{" "}
                        · {temp(h.temperature_c ?? h.temperature, us)} ·{" "}
                        {quantity(h.snowfall_cm, us, true)} snow ·{" "}
                        {vis(h.visibility_m, us)} visibility
                      </p>
                      <small>Retrieved {stamp(site.retrieved_at)}</small>
                    </>
                  ) : (
                    <p>Unavailable at this hour</p>
                  )}
                </div>
              );
            })}
            <p>New snow over the preceding hour. No gondola status.</p>
            {!d.demo && <History model={d} />}
            <a href="https://worldview.earthdata.nasa.gov/?v=73,32,77,35&l=MODIS_Terra_L3_NDSI_Snow_Cover_Daily,MODIS_Terra_CorrectedReflectance_TrueColor">
              Open NASA Worldview ↗
            </a>
          </>
        )}
        {tab === 2 && (
          <>
            <h3>Orchard morning</h3>
            <p>
              Low {temp(g.low_c, us)} · {stamp(g.coldest_at)}
            </p>
            <p>
              Next 24 hourly samples · {g.freeze_hours} h at or below{" "}
              {us ? "32°F" : "0°C"} · {g.chill_hours} h below{" "}
              {us ? "44.6°F" : "7°C"}. Short-term chill proxy only.
            </p>
            <a href="https://skuastkashmir.ac.in/">
              SKUAST-Kashmir advisories ↗
            </a>
            <h3>First sunlight</h3>
            <label>
              Eastern horizon · {light.ridge_degrees}°
              <input
                type="range"
                min={0}
                max={6}
                value={ridge}
                aria-valuetext={light.ridge_degrees + " degrees"}
                onChange={(e) => angle(+e.target.value)}
              />
            </label>
            <p>
              Approx. {stamp(light.light_at)} · flat horizon{" "}
              {stamp(g.morning[0].light_at)}. NOAA solar calculation with your
              ridge angle. Clouds may block light.
            </p>
            {!d.demo && <Family model={d} />}
          </>
        )}
        {tab === 3 && (
          <>
            <h3>Check the readings</h3>
            {d.demo ? (
              <p>Fixed fictional example. Do not compare with live weather.</p>
            ) : (
              <>
                <p>
                  Hourly air ·{" "}
                  {temp(
                    d.hourly[0].temperature_c ?? d.hourly[0].temperature,
                    us,
                  )}{" "}
                  · {stamp(d.as_of)}
                </p>
                {d.recent && (
                  <p>
                    Model sample · {temp(d.recent.temperature_c, us)} · feels
                    like {temp(d.recent.apparent_c, us)} ·{" "}
                    {stamp(d.recent.time)}
                  </p>
                )}
                <p>
                  Requested {d.requested_point.join(", ")} → grid{" "}
                  {d.grid_point.join(", ")} · {d.elevation_m} m. Match location,
                  elevation, time and units when comparing sources.
                </p>
                {d.airport ? (
                  <p>
                    {d.airport.station} airport recorded{" "}
                    {temp(d.airport.temperature_c, us)} ·{" "}
                    {stamp(d.airport.recorded_at)} · {d.airport.source}.
                    Retrieved {stamp(d.airport.retrieved_at)} · valid to{" "}
                    {stamp(d.airport.valid_until)}. Separate airport location.
                  </p>
                ) : (
                  <p>No verified airport sample.</p>
                )}
              </>
            )}
            <h3>Forecast stability</h3>
            {b ? (
              <p>
                {b.count} updates · {b.wet_updates} wet ·{" "}
                {quantity(b.minimum_mm, us)} – {quantity(b.maximum_mm, us)}{" "}
                total from {stamp(b.start)} to {stamp(b.end)}. Consistency does
                not measure accuracy.
              </p>
            ) : (
              <p>Waiting for comparable updates.</p>
            )}
            <h3>Snow scenarios</h3>
            {s ? (
              <p>
                {s.above_one_cm} of {s.complete} scenarios reach{" "}
                {quantity(1, us, true)}. Middle 80% ·{" "}
                {quantity(s.p10_cm, us, true)} – {quantity(s.p90_cm, us, true)}{" "}
                · median {quantity(s.median_cm, us, true)}. {s.source} ·
                retrieved {stamp(s.retrieved_at)} · 24 h from {stamp(s.start)}.
                Scenario share, not calibrated odds.
              </p>
            ) : (
              <p>No validated ensemble for this place.</p>
            )}
          </>
        )}
      </details>
    </section>
  );
}
