// Draws the HUD icons in assets/images as white 256 px PNGs, ready to tint with ImageColor3.
// Needs Playwright: node scripts/assets/make_icons.mjs
import { createRequire } from "node:module";
import { join } from "node:path";
import { fileURLToPath } from "node:url";

const { chromium } = createRequire(join(process.cwd(), "node_modules/"))("playwright");
const out = fileURLToPath(new URL("../../assets/images/", import.meta.url));

// Drawn on a 64-unit square. "cut" shapes are punched out, so the background shows through.
const icons = {
	Cash: `<rect x="4" y="15" width="56" height="34" rx="6"/><g class="cut"><circle cx="32" cy="32" r="10"/>
		<circle cx="13" cy="32" r="3"/><circle cx="51" cy="32" r="3"/></g>`,
	Backpack: `<path d="M22 14a10 10 0 0 1 20 0h-6a4 4 0 0 0-8 0z"/>
		<path d="M12 30a16 16 0 0 1 16-16h8a16 16 0 0 1 16 16v24a6 6 0 0 1-6 6H18a6 6 0 0 1-6-6z"/>
		<path d="M4 36h6v18a6 6 0 0 1-6-6zM54 36h6v12a6 6 0 0 1-6 6z"/>
		<g class="cut"><rect x="19" y="37" width="26" height="4"/><rect x="30" y="37" width="4" height="11"/></g>`,
	Power: `<path d="M38 3 11 37h17l-5 24 29-36H34z"/>`,
	Air: `<g class="line"><path d="M5 23h33a8 8 0 1 0-8-8"/><path d="M5 34h46a8 8 0 1 1-8 8"/><path d="M5 45h22a7 7 0 1 1-7 7"/></g>`,
	Water: `<path d="M32 3C22 18 12 28 12 41a20 20 0 0 0 40 0C52 28 42 18 32 3z"/>
		<path class="cutline" d="M21 42a11 11 0 0 0 10 11"/>`,
	Food: `<path d="M5 33C5 17 17 6 32 6s27 11 27 27c0 3-2 5-5 5H10c-3 0-5-2-5-5z"/>
		<path d="M23 42h18l3 13a4 4 0 0 1-4 5H24a4 4 0 0 1-4-5z"/>
		<g class="cut"><circle cx="22" cy="22" r="5"/><circle cx="41" cy="18" r="4"/><circle cx="46" cy="30" r="3"/></g>`,
	Warning: `<path d="M27 7a6 6 0 0 1 10 0l24 42a6 6 0 0 1-5 9H8a6 6 0 0 1-5-9z"/>
		<g class="cut"><rect x="29" y="21" width="6" height="19" rx="3"/><circle cx="32" cy="48" r="3.6"/></g>`,
	Integrity: `<path d="M32 3 56 12v18c0 15-10 25-24 31C18 55 8 45 8 30V12z"/>
		<path class="cutline" d="m21 32 8 8 15-17"/>`,
	Heat: `<path d="M24 11a8 8 0 0 1 16 0v26a14 14 0 1 1-16 0z"/>
		<g class="cut"><rect x="30" y="18" width="4" height="26"/><circle cx="32" cy="48" r="6"/></g>`,
	Build: `<g transform="rotate(-45 32 32)"><path d="M14 6h28l8 9v5H14z"/><rect x="26" y="18" width="11" height="42" rx="4"/></g>`,
	Dig: `<g transform="rotate(45 32 32)"><rect x="22" y="1" width="20" height="6" rx="3"/><rect x="29" y="4" width="6" height="34"/>
		<path d="M20 35h24v12c0 8-6 12-12 16-6-4-12-8-12-16z"/></g>`,
	Locked: `<path d="M16 28v-8a16 16 0 0 1 32 0v8h-7v-8a9 9 0 0 0-18 0v8z"/><rect x="10" y="27" width="44" height="33" rx="6"/>
		<g class="cut"><circle cx="32" cy="41" r="5"/><rect x="30" y="42" width="4" height="10"/></g>`,
};

const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: 256, height: 256 } });
for (const [name, shapes] of Object.entries(icons)) {
	// A mask turns the cut shapes into real holes. Black hides, white shows.
	await page.setContent(`<style>body{margin:0}svg{display:block}
		.cut *{fill:#000}.line path,.cutline{fill:none;stroke-width:6;stroke-linecap:round}
		.line path{stroke:#fff}.cutline{stroke:#000}</style>
		<svg width="256" height="256" viewBox="-2 -2 68 68"><mask id="m" maskUnits="userSpaceOnUse" x="-2" y="-2" width="68" height="68">
		<g fill="#fff">${shapes}</g></mask><rect x="-2" y="-2" width="68" height="68" fill="#fff" mask="url(#m)"/></svg>`);
	await page.screenshot({ path: join(out, `${name}.png`), omitBackground: true });
}
await browser.close();
console.log(`${Object.keys(icons).length} icons`);
