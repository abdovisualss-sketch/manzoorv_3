
const { chromium } = require("playwright");
const fs = require("fs");
const path = require("path");

const BASE_URL = "https://manzoor.online";
const OUTPUT = path.join(__dirname, "screenshots");
const WIDTH = 1440;
const HEIGHT = 1000;

const routes = [
  ["home", "/"],
  ["login", "/login"],
  ["reader", "/read"],
  ["why", "/why"],
  ["myths", "/myths"],
  ["team", "/team"],
  ["issues", "/issues"],
  ["activities", "/activities"],
  ["download", "/download"],
  ["profile", "/profile"],
  ["settings", "/settings"],
  ["notifications", "/notifications"],
  ["subscribed", "/subscribed"],
  ["users", "/users"],
  ["stats", "/stats"],
  ["surveys", "/surveys"],
  ["glossary", "/glossary"],
];

async function main() {
  fs.mkdirSync(OUTPUT, { recursive: true });

  const browser = await chromium.launch({
    headless: false
  });

  const context = await browser.newContext({
    viewport: { width: WIDTH, height: HEIGHT },
    deviceScaleFactor: 2,
    locale: "ar-EG",
    colorScheme: "light"
  });

  const page = await context.newPage();

  const failures = [];

  console.log("\nMANZOOR CAPTURE STARTED\n");

  for (const [name, route] of routes) {
    const url = `${BASE_URL}/#${route}`;

    try {
      console.log(`Opening ${name}: ${url}`);

      await page.goto(url, {
        waitUntil: "domcontentloaded",
        timeout: 60000
      });

      // Allow Flutter to render and load its content.
      await page.waitForTimeout(5000);

      // Wait for fonts.
      await page.evaluate(async () => {
        await document.fonts.ready;
      });

      // Trigger lazy content loading.
      await page.evaluate(async () => {
        const delay = ms =>
          new Promise(resolve => setTimeout(resolve, ms));

        for (let i = 0; i < 20; i++) {
          window.scrollBy(0, window.innerHeight * 0.7);
          await delay(150);
        }

        window.scrollTo(0, 0);
        await delay(1000);
      });

      const filename = `${name}.png`;

      await page.screenshot({
        path: path.join(OUTPUT, filename),
        fullPage: true,
        animations: "disabled",
        type: "png"
      });

      console.log(`SUCCESS: ${filename}`);

    } catch (error) {
      console.log(`FAILED: ${name} - ${error.message}`);
      failures.push({ name, error: error.message });
    }
  }

  await browser.close();

  fs.writeFileSync(
    path.join(OUTPUT, "report.json"),
    JSON.stringify({ total: routes.length, failures }, null, 2)
  );

  console.log("\nCAPTURE FINISHED");
  console.log(`Successful: ${routes.length - failures.length}`);
  console.log(`Failed: ${failures.length}`);
  console.log(`Folder: ${OUTPUT}`);
}

main().catch(console.error);
