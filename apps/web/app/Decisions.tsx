"use client";
import { FieldGuide } from "./FieldGuide";
import { Guide } from "./Language";
import { Play } from "./Play";
import { Ask } from "./Ask";
import { useLanguage } from "./Language";
import { Atlas, towns } from "./Atlas";
import { Radar } from "./Radar";
import { useEffect, useState } from "react";
import type { components } from "./api";
type Model = components["schemas"]["Estimate"];
type Data = components["schemas"]["Snapshot"] | Model;
type Card = components["schemas"]["Card"];

const modes = [
  "Highlights",
  "Show all",
  "Student",
  "Driver",
  "Tourist",
  "Farmer",
];
function brief(c: Card, data: Data, inches: boolean) {
  if (c.key === "air" && data.air_quality)
    return `US AQI ${data.air_quality.us_aqi} · PM₂.₅ ${data.air_quality.pm2_5} µg/m³`;
  if (c.key === "visibility" && data.travel_hours.length >= 7) {
    const low = Math.min(
      ...data.travel_hours.slice(0, 7).map((h) => h.visibility_m),
    );
    return (
      "Lowest over 6 h · " +
      (inches ? (low / 1609.344).toFixed(2) + " mi" : low + " m")
    );
  }
  if (["cold", "wear", "snow24", "snow7", "freezing", "school"].includes(c.key))
    return (inches ? c.imperial : c.lines)[0];
}
export function WindowBand({
  data,
  index = 0,
  inches,
}: {
  data: Data;
  index?: number;
  inches: boolean;
}) {
  const intervals = data.travel_hours.slice(1, 25);
  if (intervals.length !== 24) return null;
  const current = data.travel_hours[index],
    next = intervals[index];
  if (!current || !next) return null;
  const wet = data.decisions.windows.find((w) => w.kind !== "dry");
  const range = (start: string, end: string) => {
    const timeZone = "Asia/Kolkata";
    const weekday = (t: string) =>
      new Date(t).toLocaleString("en-US", { timeZone, weekday: "short" });
    // Node and WebKit/Chromium may emit different spaces in formatRange.
    // Build one deterministic English label from the same IST hour parts.
    const hour = (t: string) =>
      Number(
        new Date(t).toLocaleString("en-US", {
          timeZone,
          hour: "2-digit",
          hourCycle: "h23",
        }),
      );
    const a = hour(start),
      b = hour(end);
    const period = (h: number) => (h < 12 ? "AM" : "PM");
    const sameDay = weekday(start) === weekday(end);
    const prefix =
      sameDay && weekday(start) === weekday(data.as_of)
        ? ""
        : weekday(start) + " ";
    return (
      prefix +
      (a % 12 || 12) +
      (sameDay && period(a) === period(b) ? "" : " " + period(a)) +
      "–" +
      (sameDay ? "" : weekday(end) + " ") +
      (b % 12 || 12) +
      " " +
      period(b)
    );
  };
  const quantity = (n: number, snow: boolean) =>
    inches
      ? (n / (snow ? 2.54 : 25.4)).toFixed(2) + " in"
      : n + (snow ? " cm" : " mm");
  let headline =
    data.cards?.find((c) => c.key === "timing")?.[
      inches ? "imperial_title" : "title"
    ] ?? "Precipitation outlook";
  let detail = "";
  if (index) {
    const snow = next.snowfall_cm > 0;
    headline =
      (snow
        ? "Snow"
        : next.rain_mm > 0 && next.precipitation_mm === next.rain_mm
          ? "Rain"
          : "Precipitation") +
      " · " +
      range(current.time, next.time);
    detail =
      quantity(snow ? next.snowfall_cm : next.precipitation_mm, snow) +
      " · " +
      next.probability +
      "% chance";
  } else if (
    wet &&
    !current.precipitation_mm &&
    !current.snowfall_cm &&
    !current.rain_mm &&
    current.probability < 30 &&
    !["rain", "drizzle", "storm", "freezing", "snow"].includes(
      current.condition,
    )
  ) {
    headline =
      wet.kind[0].toUpperCase() +
      wet.kind.slice(1) +
      " expected · " +
      range(wet.start, wet.end) +
      (wet.continues ? " or later" : "");
    detail =
      quantity(wet.amount, wet.unit === "cm") +
      " total · " +
      wet.probability +
      "% peak chance";
  }
  return (
    <div className="timingHook" aria-live="polite">
      <strong>{headline}</strong>
      {detail && <span>{detail}</span>}
      <div className="rainTrack" aria-hidden="true">
        {intervals.map((h, i) => (
          <i
            key={h.time}
            className={
              index > 0 && i === index
                ? "cursor"
                : h.snowfall_cm
                  ? "snow"
                  : h.precipitation_mm
                    ? "rain"
                    : h.probability >= 30
                      ? "possible"
                      : ""
            }
          />
        ))}
      </div>
      <small>
        {data.demo ? "Fictional demo" : "Open-Meteo estimate"} · 24 h from{" "}
        {ist(data.as_of)}
      </small>
    </div>
  );
}

