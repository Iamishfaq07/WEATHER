// Only the static demo shell is eligible for offline use. Never cache API responses.
const CACHE =
  "mausam-demo-" + new URL(self.location.href).searchParams.get("v");
self.addEventListener("install", (event) => {
  event.waitUntil(
    (async () => {
      const cache = await caches.open(CACHE);
      const response = await fetch("/", { cache: "reload" });
      if (!response.ok) throw new Error("Cannot save demo shell");
      const html = await response.clone().text();
      const paths = Array.from(
        html.matchAll(/(?:src|href)="(\/_next\/static\/[^"]+)"/g),
        (match) => match[1],
      );
      await cache.addAll([
        ...new Set([...paths, "/brand.svg", "/overcast.webp", "/clouds.webp"]),
      ]);
      await cache.put("/", response);
      // The optional project tour must never prevent the weather shell
      // from installing when a connection drops midway through a download.
      try {
        const tour = await fetch("/about", { cache: "reload" });
        if (tour.ok) {
          const page = await tour.clone().text();
          const chunks = Array.from(
            page.matchAll(/(?:src|href)="(\/_next\/static\/[^"]+)"/g),
            (match) => match[1],
          );
          const shots = ["sky-dial", "dial", "atlas", "hi", "ur"].map(
            (name) => "/preview/" + name + ".jpg",
          );
          await cache.addAll([
            ...new Set([...chunks.filter((p) => !paths.includes(p)), ...shots]),
          ]);
          await cache.put("/about", tour);
        }
      } catch {}
      await self.skipWaiting();
    })(),
  );
});
self.addEventListener("activate", (event) =>
  event.waitUntil(
    (async () => {
      for (const key of await caches.keys())
        if (key.startsWith("mausam-demo-") && key !== CACHE)
          await caches.delete(key);
      await self.clients.claim();
    })(),
  ),
);
self.addEventListener("fetch", (event) => {
  const url = new URL(event.request.url);
  if (url.origin !== location.origin || event.request.method !== "GET") return;
  if (
    event.request.mode === "navigate" &&
    ["/", "/about"].includes(url.pathname)
  ) {
    event.respondWith(
      fetch(event.request).catch(() => caches.match(url.pathname)),
    );
  } else if (
    url.pathname.startsWith("/_next/static/") ||
    url.pathname.startsWith("/preview/") ||
    ["/brand.svg", "/clouds.webp", "/overcast.webp"].includes(url.pathname)
  ) {
    event.respondWith(
      caches.match(event.request).then((hit) => hit || fetch(event.request)),
    );
  }
});
