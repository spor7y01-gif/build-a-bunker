// Renders contact sheets of the finished models. Needs `npm install three playwright` anywhere Node can
// find them; these are not project dependencies because the game never uses them.
//   lune run scripts/assets/dump > models.json
//   node scripts/assets/preview.mjs models.json assets/previews
import { createRequire } from "node:module";
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";

const [, , dumpPath, outDir] = process.argv;
const require = createRequire(join(process.cwd(), "node_modules/"));
const { chromium } = require("playwright");
const threeDir = dirname(require.resolve("three"));
const scene = readFileSync(new URL("./scene.js", import.meta.url), "utf8");
const files = {
	"/three.module.js": readFileSync(join(threeDir, "three.module.js")),
	"/three.core.js": readFileSync(join(threeDir, "three.core.js")),
	"/scene.js": scene,
};
const page_html = `<!doctype html><script type="importmap">{"imports":{"three":"/three.module.js"}}</script>
<style>body{margin:0;background:#1b222b;color:#eef2f5;font:600 15px system-ui}
#g{display:grid;grid-template-columns:repeat(5,250px);gap:12px;padding:16px;width:1298px}
figure{margin:0;background:#28313c;border-radius:10px;overflow:hidden}img{display:block;width:250px;height:220px}
figcaption{padding:8px 12px 10px}</style><div id=g></div>`;

const models = JSON.parse(readFileSync(dumpPath, "utf8"));
mkdirSync(outDir, { recursive: true });
const browser = await chromium.launch({ args: ["--use-gl=swiftshader", "--enable-unsafe-swiftshader"] });
const page = await browser.newPage({ viewport: { width: 1330, height: 900 }, deviceScaleFactor: 1.5 });
page.on("pageerror", (e) => console.error(e));
await page.route("http://preview.local/**", (route) => {
	const path = new URL(route.request().url()).pathname;
	if (path === "/") return route.fulfill({ contentType: "text/html", body: page_html });
	if (!files[path]) return route.fulfill({ status: 404 });
	return route.fulfill({ contentType: "text/javascript", body: files[path] });
});
await page.goto("http://preview.local/");
const categories = Map.groupBy(models, (m) => m.category);
for (const [category, list] of categories) {
	await page.evaluate(async (list) => {
		const { renderStill } = await import("/scene.js");
		const grid = document.getElementById("g");
		grid.textContent = "";
		for (const model of list) {
			const figure = document.createElement("figure");
			const img = document.createElement("img");
			img.src = renderStill(model, 500, 440);
			const caption = document.createElement("figcaption");
			caption.textContent = model.id;
			figure.append(img, caption);
			grid.append(figure);
			await img.decode();
		}
	}, list);
	const name = category.toLowerCase().replaceAll(" ", "-");
	writeFileSync(join(outDir, `${name}.png`), await page.locator("#g").screenshot());
	console.log(name, list.length);
}
await browser.close();
