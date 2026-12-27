import "@fontsource-variable/inter";
import "./style.css";
export const metadata = {
  title: "Mausam JK | Jammu & Kashmir Weather",
  description:
    "Explore sample local forecasts, changes and official weather resources for Srinagar and Jammu.",
};
export default function Layout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en">
      <body>{children}</body>
    </html>
  );
}
