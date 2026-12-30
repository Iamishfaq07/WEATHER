"use client";
export function useLanguage() {
  return { t: (text: string) => text, dir: "ltr", code: "en" };
}
export function Alerts() {
  const { t, dir, code } = useLanguage();
  return (
    <div dir={dir} lang={code}>
      <h2>{t("Official alerts")}</h2>
      <p>
        {t("Live warnings unavailable")} · {t("Check IMD and SACHET directly.")}
      </p>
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
    </details>
  );
}
