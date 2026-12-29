"use client";
import { useState } from "react";
const screens = [
  [
    "Sky dial",
    "sky-dial",
    "Will it rain before I get home?",
    "Turn the dial through a day in Srinagar. The forecast has shifted by two hours. Watch the sky change with it.",
    "Srinagar dial with a fictional morning forecast",
  ],
  [
    "Rain",
    "dial",
    "Rain moves up to 6 PM.",
    "The same dial, later in the day. The curve follows the temperature and the bars mark wet hours.",
    "Rain falling at 6 PM in the simulated forecast",
  ],
  [
    "Map",
    "atlas",
    "Where could it snow?",
    "Pick a town, then slide through the hours. See when snow is expected in Gulmarg and compare the same hour in nearby towns.",
    "Snow layer on the regional forecast map",
  ],
  [
    "Urdu",
    "ur",
    "Read the day in Urdu.",
    "Try the right-to-left forecast cards or switch to Hindi. These are translation previews awaiting native review.",
    "Urdu translation preview with native review notice",
  ],
  [
    "Hindi",
    "hi",
    "Read the day in Hindi.",
    "See when rain is expected and how long the drier gaps last. These translations still need native review.",
    "Hindi translation preview with native review notice",
  ],
];
export default function Tour() {
  const [index, show] = useState(0);
  const [, file, heading, description, alt] = screens[index];
  return (
    <section className={"tour scene-" + file} aria-label="iPhone tour">
      <div className="tourText">
        <p className="eyebrow">Jammu &amp; Kashmir · Open source</p>
        <div aria-live="polite">
          <h1>{heading}</h1>
          <p>{description}</p>
        </div>
        <div
          className="tourPages"
          role="group"
          aria-label="Choose a screenshot"
        >
          {screens.map(([name], i) => (
            <button
              key={name}
              aria-pressed={i === index}
              onClick={() => show(i)}
            >
              {name}
            </button>
          ))}
        </div>
        <a className="try" href="/">
          Explore the web demo →
        </a>
        <small>Fictional forecasts · iPhone app in development</small>
      </div>
      <div className="tourDevice">
        <img
          key={file}
          src={"/preview/" + file + ".jpg"}
          alt={alt}
          width="720"
          height="1561"
        />
      </div>
    </section>
  );
}
