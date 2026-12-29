"use client";
import { useState } from "react";
import { useLanguage } from "./Language";
import type { components } from "./api";

export const towns = [
  "srinagar",
  "jammu",
  "gulmarg",
  "sonamarg",
  "pahalgam",
  "patnitop",
  "banihal",
  "kupwara",
];
const layers = ["Temperature", "Snow", "Precipitation", "Visibility"] as const;
type Data =
  components["schemas"]["Estimate"] | components["schemas"]["Snapshot"];
type Site = components["schemas"]["Site"];
const stamp = (date: string) =>
  new Date(date).toLocaleString("en-IN", {
    timeZone: "Asia/Kolkata",
    dateStyle: "medium",
    timeStyle: "short",
  }) + " IST";
const title = (s: string) => s[0].toUpperCase() + s.slice(1);
export function Atlas({ data, inches }: { data: Data; inches: boolean }) {
  const { t, dir, code } = useLanguage();
  const [place, pick] = useState<string>(data.place_id);
  const [layer, choose] = useState<(typeof layers)[number]>("Temperature");
  const [hour, setHour] = useState(0);
  const sites = data.decisions.sites.filter(
    (s) =>
      towns.includes(s.place) &&
      s.series?.length === 25 &&
      s.latitude != null &&
      s.longitude != null,
  );
  const selected = sites.find((s) => s.place === place) ?? sites[0];
  if (!selected) return <p>{t("Regional map unavailable.")}</p>;
  const value = (s: Site) => {
    const h = s.series![hour];
    switch (layer) {
      case "Temperature":
        return inches
          ? Math.round(32 + h.temperature * 1.8) + " °F"
          : h.temperature + " °C";
      case "Visibility":
        return h.visibility_m + " m";
      case "Precipitation":
        return inches
          ? (h.precipitation_mm / 25.4).toFixed(2) + " in"
          : h.precipitation_mm + " mm";
      case "Snow":
        return inches
          ? (h.snowfall_cm / 2.54).toFixed(2) + " in"
          : h.snowfall_cm + " cm";
    }
  };
  const when = stamp(selected.series![hour].time);
  const source = data.demo
    ? "Fictional demo"
    : "Open-Meteo estimate · CC BY 4.0";
  return (
    <section className="atlas" dir={dir} lang={code}>
      <h2>{t("Across J&K")}</h2>
      {code !== "en" && (
        <small>Translation preview · needs native review</small>
      )}
      <p>
        {t(source)} · {t("Point forecasts only")}
      </p>
      <div className="modes">
        {layers.map((v) => (
          <button key={v} aria-pressed={v === layer} onClick={() => choose(v)}>
            {t(v)}
          </button>
        ))}
      </div>
      <div className="atlasBody">
        <div className="atlasGrid" dir="ltr">
          <b>↑ N</b>
          {sites.map((s) => (
            <button
              key={s.place}
              onClick={() => pick(s.place)}
              aria-pressed={s.place === selected.place}
              aria-label={
                title(s.place) + ", " + value(s) + ", " + when + ", " + source
              }
              style={{
                left: ((s.longitude! - 74.05) / 1.6) * 100 + "%",
                top: ((34.85 - s.latitude!) / 2.45) * 100 + "%",
              }}
            >
              <span>{s.place.slice(0, 3).toUpperCase()}</span>
              {value(s)}
            </button>
          ))}
        </div>
        <div>
          <h3 aria-live="polite">
            {title(selected.place)} · {value(selected)}
          </h3>
          <p>
            {t(
              layer === "Snow" || layer === "Precipitation"
                ? "Hour ending"
                : "At",
            )}{" "}
            <bdi>{when}</bdi>
          </p>
          <input
            type="range"
            dir="ltr"
            aria-label="Forecast hour"
            aria-valuetext={when}
            value={hour}
            min="0"
            max="24"
            onChange={(e) => setHour(Number(e.target.value))}
          />
          <small>
            {t(source)} · {t("Retrieved")}{" "}
            <bdi>{stamp(selected.retrieved_at)}</bdi> · {t("valid to")}{" "}
            <bdi>{stamp(data.valid_until)}</bdi>
          </small>
          <div className="modes">
            {sites.map((s) => (
              <button
                key={s.place}
                aria-pressed={s.place === selected.place}
                onClick={() => pick(s.place)}
              >
                {title(s.place)}
              </button>
            ))}
          </div>
        </div>
      </div>
    </section>
  );
}
