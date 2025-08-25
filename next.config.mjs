import fs from "node:fs";
import path from "node:path";

import withPWAFactory from "@ducanh2912/next-pwa";

const optimizeImports = [
  "react",
  "react-dom",
  "three",
  "@react-three/fiber",
  "@react-three/drei",
  "@react-three/rapier",
  "@react-three/postprocessing",
  "@react-spring/three",
  "motion/react",
  "rapier",
  "maath",
  "camera-controls",
];

export default function config(phase) {
  const isDev =
    phase === "development" || process.env.NODE_ENV === "development";
  const isProdBuild =
    phase === "production" || process.env.NODE_ENV === "production";

  const experimental = {
    optimizePackageImports: optimizeImports,
    reactCompiler: process.env.REACT_COMPILER === "1" ? true : undefined,
    typedRoutes: isProdBuild,
    viewTransition: true,
    webVitalsAttribution: ["CLS", "LCP", "FID"],
  };

  const pkgPath = path.resolve(process.cwd(), "package.json");
  const pkg = JSON.parse(fs.readFileSync(pkgPath, "utf8"));
  const cacheVersion = pkg.version || "v1";

  const runtimeCaching = [
    {
      urlPattern: /^https?.*\\.(?:png|jpg|jpeg|svg|gif|webp|avif)$/,
      handler: "StaleWhileRevalidate",
      options: {
        cacheName: `images-${cacheVersion}`,
        expiration: { maxEntries: 40, maxAgeSeconds: 60 * 60 * 24 * 30 },
      },
    },
    {
      urlPattern: /^https?.*\\.(?:glb|gltf)$/,
      handler: "CacheFirst",
      options: {
        cacheName: `models-${cacheVersion}`,
        expiration: { maxEntries: 2 },
      },
    },
    {
      urlPattern: /^https?.*\\.(?:js|css)$/,
      handler: "StaleWhileRevalidate",
      options: {
        cacheName: `assets-${cacheVersion}`,
        expiration: { maxEntries: 20 },
      },
    },
    {
      urlPattern: ({ request }) => request.mode === "navigate",
      handler: "NetworkFirst",
      options: {
        cacheName: `pages-${cacheVersion}`,
        networkTimeoutSeconds: 3,
        expiration: { maxEntries: 50, maxAgeSeconds: 60 * 60 * 24 * 7 },
        precacheFallback: { fallbackURL: "/offline.html" },
      },
    },
    {
      urlPattern: /\\.(?:woff2?|ttf|otf)$/,
      handler: "StaleWhileRevalidate",
      options: {
        cacheName: `fonts-${cacheVersion}`,
        expiration: { maxEntries: 15, maxAgeSeconds: 60 * 60 * 24 * 365 },
      },
    },
    {
      urlPattern: ({ url }) => url.origin.includes("fonts.googleapis.com"),
      handler: "StaleWhileRevalidate",
      options: { cacheName: `google-font-styles-${cacheVersion}` },
    },
    {
      urlPattern: ({ url }) => url.origin.includes("fonts.gstatic.com"),
      handler: "CacheFirst",
      options: {
        cacheName: `google-font-files-${cacheVersion}`,
        expiration: { maxEntries: 10, maxAgeSeconds: 60 * 60 * 24 * 365 },
      },
    },
    {
      urlPattern: /\\.(?:mp3|wav|ogg|mp4|webm)$/,
      handler: "CacheFirst",
      options: {
        cacheName: `media-${cacheVersion}`,
        expiration: { maxEntries: 30, maxAgeSeconds: 60 * 60 * 24 * 30 },
      },
    },
    {
      urlPattern: /\/api\/.*$/,
      handler: "NetworkFirst",
      options: {
        cacheName: `api-${cacheVersion}`,
        networkTimeoutSeconds: 4,
        expiration: { maxEntries: 80, maxAgeSeconds: 60 * 60 * 24 },
      },
    },
  ];

  const withPWA = withPWAFactory({
    dest: "public",
    disable: isDev,
    register: true,
    cacheOnFrontEndNav: true,
    reloadOnOnline: true,
    sw: "sw.js",
    workboxOptions: {
      cleanupOutdatedCaches: true,
      clientsClaim: true,
      runtimeCaching,
      ignoreURLParametersMatching: [/^utm_/, /^fbclid$/],
      exclude: [
        /workbox-.*\\.js$/,
        /.*workbox.*\\.js$/,
        /swe-worker-.*\\.js$/,
        /.*swe-worker.*\\.js$/,
      ],
      maximumFileSizeToCacheInBytes: 4 * 1024 * 1024,
    },
  });

  const baseConfig = {
    output: "export",
    reactStrictMode: true,
    images: {
      domains: ["localhost", "metaverso.millahue.tech"],
      formats: ["image/webp", "image/avif"],
      remotePatterns: [{ protocol: "https", hostname: "**" }],
    },
    eslint: { ignoreDuringBuilds: true },
    typescript: { ignoreBuildErrors: true },
    experimental,
    transpilePackages: [
      "three",
      "three-stdlib",
      "@react-three/drei",
      "troika-three-text",
    ],
    trailingSlash: false,
    productionBrowserSourceMaps: process.env.SOURCE_MAPS === "1",
    assetPrefix:
      process.env.CDN_PREFIX ??
      (!isDev ? "https://sandbox.millahue.tech" : undefined),
    logging: {
      fetches: { fullUrl: false },
    },
  };

  const plugins = [withPWA];
  return plugins.reduce(
    (cfg, plugin) => (plugin ? plugin(cfg) : cfg),
    baseConfig
  );
}
