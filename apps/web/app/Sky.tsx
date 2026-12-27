import { useId } from "react";
import type { components } from "./api";
export type Condition = components["schemas"]["Hour"]["condition"];
export const labels = {
  partly: "Partly cloudy",
  sunny: "Sunny",
  cloudy: "Cloudy",
  rain: "Rain",
};

export function Sky({
  kind,
  night = false,
}: {
  kind: Condition;
  night?: boolean;
}) {
  const id = useId();
  const sun = kind === "sunny";
  return (
    <svg
      className="sky"
      viewBox="0 0 64 60"
      role="img"
      aria-label={night && sun ? "Clear" : labels[kind]}
    >
      <defs>
        <linearGradient id={id + "a"} x2="0" y2="1">
          <stop stopColor="#fff" />
          <stop offset="1" stopColor="#bccfe4" />
        </linearGradient>
        <linearGradient id={id + "b"} x2=".3" y2="1">
          <stop stopColor="#ffdb49" />
          <stop offset="1" stopColor="#ff9a0b" />
        </linearGradient>
      </defs>
      {(sun || kind === "partly") && (
        <g transform={sun ? "translate(32 30)" : "translate(39 22) scale(.82)"}>
          {night ? (
            <path fill="#7c94de" d="M6-21A22 22 0 1 0 21 9 21 21 0 0 1 6-21" />
          ) : (
            <>
              {Array.from({ length: 8 }, (_, i) => (
                <path
                  key={i}
                  transform={"rotate(" + i * 45 + ")"}
                  stroke="#ffb316"
                  strokeWidth="4.3"
                  strokeLinecap="round"
                  d="M0-21v-5"
                />
              ))}
              <circle r="16.5" fill={"url(#" + id + "b)"} />
            </>
          )}
        </g>
      )}
      {!sun && (
        <g
          transform={
            kind === "rain"
              ? "translate(0 -10)"
              : kind === "cloudy"
                ? "translate(0 -4)"
                : "translate(-2 0)"
          }
        >
          {kind !== "partly" && (
            <path
              fill="#9eb3cb"
              d="M27 37a11 11 0 0 1 1-22 14 14 0 0 1 26 6 8 8 0 0 1 0 16Z"
            />
          )}
          <path
            fill={"url(#" + id + "a)"}
            stroke="#b1c7df"
            strokeWidth=".7"
            d="M15 51a11 11 0 0 1-1-22 16 16 0 0 1 31 2 10 10 0 1 1 1 20Z"
          />
        </g>
      )}
      {kind === "rain" && (
        <path
          stroke="#368eeb"
          strokeWidth="4"
          strokeLinecap="round"
          d="m18 46-3 6m15-4-4 8m16-10-3 6"
        />
      )}
    </svg>
  );
}
