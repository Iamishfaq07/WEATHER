"use client";
import { useEffect, useRef, useState } from "react";
import {
  ArrowDown,
  ArrowUp,
  ArrowUpRight,
  Bell,
  CalendarDays,
  Check,
  ChevronDown,
  ChevronLeft,
  ChevronRight,
  Clock3,
  CloudSun,
  Droplet,
  Droplets,
  Info,
  MapPin,
  Radio,
  RefreshCw,
  Route,
  Settings,
  Sun,
  TrendingUp,
  Wind,
  X,
} from "lucide-react";
import type { components } from "./api";
import { labels, Sky } from "./Sky";
import { Alerts } from "./Language";
import { Atlas } from "./Atlas";
import { Decisions, Pilot, Readings } from "./Decisions";
import examples from "./demo.json";

type Data = components["schemas"]["Snapshot"];
type City = keyof typeof examples;
const cities = { srinagar: "Srinagar", jammu: "Jammu" };
const tabs = ["Forecast", "JK Live", "Alerts"] as const;
const icons = [CloudSun, Radio, Bell];
const date = (time: string, options: Intl.DateTimeFormatOptions) =>
  new Date(time).toLocaleString("en-US", {
    ...options,
    timeZone: "Asia/Kolkata",
  });
const clock = (time: string) =>
  date(time, { hour: "numeric", minute: "2-digit" });
const dayDate = (time: string) =>
  date(time, {
    weekday: "long",
    month: "long",
    day: "numeric",
    year: "numeric",
  });
const hour = (time: string) => date(time, { hour: "numeric" });
// The demo uses a fixed day/night window in IST, also used by Flutter.
const isNight = (time: string) => {
  const localHour = Number(date(time, { hour: "2-digit", hourCycle: "h23" }));
  return localHour >= 19 || localHour < 6;
};
const demo = examples as Record<City, Data>;
const sources = (
  <div className="sources">
    <a href="https://sachet.ndma.gov.in/" target="_blank" rel="noreferrer">
      NDMA SACHET <ArrowUpRight />
    </a>
    <a
      href="https://mausam.imd.gov.in/responsive/districtWiseWarningGIS.php"
      target="_blank"
      rel="noreferrer"
    >
      IMD district warnings <ArrowUpRight />
    </a>
  </div>
);

