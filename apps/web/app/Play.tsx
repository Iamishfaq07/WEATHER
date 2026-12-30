"use client";
import { useEffect, useState } from "react";
import type { components } from "./api";
type Card = components["schemas"]["Card"];
type Round = {
  day: number;
  answer: string;
  pick: string;
  streak: number;
  lines: string[];
  imperial: string[];
  source: string;
};
function read<T>(key: string): T | undefined {
  try {
    return JSON.parse(localStorage.getItem(key) ?? "null") ?? undefined;
  } catch {
    return;
  }
}
function save(key: string, value: unknown) {
  try {
    localStorage.setItem(key, JSON.stringify(value));
  } catch {}
}
export function Play({
  c,
  asOf,
  demo,
  city,
  inches,
  t,
}: {
  c: Card;
  asOf: string;
  demo: boolean;
  city: string;
  inches: boolean;
  t: (s: string) => string;
}) {
  const day = Math.floor((Date.parse(asOf) + 19800000) / 86400000);
  const key = "mausam:" + demo + ":" + c.key + (c.answer ? "" : city);
  const [round, set] = useState<Round>();
  const [past, remember] = useState<string>();
  const [vote, voted] = useState<string>();
  useEffect(() => {
    if (c.answer) {
      set(read<Round>(key));
      return;
    }
    remember(read<string>(key + (day - 1)));
    voted(read<string>(key + "vote"));
    if (!read(key + day)) save(key + day, [...c.lines, c.source].join(" · "));
    try {
      localStorage.removeItem(key + (day - 2));
    } catch {}
  }, [key, day, c]);
  if (!c.answer)
    return past ? (
      <div>
        <strong>{t("Was it right?")}</strong>
        <p>{t(past)}</p>
        {["Yes", "No"].map((v) => (
          <button
            key={v}
            aria-pressed={vote === day + v}
            onClick={() => {
              save(key + "vote", day + v);
              voted(day + v);
            }}
          >
            {t(v)}
          </button>
        ))}
      </div>
    ) : null;
  if (round?.day === day)
    return (
      <div aria-live="polite">
        <strong>
          {t(round.answer === round.pick ? "Correct" : "Try tomorrow")} ·{" "}
          {t(round.answer)} · {t("Streak")} {round.streak}
        </strong>
        {(inches ? round.imperial : round.lines).map((l) => (
          <p key={l}>{t(l)}</p>
        ))}
        <small>{t(round.source)}</small>
      </div>
    );
  return (
    <div className="modes">
      {["Srinagar", "Jammu", "Tie"].map((pick) => (
        <button
          key={pick}
          onClick={() => {
            const last = read<Round>(key) ?? round;
            if (last?.day === day) {
              set(last);
              return;
            }
            const streak =
              pick === c.answer
                ? 1 +
                  (last && day - last.day <= 2 && day > last.day
                    ? last.streak
                    : 0)
                : 0;
            const next = {
              day,
              answer: c.answer!,
              pick,
              streak,
              lines: c.lines,
              imperial: c.imperial,
              source: c.source,
            };
            save(key, next);
            set(next);
          }}
        >
          {pick === "Srinagar" ? "A · " : pick === "Jammu" ? "B · " : ""}
          {t(pick)}
        </button>
      ))}
    </div>
  );
}
