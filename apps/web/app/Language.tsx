"use client";
import { useEffect, useState } from "react";
import phrases from "./phrases.json";

const table: Record<string, string[]> = phrases;
const terms = Object.keys(table)
  .sort((a, b) => b.length - a.length)
  .map((x) => x.replace(/[.*+?^${}()|[\]\\]/g, "\\$&"));
const pattern = new RegExp(
  "(?<![a-zA-Z])(?:" + terms.join("|") + ")(?![a-zA-Z₀-₉])",
  "g",
);
export function useLanguage() {
  const [lang, set] = useState(0);
  useEffect(() => {
    const change = (event: Event) => set((event as CustomEvent<number>).detail);
    const restore = () => {
      try {
        const i = Number(localStorage.getItem("cardLanguage"));
        set(i === 1 || i === 2 ? i : 0);
      } catch {}
    };
    restore();
    window.addEventListener("cardLanguage", change);
    window.addEventListener("storage", restore);
    return () => {
      window.removeEventListener("cardLanguage", change);
      window.removeEventListener("storage", restore);
    };
  }, []);
  const t = (key: string) => {
    if (!lang) return key;
    const text = key.replace(pattern, (part) => table[part][lang - 1]);
    return lang === 2
      ? text.replace(
          /\d{2} [^\s]+ \d{2}:\d{2}(?:–\d{2} [^\s]+ \d{2}:\d{2})?(?: IST)?/g,
          "\u2066$&\u2069",
        )
      : text;
  };
  const picker = (
    <div className="modes">
      {["English", "हिन्दी", "اردو"].map((label, i) => (
        <button
          key={i}
          aria-pressed={i === lang}
          onClick={() => {
            window.dispatchEvent(
              new CustomEvent("cardLanguage", { detail: i }),
            );
            try {
              localStorage.setItem("cardLanguage", String(i));
            } catch {}
          }}
        >
          {label}
        </button>
      ))}
      {lang !== 0 && (
        <p>{t("Review")} · Translation preview · needs native review</p>
      )}
    </div>
  );
  return {
    picker,
    t,
    dir: lang === 2 ? "rtl" : "ltr",
    code: ["en", "hi", "ur"][lang],
  };
}

export function Alerts() {
  const { picker, t, dir, code } = useLanguage();
  return (
    <div dir={dir} lang={code}>
      <h2>{t("Official alerts")}</h2>
      <p>
        {t("Live warnings unavailable")} · {t("Check IMD and SACHET directly.")}
      </p>
      {picker}
    </div>
  );
}

const guides = {
  atlas:
    "Each dot is one model point. Select a town and move through the hours.",
  radar: "Radar shows past echoes. A blank area can mean missing coverage.",
  freezing:
    "Compare the zero-degree height with your elevation. Moisture matters too.",
  air: "Particle mass and AQI are different scales. Compare like with like.",
};
export function Guide({ layer }: { layer: keyof typeof guides }) {
  const { t, dir, code } = useLanguage();
  return (
    <details lang={code} dir={dir}>
      <summary>{t("How to read")}</summary>
      <p>{t(guides[layer])}</p>
      {code !== "en" && <p>{t("Review")}</p>}
    </details>
  );
}