export function Readings({
  data,
  inches,
  index = 0,
}: {
  data: Data;
  inches: boolean;
  index?: number;
}) {
  const h = data.travel_hours[index];
  if (!h) return null;
  const amount = (n: number, scale: number, unit: string) =>
    inches ? (n / scale).toFixed(2) + " in" : n + " " + unit;
  const values = [
    ["Cloud cover", h.cloud_cover + "%"],
    [
      "Visibility",
      inches
        ? (h.visibility_m / 1609.344).toFixed(2) + " mi"
        : h.visibility_m < 1000
          ? h.visibility_m + " m"
          : h.visibility_m / 1000 + " km",
    ],
    ["Rain", amount(h.rain_mm, 25.4, "mm")],
    ["Snow", amount(h.snowfall_cm, 2.54, "cm")],
  ];
  if (!data.demo && index === 0)
    values.push(
      ["Humidity", data.humidity + "%"],
      [
        "Wind",
        (inches
          ? (data.wind / 1.609344).toFixed(1) + " mph"
          : data.wind + " km/h") +
          " from " +
          data.direction,
      ],
      ["UV index", String(data.uv)],
      [
        "Feels like",
        inches ? Math.round(data.feels * 1.8 + 32) + " °F" : data.feels + " °C",
      ],
    );
  return (
    <section className="readings">
      <h2>Conditions</h2>
      <small>
        {data.demo ? "Fictional demo" : "Open-Meteo estimate"} · Hour ending{" "}
        {ist(h.time)}
      </small>
      <dl>
        {values.map(([name, value]) => (
          <div key={name}>
            <dt>{name}</dt>
            <dd>{value}</dd>
          </div>
        ))}
      </dl>
    </section>
  );
}
function Monitor({ outdoor }: { outdoor: number }) {
  const [reading, setReading] = useState<{ value: string; stamp: string }>();
  return (
    <div>
      <label>
        Indoor PM₂.₅ now · µg/m³{" "}
        <input
          type="number"
          min="0"
          max="5000"
          step="0.1"
          onChange={(e) =>
            setReading({
              value: e.target.value,
              stamp: new Date().toLocaleString("en-IN", {
                timeZone: "Asia/Kolkata",
                dateStyle: "short",
                timeStyle: "short",
              }),
            })
          }
        />
      </label>
      {reading?.value &&
        Number(reading.value) >= 0 &&
        Number(reading.value) <= 5000 && (
          <p>
            Your monitor · {reading.stamp} IST ·{" "}
            {Number(reading.value).toFixed(1)} µg/m³ indoors. Outdoor model
            estimate {outdoor} µg/m³. Different sources and averaging periods.
          </p>
        )}
    </div>
  );
}

