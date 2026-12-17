import { defineConfig, type Plugin } from "vite";
import react from "@vitejs/plugin-react";
import tailwind from "@tailwindcss/vite";
import { fileURLToPath } from "node:url";

/**
 * Build of the static demo: the original frontend sources plus the demo data
 * layer in ./shim. The original Frontend/vite.config.ts (which builds into the
 * ASP.NET wwwroot) is untouched.
 */
const root = fileURLToPath(new URL(".", import.meta.url));
const base = process.env.NEXUS_BASE || "/zewail-nexus/";

/** The app hardcodes public asset paths at the site root; make them base-aware. */
function assetPaths(): Plugin {
  return {
    name: "nexus-demo-asset-paths",
    enforce: "pre",
    transform(code, id) {
      if (!/\/src\/[^/]+\.tsx?$/.test(id)) return null;
      let out = code;
      // Served from a GitHub Pages project path, the router needs the base prefix.
      if (/\/src\/main\.tsx$/.test(id))
        out = out.replace("<BrowserRouter>", "<BrowserRouter basename={import.meta.env.BASE_URL}>");
      if (out.includes('"/seal.svg"') || out.includes('"/wordmark'))
        out = out
          .replace(/src="\/seal\.svg"/g, 'src={import.meta.env.BASE_URL + "seal.svg"}')
          .replace(/"\/wordmark-light\.svg"/g, 'import.meta.env.BASE_URL + "wordmark-light.svg"')
          .replace(/"\/wordmark\.svg"/g, 'import.meta.env.BASE_URL + "wordmark.svg"');
      return out;
    },
    transformIndexHtml(html) {
      return html.replace(/%BASE%/g, base);
    },
  };
}

export default defineConfig({
  root,
  base,
  publicDir: fileURLToPath(new URL("../public", import.meta.url)),
  plugins: [react(), tailwind(), assetPaths()],
  build: {
    outDir: fileURLToPath(new URL("../dist-demo", import.meta.url)),
    emptyOutDir: true,
    chunkSizeWarningLimit: 900,
    rollupOptions: {
      output: {
        manualChunks: { charts: ["recharts"], react: ["react", "react-dom", "react-router-dom"] },
      },
    },
  },
});
