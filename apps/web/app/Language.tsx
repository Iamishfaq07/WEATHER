"use client";
import { useEffect, useState } from "react";
import phrases from "./phrases.json";

const table: Record<string, string[]> = phrases;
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
    if (table[key]) return table[key][lang - 1];
    let text = key;
    for (const [term, values] of Object.entries(table)) {
      if (term.length >= 5) text = text.replaceAll(term, values[lang - 1]);
    }
    return lang === 2
      ? text.replace(
          /\d{2} [A-Z][a-z]{2} \d{2}:\d{2}(?:–\d{2} [A-Z][a-z]{2} \d{2}:\d{2})?(?: IST)?/g,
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