export function Decisions({
  data,
  inches = false,
}: {
  data: Data;
  inches?: boolean;
}) {
  const { t, dir, code } = useLanguage();

  const [mode, choose] = useState("Highlights");
  const [week, setWeek] = useState(false);
  useEffect(() => {
    try {
      if (modes.includes(localStorage.plannerMode))
        choose(localStorage.plannerMode);
      setWeek(localStorage.snowWeek === "true");
    } catch {}
  }, []);
  const pinKey = "event-" + data.demo + data.place_id;
  const [pin, setPin] = useState("");
  const [calm, simplify] = useState(false);
  useEffect(() => {
    try {
      setPin(localStorage.getItem(pinKey) ?? "");
    } catch {}
  }, [pinKey]);
  const event = data.daily.find(
    (d) =>
      new Date(Date.parse(d.start) + 19800000).toISOString().slice(0, 10) ===
      pin,
  );
  const rank = (c: Card) => (c.level ? 0 : c.audience.includes(mode) ? 1 : 2);
  const visible = (data.cards ?? [])
    .filter(
      (c) =>
        mode === "Show all" ||
        (mode === "Highlights" && c.key === "wear") ||
        c.audience.includes(mode) ||
        c.level ||
        c.title === "Refreeze possible" ||
        ["timing", "visibility", "air", "breathing"].includes(c.key),
    )

    .filter((c) => c.key !== (week ? "snow24" : "snow7"));
  const items = visible
    .filter((c) => !["outlook", "gulmarg", "gondola"].includes(c.key))
    .map((c) => {
      const related = visible.filter((r) =>
        c.key === "visibility"
          ? r.key === "outlook"
          : c.key.startsWith("snow") && ["gulmarg", "gondola"].includes(r.key),
      );
      return { ...c, related, level: c.level ?? related[0]?.level };
    })
    .sort((a, b) => rank(a) - rank(b));
  return (
    <section className="decisions" dir={dir} lang={code}>
      <h2>{t("Plan the day")}</h2>
      <small>
        {data.place_id.toUpperCase()} ·{" "}
        {data.demo ? "Fictional demo" : "Open-Meteo estimate"} ·{" "}
        {ist(data.as_of)}
      </small>
      <div className="modes">
        <button aria-pressed={calm} onClick={() => simplify(!calm)}>
          {calm ? "Exit calm" : "Calm"}
        </button>
        <label>
          {t("Pin a date")}{" "}
          <input
            type="date"
            value={pin}
            onChange={(e) => {
              setPin(e.target.value);
              try {
                localStorage.setItem(pinKey, e.target.value);
              } catch {}
            }}
          />
        </label>
      </div>
      {pin && (
        <p>
          {event
            ? event.precipitation_probability +
              "% " +
              t("max precipitation chance") +
              " · " +
              t(
                event.precipitation_probability >= 40
                  ? "Arrange rain backup"
                  : "Check again before travel",
              )
            : t("No climate odds. Waiting for forecast.")}{" "}
          · {t(data.cards?.[0]?.source ?? "")}
        </p>
      )}
      {calm && (
        <p style={{ fontSize: 32 }}>
          {inches
            ? Math.round(data.hourly[0].temperature * 1.8 + 32) + " °F"
            : data.hourly[0].temperature + " °C"}{" "}
          · {t(data.cards?.[0]?.source ?? "")}
        </p>
      )}
      {!calm && (
        <Ask
          key={data.place_id + data.retrieved_at}
          data={data}
          inches={inches}
          t={t}
        />
      )}
      <div className="modes">
        {modes.map((m) => (
          <button
            key={m}
            aria-pressed={mode === m}
            onClick={() => {
              choose(m);
              simplify(false);
              try {
                localStorage.plannerMode = m;
              } catch {}
            }}
          >
            {t(m)}
          </button>
        ))}
      </div>
      {!items.length && <p>No decision cards available.</p>}
      {items
        .filter(
          (c) =>
            !calm ||
            c.level ||
            c.title === "Refreeze possible" ||
            c.key === "timing",
        )
        .map((c) => (
          <details
            className={"decision " + (c.level ?? "")}
            key={c.key.startsWith("snow") ? "snow" : c.key}
          >
            <summary>
              <span className="briefTitle">
                {inches ? c.imperial_title : c.title}
              </span>
              {brief(c, data, inches) && (
                <span className="briefReading">{brief(c, data, inches)}</span>
              )}
              {c.key === "air" && data.air_quality && !data.demo && (
                <span className="briefReading">
                  CAMS model estimate, not a CPCB station ·{" "}
                  {Date.now() - Date.parse(data.air_quality.retrieved_at) >
                  3600000
                    ? "Stale · "
                    : ""}
                  {ist(data.air_quality.retrieved_at)}
                </span>
              )}
              {c.key === "air" && c.level === "episode" && (
                <span>Reduce strenuous outdoor activity.</span>
              )}
              {c.level === "cold" && (
                <span>
                  Ventilate heaters. Never sleep with an unvented heater.
                </span>
              )}
              {calm && c.level && <p>{t("Call home")}</p>}
              {c.level && (
                <strong>
                  {t(data.demo ? "Fictional demo" : "Mausam JK model outlook")}{" "}
                  · {data.place_id.toUpperCase()} · {t(c.level)} ·{" "}
                  {t("No official warning or travel status.")}
                </strong>
              )}
            </summary>
            {(c.key === "air" || c.key === "freezing") && (
              <Guide layer={c.key} />
            )}
            {c.key.startsWith("snow") && (
              <div className="modes">
                {[false, true].map((v) => (
                  <button
                    key={String(v)}
                    aria-pressed={v === week}
                    onClick={() => {
                      setWeek(v);
                      try {
                        localStorage.snowWeek = String(v);
                      } catch {}
                    }}
                  >
                    {t(v ? "7 days" : "24 hours")}
                  </button>
                ))}
              </div>
            )}
            {c.key === "freezing" && (
              <p>{t("Freezing height is not the snow line.")}</p>
            )}
            {c.key === "air" && data.air_quality && (
              <Plot
                values={data.air_quality.hourly.map((h) => h.pm2_5)}
                unit="µg/m³"
                name="PM₂.₅"
              />
            )}
            {c.key === "timing" && (
              <Plot
                values={data.travel_hours
                  .slice(1, 25)
                  .map((h) => h.precipitation_mm / (inches ? 25.4 : 1))}
                unit={inches ? "in" : "mm"}
                name="Precipitation"
                bars
              />
            )}
            {c.key === "timing" &&
              data.travel_hours.slice(1, 25).some((h) => h.snowfall_cm > 0) && (
                <Plot
                  values={data.travel_hours
                    .slice(1, 25)
                    .map((h) => h.snowfall_cm / (inches ? 2.54 : 1))}
                  unit={inches ? "in" : "cm"}
                  name="Snow"
                />
              )}
            {(c.key === "guess" || c.key === "sun") && (
              <Play
                key={data.place_id + data.as_of}
                c={c}
                asOf={data.as_of}
                city={data.place_id}
                demo={!!data.demo}
                inches={inches}
                t={t}
              />
            )}
            {(inches ? c.imperial : c.lines)
              .slice(0, c.key === "guess" ? 1 : undefined)
              .map((l, i) => (
                <p key={i}>{t(l)}</p>
              ))}
            {c.key === "air" && !data.demo && data.air_quality && (
              <Monitor
                key={data.retrieved_at}
                outdoor={data.air_quality.pm2_5}
              />
            )}
            {(c.key === "visibility" || c.key === "route") && (
              <p>
                <a href="https://trafficpolice.jk.gov.in/">NH-44 traffic ↗</a> ·{" "}
                <a href="https://www.aai.aero/en/airports/srinagar">
                  Airport ↗
                </a>
              </p>
            )}

            {c.key === "air" &&
              !data.demo &&
              data.air_quality &&
              Date.now() - Date.parse(data.air_quality.retrieved_at) >
                3600000 && <p>{t("Stale")} · CAMS</p>}
            <small>{t(c.source)}</small>
            {c.related.map((r) => (
              <section key={r.key}>
                <h3>{t(inches ? r.imperial_title : r.title)}</h3>
                {(inches ? r.imperial : r.lines).map((line, i) => (
                  <p key={i}>{t(line)}</p>
                ))}
                {r.source !== c.source && <small>{t(r.source)}</small>}
              </section>
            ))}
          </details>
        ))}
    </section>
  );
}

