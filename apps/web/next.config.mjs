export default {
  output: process.env.STANDALONE === "1" ? "standalone" : undefined,
  env: { NEXT_PUBLIC_SHELL_ID: String(Date.now()) },
  devIndicators: false,
  async rewrites() {
    return [
      {
        source: "/api/:path*",
        destination:
          (process.env.API_URL || "http://127.0.0.1:8090") + "/:path*",
      },
    ];
  },
};
