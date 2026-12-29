import Tour from "./Tour";
import "./project.css";
export const metadata = {
  title: "Mausam JK · Weather for Jammu & Kashmir",
  description:
    "An open-source, iPhone-first forecast for Jammu & Kashmir by Ishfaq Ahmad Bhat. Explore a fictional day, see the app and check its sources.",
};
const repo = "https://github.com/Iamishfaq07/WEATHER";
export default function Project() {
  return (
    <main className="project">
      <div className="projectBar">
        <a className="wordmark" href="/">
          <img alt="" width="36" height="36" src="/brand.svg" />
          Mausam JK
        </a>
        <a href="#trust">Sources</a>
        <a href={repo}>GitHub ↗</a>
      </div>
      <Tour />
      <div className="projectBody">
        <section className="projectNotes" id="trust">
          <div>
            <p className="eyebrow">01 / Forecasts</p>
            <h2>What does the sky tell you?</h2>
            <p>
              The sample day is fictional. The private pilot uses hourly
              Open-Meteo estimates. Rain and snow amounts cover the hour ending
              at the time shown. See the dry gaps and the hours when
              precipitation is expected to peak.
            </p>
            <a href={repo + "/blob/main/docs/sources.md"}>
              Read the source notes ↗
            </a>
          </div>
          <div>
            <p className="eyebrow">02 / Travel</p>
            <h2>Before you leave</h2>
            <p>
              Low visibility can affect travel. A forecast cannot confirm an
              open road, an operating lift or a flight departure. Check travel
              authorities and official warnings before making a decision.
            </p>
            <a href="https://sachet.ndma.gov.in/">SACHET ↗</a>{" "}
            <a href="https://mausam.imd.gov.in/responsive/districtWiseWarningGIS.php">
              IMD ↗
            </a>
          </div>
          <div>
            <p className="eyebrow">03 / Coverage</p>
            <h2>Know the limits</h2>
            <p>
              Air quality is a CAMS model estimate, not a CPCB station. US and
              European AQI differ from India NAQI. Regional pins show forecasts
              for named places. Blank radar areas may lack coverage.
            </p>
            <a href="https://open-meteo.com/">Open-Meteo &amp; CAMS ↗</a>{" "}
            <a href="https://creativecommons.org/licenses/by/4.0/">
              CC BY 4.0 ↗
            </a>
            <p>
              Weather data by RainViewer for optional past radar. J&amp;K
              coverage is unverified.
            </p>
          </div>
        </section>
        <section className="projectPrivacy" id="privacy">
          <h2>Privacy &amp; support</h2>
          <p>
            No account, analytics SDK or location permission is required. The
            demo and your preferences stay on your device. The private pilot
            requests a named town from its configured server, which can log your
            IP address and the requested town. Saved estimates retain their
            original expiry. iPhone reminders are optional. Paired Apple devices
            can receive the selected forecast.
          </p>
          <p>
            Typed questions are matched on your device. An indoor air reading
            stays in the current view. Clear site data or remove the app to
            clear its local storage. External links open services with their own
            privacy policies. Please leave private details out of public issues.
          </p>
          <a href={repo + "/issues"}>Report a problem or suggest a place ↗</a>
        </section>
        <div className="byline">
          <span>
            Created by{" "}
            <a href="https://github.com/Iamishfaq07">Ishfaq Ahmad Bhat</a>
          </span>
          <a href={repo + "/blob/main/LICENSE"}>MIT licensed code ↗</a>
        </div>
      </div>
    </main>
  );
}