function Hourly({
  data,
  temp,
  selected,
  setSelected,
}: {
  data: Data;
  temp: (n: number) => string;
  selected: number | null;
  setSelected: (value: number | null) => void;
}) {
  const rail = useRef<HTMLDivElement>(null);
  const [edges, setEdges] = useState([true, false]);

  const hours = data.hourly;
  const values = hours.map((h) => h.temperature);
  const low = Math.min(...values),
    high = Math.max(...values);
  const ys = values.map((t) => 49 - ((t - low) * 41) / Math.max(1, high - low));
  const line = ys
    .map((y, i) =>
      i === 0
        ? "M40 " + y
        : "C" +
          i * 80 +
          " " +
          ys[i - 1] +
          " " +
          i * 80 +
          " " +
          y +
          " " +
          (i * 80 + 40) +
          " " +
          y,
    )
    .join(" ");
  function slide(dir: number) {
    const el = rail.current!;
    el.scrollBy({
      left: dir * el.clientWidth,
      behavior: matchMedia("(prefers-reduced-motion: reduce)").matches
        ? "instant"
        : "smooth",
    });
  }
  return (
    <section className="hourly card">
      <div className="heading">
        <h2>
          <Clock3 />
          Hourly forecast
        </h2>
        <div className="arrows">
          {[ChevronLeft, ChevronRight].map((Icon, i) => (
            <button
              aria-label={i ? "Later hours" : "Earlier hours"}
              key={i}
              disabled={edges[i]}
              onClick={() => slide(i ? 1 : -1)}
            >
              <Icon />
            </button>
          ))}
        </div>
      </div>
      <div
        className="rail"
        ref={rail}
        onScroll={(e) => {
          const el = e.currentTarget;
          setEdges([
            el.scrollLeft < 2,
            el.scrollLeft + el.clientWidth >= el.scrollWidth - 2,
          ]);
        }}
      >
        <div className="track">
          <svg
            className="chart"
            viewBox="0 0 1920 68"
            preserveAspectRatio="none"
            aria-hidden="true"
          >
            <defs>
              <linearGradient id="blue" x2="0" y2="1">
                <stop stopColor="#87c5ff" stopOpacity=".45" />
                <stop offset="1" stopColor="#ceeaff" stopOpacity=".08" />
              </linearGradient>
            </defs>
            <path d={line + " V68 H40Z"} fill="url(#blue)" />
            <path d={line} stroke="#3087f7" fill="none" strokeWidth="2.6" />
            {ys.map((y, i) => (
              <circle
                key={i}
                cx={40 + i * 80}
                cy={y}
                r="3.9"
                stroke="#3087f7"
                strokeWidth="2.4"
                fill={i ? "white" : "#3087f7"}
              />
            ))}
          </svg>
          {hours.map((h, i) => (
            <button
              key={h.time}
              className={"hour " + ((selected ?? 0) === i ? "selected" : "")}
              aria-pressed={(selected ?? 0) === i}
              onClick={() => setSelected(i === selected ? null : i)}
            >
              {i ? hour(h.time) : "Now"}
              <Sky kind={h.condition} night={isNight(h.time)} />
              <b>{temp(h.temperature)}</b>
            </button>
          ))}
        </div>
      </div>
      {selected !== null && (
        <div className="detail">
          {date(hours[selected].time, { weekday: "short" })} ·{" "}
          {clock(hours[selected].time)} IST ·{" "}
          {isNight(hours[selected].time) &&
          hours[selected].condition === "sunny"
            ? "Clear"
            : labels[hours[selected].condition]}{" "}
          · {temp(hours[selected].temperature)} · {hours[selected].probability}%
          precipitation chance · Fictional demo
        </div>
      )}
    </section>
  );
}

function Daily({ data, temp }: { data: Data; temp: (n: number) => string }) {
  const [open, setOpen] = useState(-1);
  const min = Math.min(...data.daily.map((d) => d.low)),
    max = Math.max(...data.daily.map((d) => d.high));
  return (
    <section className="daily card">
      <h2>
        <CalendarDays />
        7-day forecast
      </h2>
      {data.daily.map((d, i) => (
        <div key={d.start} className="row">
          <button
            aria-expanded={open === i}
            onClick={() => setOpen(open === i ? -1 : i)}
          >
            <span>{i ? date(d.start, { weekday: "short" }) : "Today"}</span>
            <Sky kind={d.condition} />
            <small title="Precipitation chance">
              <Droplet />
              {d.precipitation_probability}%
            </small>
            <span className="low">{temp(d.low)}</span>
            <span className="range">
              <span
                style={{
                  left: ((d.low - min) * 100) / (max - min) + "%",
                  right: ((max - d.high) * 100) / (max - min) + "%",
                }}
              />
            </span>
            <b>{temp(d.high)}</b>
          </button>
          {open === i && (
            <div className="detail">
              {date(d.start, { month: "short", day: "numeric" })} ·{" "}
              {labels[d.condition]} · {d.precipitation_probability}% chance of
              precipitation
            </div>
          )}
        </div>
      ))}
    </section>
  );
}

