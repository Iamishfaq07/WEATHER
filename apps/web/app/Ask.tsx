"use client";
import { planQuestion } from "./FieldGuide";
import { useState } from "react";
import type { components } from "./api";
import { towns } from "./Atlas";

type Data =
  components["schemas"]["Estimate"] | components["schemas"]["Snapshot"];
// Only unambiguous, whole-hour lookups on the current IST timeline.
const fullHour = /\b(1[0-2]|[1-9])(?::00)?\s*(am|pm)\b/i;
function lookup(data: Data, input: string, topic: string, imperial: boolean) {
  const match = input.match(fullHour);
  if (!match) return;
  const target =
    (Number(match[1]) % 12) + (match[2].toLowerCase() === "pm" ? 12 : 0);
  const local = (time: string) => new Date(Date.parse(time) + 330 * 60000);
  const row = data.hourly.find((h) => local(h.time).getUTCHours() === target);
  const missing =
    "That interval is unavailable. Check the dated decision card.";
  if (
    !row ||
    (/\btoday\b/i.test(input) &&
      local(row.time).getUTCDate() !== local(data.as_of).getUTCDate())
  )
    return missing;
  const stamp =
    new Date(row.time).toLocaleString("en-IN", {
      timeZone: "Asia/Kolkata",
      dateStyle: "medium",
      timeStyle: "short",
    }) + " IST";
  if (topic === "visibility")
    return (
      stamp +
      " · " +
      (imperial
        ? (row.visibility_m / 1609.344).toFixed(2) + " mi"
        : row.visibility_m + " m") +
      " visibility. Fog and travel status are unconfirmed."
    );
  if (topic === "air") {
    const a = data.air_quality?.hourly.find(
      (v) => Date.parse(v.time) === Date.parse(row.time),
    );
    return a
      ? stamp +
          " · PM₂.₅ " +
          a.pm2_5 +
          " µg/m³ · PM₁₀ " +
          a.pm10 +
          " µg/m³ · US AQI " +
          a.us_aqi
      : missing;
  }
  if (topic === "timing") {
    const mm = (v: number) =>
      imperial ? (v / 25.4).toFixed(2) + " in" : v + " mm";
    const snow = imperial
      ? (row.snowfall_cm / 2.54).toFixed(2) + " in"
      : row.snowfall_cm + " cm";
    return (
      stamp +
      " · " +
      (row.condition === "partly"
        ? "partly cloudy"
        : row.condition === "freezing"
          ? "Freezing precipitation"
          : row.condition === "storm"
            ? "Thunderstorm"
            : row.condition) +
      " · " +
      row.probability +
      "% precipitation chance. Hour ending at this time · " +
      mm(row.precipitation_mm) +
      " total precipitation · " +
      mm(row.rain_mm) +
      " rain · " +
      snow +
      " snow."
    );
  }
  return missing;
}

// Text selects a card. Only the snapshot supplies measurements.
function intent(input: string, city: string) {
  const q = input.trim().toLowerCase();
  if (
    !q ||
    /\b(status|closed|open|blocked|airport|flight|safe|safety|warning|alert|road|drive|landslide|closure|kargil|pulwama|anantnag|baramulla|kathua|rajouri|doda|samba|dubai|imd|avalanche|cpcb|naqi|tomorrow|yesterday|weekend|minutes?|cancelled|delay|danger|flood|emergency|next week|delhi|mumbai|leh|london)\b|\d/.test(
      q.replace(/pm2\.5|nh-?44/g, "").replace(fullHour, ""),
    )
  )
    return;
  if (/\b(before|after|by|within|between)\b/.test(q)) return;
  if (/[\u0600-\u06ff\u0900-\u097f]/.test(q)) return;
  if (towns.some((t) => t !== city && q.includes(t))) return;
  for (const match of q.matchAll(/\b(?:in|at|near|for)\s+([a-z]+)/g)) {
    if (
      ![
        city,
        "my",
        "a",
        "an",
        "the",
        "school",
        "this",
        "today",
        "now",
        "tonight",
        "apples",
        "apple",
        "fog",
      ].includes(match[1])
    )
      return;
  }
  if (/aqi|pm2|air quality|smog/.test(q)) return "air";
  if (/fog|visibility|dhund/.test(q)) return "visibility";
  if (/freeze level|freezing|snow line|snowline/.test(q)) return "freezing";
  if (/frost|orchard|hail|chill hour|apple/.test(q)) return "orchard";
  if (/elevations|gondola/.test(q)) return "gulmarg";
  if (/most snow|regional snow|snowiest/.test(q)) return "snow24";
  if (/model revision|accuracy/.test(q)) return "verification";
  if (/rain|snow|dry gap|umbrella|precipitation|barish/.test(q))
    return "timing";
}
export function Ask({
  data,
  inches,
  t,
}: {
  data: Data;
  inches: boolean;
  t: (s: string) => string;
}) {
  const [query, set] = useState("");
  const [topic, select] = useState<string>();
  const card = data.cards?.find((c) => c.key === topic);
  const detail = card && lookup(data, query, card.key, inches);
  return (
    <details className="ask">
      <summary>
        {t("Ask Mausam")} · {data.place_id.toUpperCase()}
      </summary>
      <form
        onSubmit={(e) => {
          e.preventDefault();
          select(
            planQuestion(data, query, inches)
              ? "plan"
              : (intent(query, data.place_id) ?? "outside"),
          );
        }}
      >
        <label>
          {t("Ask about this forecast")}
          <input
            maxLength={180}
            value={query}
            onChange={(e) => {
              set(e.target.value);
              select(undefined);
            }}
            placeholder={t("Any dry gaps?")}
          />
        </label>
        <button type="submit">{t("Ask")}</button>
      </form>
      <div className="modes">
        {[
          ["compare", "Compare departures"],
          ["trip", "Trip layers"],
          ["timing", "Timing windows"],
          ["visibility", "Fog & visibility"],
          ["air", "Air quality"],
          ["orchard", "Frost & apple chill"],
          ["snow24", "Regional snow"],
        ].map(([key, label]) => (
          <button
            key={key}
            aria-pressed={key === topic}
            onClick={() => {
              set("");
              select(key);
            }}
          >
            {t(label)}
          </button>
        ))}
      </div>
      <div aria-live="polite">
        {topic &&
          (topic === "plan" ? (
            <p>
              {planQuestion(data, query, inches)} ·{" "}
              {data.demo ? "Fictional demo" : "Open-Meteo estimate"} ·{" "}
              {data.place_id}
            </p>
          ) : card ? (
            <>
              {detail ? (
                <p>
                  <bdi>{t(detail)}</bdi>
                </p>
              ) : (
                <>
                  <strong>
                    {t(inches ? card.imperial_title : card.title)}
                  </strong>
                  {(inches ? card.imperial : card.lines).map((line, i) => (
                    <p key={i}>{t(line)}</p>
                  ))}
                </>
              )}
              <small>{t(card.source)}</small>
            </>
          ) : (
            <p>
              {t("Outside this forecast")} ·{data.place_id.toUpperCase()}.{" "}
              {t("Check official sources.")}
            </p>
          ))}
      </div>
      <small>
        {t("On-device topic matching")} ·{" "}
        {t(data.demo ? "Fictional demo" : "Model estimate")} ·{" "}
        {t("Questions stay in this tab.")}
      </small>
    </details>
  );
}
