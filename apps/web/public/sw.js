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
  if (event.request.mode === "navigate" && url.pathname === "/") {
    event.respondWith(fetch(event.request).catch(() => caches.match("/")));
  } else if (
    url.pathname.startsWith("/_next/static/") ||
    ["/brand.svg", "/clouds.webp", "/overcast.webp"].includes(url.pathname)
  ) {
    event.respondWith(
      caches.match(event.request).then((hit) => hit || fetch(event.request)),
    );
  }
});