function ist(stamp: string) {
  return (
    new Date(stamp).toLocaleString("en-IN", {
      timeZone: "Asia/Kolkata",
      dateStyle: "medium",
      timeStyle: "short",
    }) + " IST"
  );
}
export function Pilot({ city, back }: { city: string; back: () => void }) {
  const [selected, pick] = useState(city);
  return <PilotCity key={selected} city={selected} back={back} pick={pick} />;
}
function PilotCity({
  city,
  back,
  pick,
}: {
  city: string;
  back: () => void;
  pick: (v: string) => void;
}) {
  const [inches, setUnits] = useState(false);
  const [now, time] = useState(0);
  const [model, setModel] = useState<Model>();
  useEffect(() => {
    if (!model) return;
    const boundary = [
      Date.parse(model.retrieved_at) + 1800000,
      Date.parse(model.valid_until),
      ...model.travel_hours.map((h) => Date.parse(h.time)),
    ]
      .filter((t) => t > now)
      .sort((a, b) => a - b)[0];
    if (!boundary) return;
    const handle = setTimeout(
      () => time(Date.now()),
      Math.max(0, boundary - Date.now()) + 10,
    );
    return () => clearTimeout(handle);
  }, [model, now]);
  const [error, setError] = useState(false);
  const temperature = (v: number) =>
    inches ? Math.round(v * 1.8 + 32) + " °F" : v + " °C";
  const amount = (v: number, snow = false) =>
    inches
      ? (v / (snow ? 2.54 : 25.4)).toFixed(2) + " in"
      : v + (snow ? " cm" : " mm");
  const [tick, setTick] = useState(0);
  useEffect(() => {
    let alive = true;
    const key = "estimate-v2-" + city;
    const valid = (m: Model) =>
      m.demo === false &&
      m.kind === "model_estimate" &&
      m.source_id === "open-meteo-blend-v1" &&
      (!m.air_quality ||
        (m.air_quality.kind === "model_estimate" &&
          m.air_quality.source_id === "cams-global" &&
          m.air_quality.hourly?.length === 24 &&
          Date.parse(m.air_quality.valid_until) ===
            Date.parse(m.valid_until))) &&
      m.place_id === city &&
      m.cards?.length &&
      m.hourly.length === 24 &&
      m.travel_hours.length === 48 &&
      m.hourly.every((h, i) => {
        const t = m.travel_hours[i];
        return (
          t.temperature === h.temperature &&
          t.precipitation_mm === h.precipitation_mm &&
          t.visibility_m === h.visibility_m &&
          t.condition === h.condition &&
          t.snowfall_cm === h.snowfall_cm &&
          t.probability === h.probability
        );
      }) &&
      m.daily.length === 7 &&
      m.daily.every(
        (day, i) =>
          day.low <= day.high &&
          Date.parse(day.start) ===
            Math.floor((Date.parse(m.as_of) + 19800000) / 86400000) * 86400000 -
              19800000 +
              i * 86400000,
      ) &&
      m.decisions.sites.every(
        (site) =>
          !site.series ||
          (site.series.length === 25 &&
            Math.abs(Date.parse(site.series[0].time) - Date.parse(m.as_of)) <=
              3600000 &&
            site.series.every(
              (h, i) =>
                Date.parse(h.time) ===
                Date.parse(site.series![0].time) + i * 3600000,
            )),
      ) &&
      m.hourly.every(
        (h, i) => Date.parse(h.time) === Date.parse(m.as_of) + i * 3600000,
      ) &&
      m.travel_hours.every(
        (h, i) => Date.parse(h.time) === Date.parse(m.as_of) + i * 3600000,
      ) &&
      Date.parse(m.valid_until) - Date.parse(m.as_of) === 3600000 &&
      Date.parse(m.retrieved_at) >= Date.parse(m.as_of) &&
      Date.parse(m.retrieved_at) < Date.parse(m.valid_until) &&
      Date.parse(m.as_of) <= Date.now() &&
      Date.parse(m.retrieved_at) <= Date.now() + 300000;
    let saved: Model | undefined;
    time(Date.now());
    try {
      const m = JSON.parse(localStorage.getItem(key) ?? "null");
      if (m && valid(m)) {
        saved = m;
        setModel(m);
      }
    } catch {}
    const timer = setInterval(() => setTick((t) => t + 1), 60000);
    const invalidate = () => time(Date.now());

    document.addEventListener("visibilitychange", invalidate);
    setError(false);
    fetch("/api/pilot/weather/" + city, {
      cache: "no-store",
      signal: AbortSignal.timeout(8000),
    })
      .then(async (r) => {
        if (!r.ok) throw Error();
        const m: Model = await r.json();
        if (
          !valid(m) ||
          (saved && Date.parse(saved.retrieved_at) > Date.parse(m.retrieved_at))
        )
          throw Error();
        if (alive) {
          setModel(m);
          try {
            localStorage.setItem(key, JSON.stringify(m));
          } catch {}
        }
      })
      .catch(() => {
        if (alive) setError(true);
      });
    return () => {
      alive = false;
      clearInterval(timer);

      document.removeEventListener("visibilitychange", invalidate);
    };
  }, [city, tick]);
  return (
    <main className="wrap pilot">
      <button onClick={back}>← Fictional demo</button>
      <button onClick={() => setUnits(!inches)}>
        {inches ? "°F · in" : "°C · mm · cm"}
      </button>
      <h1>{city.toUpperCase()} · Private pilot</h1>
      <label>
        Forecast for{" "}
        <select value={city} onChange={(e) => pick(e.target.value)}>
          {towns.map((t) => (
            <option key={t} value={t}>
              {t[0].toUpperCase() + t.slice(1)}
            </option>
          ))}
        </select>
      </label>
      <small>Additional towns require regional coverage.</small>
      <p>
        Expected weather · <a href="https://open-meteo.com/">Open-Meteo</a> ·{" "}
        <a href="https://creativecommons.org/licenses/by/4.0/">CC BY 4.0</a>
      </p>
      {error && (
        <p role="status">
          Refresh unavailable.{" "}
          <button onClick={() => setTick((t) => t + 1)}>Retry</button>
        </p>
      )}
      {!model && !error && <p>Loading the stored forecast…</p>}
      {model && now < Date.parse(model.valid_until) && (
        <section className="pilotHero">
          <strong>{temperature(model.hourly[0].temperature)}</strong>
          <p>
            Hourly estimate · {ist(model.as_of)}
            {model.recent && (
              <>
                {" "}
                · Model sample{" "}
                {(inches
                  ? model.recent.temperature_c * 1.8 + 32
                  : model.recent.temperature_c
                ).toFixed(1)}{" "}
                {inches ? "°F" : "°C"} · {ist(model.recent.time)}
              </>
            )}
          </p>
          <WindowBand data={model} inches={inches} />
          <p>
            Hour ending {ist(model.as_of)} · rain {amount(model.rain_mm)} · snow{" "}
            {amount(model.snowfall_cm, true)}
          </p>
          <small>
            Open-Meteo estimate · CC BY 4.0 · retrieved{" "}
            {ist(model.retrieved_at)} · valid to {ist(model.valid_until)}
          </small>
        </section>
      )}
      {model && (
        <details>
          <summary>
            48-hour offline pack ·{" "}
            {now >= Date.parse(model.valid_until)
              ? "Expired"
              : now - Date.parse(model.retrieved_at) >= 1800000
                ? "Stale"
                : "Fresh"}
          </summary>
          <p>
            Open-Meteo estimate · {ist(model.retrieved_at)} · valid to{" "}
            {ist(model.valid_until)}. Historical reference only after expiry.
          </p>
          {Array.from(
            new Set(
              model.travel_hours.map((h) =>
                new Date(Date.parse(h.time) + 19800000)
                  .toISOString()
                  .slice(0, 10),
              ),
            ),
          ).map((day) => (
            <section key={day}>
              <h3>{day} · IST</h3>
              {model.travel_hours
                .filter((h) =>
                  new Date(Date.parse(h.time) + 19800000)
                    .toISOString()
                    .startsWith(day),
                )
                .map((h) => (
                  <p key={h.time}>
                    {new Date(h.time).toLocaleString("en-IN", {
                      timeZone: "Asia/Kolkata",
                      dateStyle: "short",
                      timeStyle: "short",
                    })}{" "}
                    IST · {temperature(h.temperature)} ·{" "}
                    {inches
                      ? (h.visibility_m / 1609.344).toFixed(2) + " mi"
                      : h.visibility_m + " m"}{" "}
                    visibility · {amount(h.precipitation_mm)} ·{" "}
                    {amount(h.snowfall_cm, true)} snow
                  </p>
                ))}
            </section>
          ))}
        </details>
      )}
      {model &&
        (Date.parse(model.valid_until) <= now ? (
          <section>
            <p>Expired · {ist(model.valid_until)}. Decisions unavailable.</p>
            {model.decisions.windows
              .filter((w) => Date.parse(w.end) > now)
              .map((w) => (
                <p key={w.start}>
                  Stale · retrieved {ist(model.retrieved_at)} · Open-Meteo
                  estimate · {w.kind} · {ist(w.start)} – {ist(w.end)} ·{" "}
                  {amount(w.amount, w.unit === "cm")} over full window
                </p>
              ))}
          </section>
        ) : (
          <>
            <FieldGuide data={model} inches={inches} />
            <Readings data={model} inches={inches} />
            <details className="weekPreview">
              <summary>7-day forecast</summary>
              <small>
                Open-Meteo estimate · {ist(model.retrieved_at)} · Low / high
              </small>
              {model.daily.map((day) => (
                <p key={day.start}>
                  {new Date(day.start).toLocaleDateString("en-IN", {
                    timeZone: "Asia/Kolkata",
                    weekday: "short",
                    day: "numeric",
                    month: "short",
                  })}{" "}
                  · {temperature(day.low)} / {temperature(day.high)} ·{" "}
                  {day.condition.replaceAll("_", " ")} ·{" "}
                  {day.precipitation_probability}% precipitation chance
                </p>
              ))}
            </details>
            <Atlas key={model.retrieved_at} data={model} inches={inches} />
            <Decisions data={model} inches={inches} />
          </>
        ))}
      <Radar />
      <details>
        <summary>Sources, privacy and warnings</summary>
        <p>
          Estimates come from model grids. Past radar images are observations
          where available. Air is a CAMS model estimate, not a CPCB station. No
          official warning or travel feed is connected.
        </p>
        <p>
          The pilot saves one estimate and its cards per city on this browser.
          No analytics, location or account required.
        </p>
        <p>
          Check{" "}
          <a href="https://mausam.imd.gov.in/responsive/districtWiseWarningGIS.php">
            IMD
          </a>{" "}
          and <a href="https://sachet.ndma.gov.in/">SACHET</a> for official
          warnings.
        </p>
      </details>
    </main>
  );
}

function Plot({
  name,
  unit,
  values,
  bars = false,
}: {
  name: string;
  unit: string;
  values: number[];
  bars?: boolean;
}) {
  const peak = Math.max(...values);
  const y = (v: number) => 48 - (45 * v) / Math.max(peak, 0.001);
  const title =
    name + " · 24 h · peak " + peak.toFixed(unit === "in" ? 2 : 1) + " " + unit;
  return (
    <figure style={{ margin: "16px 0" }}>
      <figcaption>{title}</figcaption>
      <svg viewBox="0 0 240 52" role="img" aria-label={title}>
        {bars ? (
          values.map((n, i) => (
            <rect
              key={i}
              x={i * 10 + 1}
              width={7}
              y={y(n)}
              height={48 - y(n)}
              fill="#9de9ed"
            />
          ))
        ) : (
          <polyline
            fill="none"
            stroke="#ffc58b"
            strokeWidth="2"
            points={values.map((v, i) => 5 + i * 10 + "," + y(v)).join(" ")}
          />
        )}
      </svg>
    </figure>
  );
}