export default function Home() {
  const [pilot, setPilot] = useState(false);
  const [selected, setSelected] = useState<number | null>(null);
  const [city, setCity] = useState<City>("srinagar");
  const [tab, setTab] = useState<(typeof tabs)[number]>("Forecast");
  const [fahrenheit, setF] = useState(false);
  const [modal, setModal] = useState("");
  const dialog = useRef<HTMLDialogElement>(null);
  const [data, setData] = useState(demo.srinagar);
  const [status, setStatus] = useState("Bundled demo");
  const [tick, setTick] = useState(0);
  const [expanded, setExpanded] = useState(false);
  const [ready, setReady] = useState(false);
  useEffect(() => {
    try {
      if (localStorage.city === "jammu") {
        setCity("jammu");
        setData(demo.jammu);
      }
      setF(localStorage.units === "F");
    } catch {}
    setReady(true);
    if (process.env.NODE_ENV === "production" && "serviceWorker" in navigator)
      navigator.serviceWorker
        .register("/sw.js?v=" + process.env.NEXT_PUBLIC_SHELL_ID)
        .catch(() => {});
  }, []);
  useEffect(() => {
    if (!ready) return;
    try {
      localStorage.city = city;
      localStorage.units = fahrenheit ? "F" : "C";
    } catch {}
  }, [ready, city, fahrenheit]);
  useEffect(() => {
    if (!ready) return;
    const controller = new AbortController();
    const recheck = () => setTick((v) => v + 1);
    const offline = () => setStatus("Offline · saved demo");
    window.addEventListener("online", recheck);
    window.addEventListener("offline", offline);
    if (navigator.onLine) {
      setStatus("Checking demo");
      fetch("/api/weather/" + city, {
        signal: AbortSignal.any([controller.signal, AbortSignal.timeout(5000)]),
        cache: "no-store",
      })
        .then(async (response) => {
          if (!response.ok) throw Error();
          const result: Data = await response.json();
          if (
            result.demo !== true ||
            result.place_id !== city ||
            result.hourly.length !== 24 ||
            result.daily.length !== 7
          )
            throw Error();
          if (!controller.signal.aborted) {
            setData(result);
            setStatus("Demo synced");
          }
        })
        .catch(() => {
          if (!controller.signal.aborted)
            setStatus(
              navigator.onLine
                ? "API unavailable · bundled demo"
                : "Offline · saved demo",
            );
        });
    } else offline();
    return () => {
      controller.abort();
      window.removeEventListener("online", recheck);
      window.removeEventListener("offline", offline);
    };
  }, [ready, city, tick]);
  useEffect(() => {
    if (modal) dialog.current?.showModal();
    else dialog.current?.close();
  }, [modal]);
  const temp = (c: number) => (fahrenheit ? Math.round(c * 1.8 + 32) : c) + "°";
  if (pilot) return <Pilot city={city} back={() => setPilot(false)} />;
  const { changes, baseline } = data.comparison;
  const rainStart = changes.find((c) => c.after === "rain");
  const oldStart = changes.find((c) => c.before === "rain");
  const summary =
    rainStart && oldStart && rainStart.time < oldStart.time
      ? "Rain now starts earlier, at " +
        hour(rainStart.time) +
        " instead of " +
        hour(oldStart.time) +
        "."
      : changes.length
        ? "At " +
          hour(changes[0].time) +
          ", the forecast changed from " +
          labels[changes[0].before].toLowerCase() +
          " to " +
          labels[changes[0].after].toLowerCase() +
          "."
        : baseline
          ? "No changed hours."
          : "Comparison unavailable.";
  const step = tab === "Forecast" ? (selected ?? 0) : 0;
  const current = data.hourly[step],
    night = isNight(current.time),
    today = data.daily[dayDate(current.time) === dayDate(data.as_of) ? 0 : 1],
    unit = fahrenheit ? "F" : "C";
  return (
    <>
      <header>
        <div className="wrap bar">
          <button className="brand" onClick={() => setTab("Forecast")}>
            <img alt="" src="/brand.svg" />
            Mausam <span>JK</span>
          </button>
          <nav>
            {tabs.map((name, i) => {
              const Icon = icons[i];
              return (
                <button
                  key={name}
                  aria-current={tab === name ? "page" : undefined}
                  onClick={() => setTab(name)}
                >
                  <Icon />
                  {name}
                </button>
              );
            })}
          </nav>
          <div className="tools">
            <button className="demo" onClick={() => setModal("Demo mode")}>
              <i />
              Fictional demo
            </button>
            <button aria-label="Settings" onClick={() => setModal("Settings")}>
              <Settings />
            </button>
          </div>
        </div>
      </header>
      <main className="wrap">
        <div
          className={[
            "hero",
            current.condition,
            night ? "night" : "",
            tab === "Forecast" ? "" : "compact",
          ].join(" ")}
        >
          {current.condition === "rain" && (
            <div className="showers" aria-hidden="true">
              {Array.from({ length: 120 }, (_, i) => (
                <i
                  key={i}
                  style={{
                    left: ((i * 37) % 109) + "%",
                    top: ((i * 61) % 120) - 20 + "%",
                    animationDelay: -((i * 0.871) % 1) + "s",
                    animationDuration: 0.54 + (i % 6) * 0.07 + "s",
                    opacity: 0.17 + (i % 5) * 0.1,
                  }}
                />
              ))}
            </div>
          )}
          <h1>
            <button onClick={() => setModal("Choose location")}>
              <MapPin />
              {cities[city]}
              <ChevronDown />
            </button>
          </h1>
          <div className="date">
            {dayDate(current.time)} <span>•</span> {clock(current.time)} IST
          </div>
          {tab === "Forecast" && (
            <>
              <div className="current">
                <strong>
                  {temp(current.temperature).slice(0, -1)}
                  <sup>°{unit}</sup>
                </strong>
                <Sky kind={current.condition} night={night} />
                <div>
                  <b>
                    {night && current.condition === "sunny"
                      ? "Clear"
                      : labels[current.condition]}
                  </b>
                  {step === 0 ? (
                    <p>Feels like {temp(data.feels)}</p>
                  ) : (
                    <p>Hourly forecast</p>
                  )}
                </div>
              </div>
              {step === 0 && (
                <p className="timingHook">
                  Fictional demo ·{" "}
                  {
                    data.cards?.find((c) => c.key === "timing")?.[
                      fahrenheit ? "imperial_title" : "title"
                    ]
                  }
                </p>
              )}
              <div className="limits">
                <ArrowUp />
                {temp(today.high)} <ArrowDown />
                {temp(today.low)}
              </div>
              {step > 0 ? (
                <div className="metrics">
                  <button
                    className="return-now"
                    onClick={() => setSelected(null)}
                  >
                    <Clock3 /> Back to now
                  </button>
                </div>
              ) : (
                <div className="metrics">
                  <div>
                    <Droplets />
                    <span>
                      Humidity<b>{data.humidity}%</b>
                    </span>
                  </div>
                  <div>
                    <Wind />
                    <span>
                      Wind
                      <b>
                        {fahrenheit
                          ? (data.wind / 1.609344).toFixed(1) + " mph"
                          : data.wind + " km/h"}{" "}
                        from {data.direction}
                      </b>
                    </span>
                  </div>
                  <div>
                    <Sun />
                    <span>
                      UV index
                      <b>
                        {data.uv} {data.uv < 6 ? "Moderate" : "High"}
                      </b>
                    </span>
                  </div>
                </div>
              )}
              <button
                className="estimate"
                onClick={() => setModal("Forecast source")}
              >
                <Info />
                Fictional demo
              </button>
            </>
          )}
        </div>
        {status !== "Demo synced" && status !== "Checking demo" && (
          <p className="status" role="status">
            {status} · Sample data only
          </p>
        )}
        {tab === "Forecast" ? (
          <div className="grid" key={city}>
            <div className="stack">
              <Hourly
                data={data}
                temp={temp}
                selected={selected}
                setSelected={setSelected}
              />
              <Readings data={data} inches={fahrenheit} />
              <button className="pilotLink" onClick={() => setPilot(true)}>
                Open private pilot · {cities[city]} →
              </button>

              <section className="card changes">
                <button
                  className="heading"
                  aria-expanded={expanded}
                  onClick={() => setExpanded(!expanded)}
                >
                  <h2>
                    <TrendingUp />
                    Forecast changes
                  </h2>
                  <ChevronDown />
                </button>
                <p>{summary}</p>
                {expanded && (
                  <>
                    <p>
                      Demo comparison · {baseline && clock(baseline)} to{" "}
                      {clock(data.as_of)} IST · {dayDate(data.as_of)}
                    </p>
                    {data.comparison.changes.map((c) => (
                      <div className="detail" key={c.time}>
                        {hour(c.time)} · {labels[c.before]} → {labels[c.after]}
                      </div>
                    ))}
                  </>
                )}
              </section>
              <section className="card">
                <h2>
                  <Route />
                  NH44 travel
                </h2>
                <p>
                  Current traffic status unavailable. Check official orders
                  before travelling.
                </p>
                <a href="https://trafficpolice.jk.gov.in/">
                  J&K Traffic Police <ArrowUpRight />
                </a>
              </section>
            </div>
            <div className="stack">
              <Daily data={data} temp={temp} />
              <Decisions data={data} inches={fahrenheit} />
              <section className="card">
                <h2>
                  <Bell />
                  Official alerts
                </h2>
                <p>Live warnings unavailable. Check the agency directly.</p>
                {sources}
              </section>
            </div>
          </div>
        ) : tab === "Alerts" ? (
          <div className="grid">
            <section className="card">
              <Alerts />
              {sources}
            </section>
            <section className="card">
              <h2>Exercise history</h2>
              <p>Fictional notices only. No active exercise.</p>
              {data.exercise_history
                .slice()
                .reverse()
                .map((n) => (
                  <div className="detail" key={n.revision}>
                    <b>{n.title}</b>
                    <br />
                    {dayDate(n.issued)} · {clock(n.issued)} IST
                    <br />
                    Revision {n.revision} · {n.action}{" "}
                    {n.places.length
                      ? " · " +
                        n.places.map((p) => cities[p as City]).join(", ")
                      : ""}
                  </div>
                ))}
            </section>
          </div>
        ) : (
          <section className="card live">
            <h2>
              <Radio />
              JK Live
            </h2>
            <p>
              Reviewed demo reports for {cities[city]}. Live sources have not
              been checked.
            </p>
            <Atlas key={city} data={data} inches={fahrenheit} />
            {data.reports.map((r) => (
              <article key={r.id}>
                <small>
                  Fictional local report · {dayDate(r.issued)} ·{" "}
                  {clock(r.issued)} IST
                </small>
                <h3>{r.title}</h3>
                <p>{r.text}</p>
              </article>
            ))}
          </section>
        )}
        <footer>
          <a href="/about">About Mausam JK</a>
          <span>Sample data only · All times in IST</span>
          <button onClick={() => setTick((t) => t + 1)}>
            <RefreshCw />
            {status} · Refresh
          </button>
        </footer>
      </main>
      <dialog ref={dialog} onClose={() => setModal("")} aria-label={modal}>
        <div className="heading">
          <h2>{modal}</h2>
          <button aria-label="Close" onClick={() => setModal("")}>
            <X />
          </button>
        </div>
        {modal === "Choose location" ? (
          Object.entries(cities).map(([id, name]) => (
            <button
              className="choice"
              key={id}
              onClick={() => {
                const key = id as City;
                setSelected(null);
                setCity(key);
                setData(demo[key]);
                setExpanded(false);
                setModal("");
              }}
            >
              {name} · {demo[id as City].division} division{" "}
              {city === id && <Check />}
            </button>
          ))
        ) : modal === "Settings" ? (
          <>
            <p>Temperature unit</p>
            {["Celsius", "Fahrenheit"].map((name, i) => (
              <button key={name} className="choice" onClick={() => setF(!!i)}>
                {name} {fahrenheit === !!i && <Check />}
              </button>
            ))}
            <p>Your location and unit are saved on this device.</p>
          </>
        ) : (
          <>
            <p>
              This prototype uses fictional weather, reports and exercise
              notices. Do not use it for safety or travel decisions.
            </p>
            <p>
              Fictional demo · No station observation available. Demo revision{" "}
              {data.revision} from {dayDate(data.as_of)}, {clock(data.as_of)}{" "}
              IST. The estimate expired at {clock(data.valid_until)} IST that
              day.
            </p>
            <p>Live warnings have not been checked.</p>
            {sources}
          </>
        )}
      </dialog>
    </>
  );
}
