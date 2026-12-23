/** Adds the GitHub Pages 404 fallback and .nojekyll to the built site. */
import { readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";

const base = process.env.NEXUS_BASE || "/zewail-nexus/";
const out = new URL("../dist-demo/", import.meta.url).pathname;
const html = readFileSync(join(out, "index.html"), "utf8");
const redirect = `<script>
  (function () {
    var base = ${JSON.stringify(base)};
    var path = location.pathname;
    var rest = path.indexOf(base) === 0 ? path.slice(base.length) : path.replace(/^\\//, "");
    location.replace(location.origin + base + "?p=" + encodeURIComponent(rest));
  })();
</script>
`;
writeFileSync(join(out, "404.html"), html.replace("<head>", "<head>\n" + redirect));
writeFileSync(join(out, ".nojekyll"), "");
console.log("postbuild: 404.html and .nojekyll written to dist-demo");
