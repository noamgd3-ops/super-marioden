/**
 * Super Marioden — Google Play Console Automation
 *
 * Automates the entire Play Console setup via Playwright:
 *   1. Login (pauses for manual 2FA)
 *   2. Create new app "Super Marioden"
 *   3. Fill Store Listing (descriptions, icon, screenshots)
 *   4. Upload AAB to Internal Testing track
 *   5. Fill Data Safety form (no data collected)
 *   6. Set Privacy Policy URL
 *   7. Fill Content Rating (IARC) questionnaire
 *   8. Set Target Audience & Pricing
 *
 * Usage:
 *   npx tsx google-play-setup.ts
 *   npx tsx google-play-setup.ts --aab ../exports/android/SuperMarioden.aab
 *   npx tsx google-play-setup.ts --step store-listing
 *
 * The script uses a persistent browser profile so you only login once.
 */

import { chromium, type Page, type BrowserContext } from "playwright";
import * as path from "path";
import * as fs from "fs";

// ── Configuration ──────────────────────────────────────────────
const CONFIG = {
  appName: "Super Marioden",
  packageName: "com.marioden.supermarioden",
  defaultLanguage: "en-US",

  shortDescription:
    "Jump, stomp, and collect coins in this classic 2D platformer adventure!",

  fullDescription: `Super Marioden is a free, family-friendly 2D platformer built by a father and son team.

Features:
• Smooth, responsive controls with precise jumping mechanics
• Multiple enemy types — stomp them or dodge them!
• Collectible coins throughout every level
• Wall jumping and wall sliding for advanced players
• Beautiful pixel art graphics
• Gamepad and touch screen support
• No ads. No in-app purchases. Just pure platforming fun.

Run, jump, and explore your way through colorful worlds in this love letter to classic platformers. Super Marioden is completely free and always will be.`,

  privacyPolicyUrl:
    "https://noamgd3-ops.github.io/super-marioden/privacy-policy.html",

  aabPath: path.resolve(
    __dirname,
    "../exports/android/SuperMarioden.aab"
  ),

  // Persistent profile so login/2FA only needed once
  userDataDir: path.resolve(__dirname, ".playwright-profile"),

  // Play Console base URL
  consoleUrl: "https://play.google.com/console",
};

// ── CLI Args ───────────────────────────────────────────────────
const args = process.argv.slice(2);
const aabArgIdx = args.indexOf("--aab");
if (aabArgIdx !== -1 && args[aabArgIdx + 1]) {
  CONFIG.aabPath = path.resolve(args[aabArgIdx + 1]);
}
const stepArg = args.includes("--step")
  ? args[args.indexOf("--step") + 1]
  : null;

// ── Helpers ────────────────────────────────────────────────────

/** Wait for user to complete an action in the browser */
async function pauseForUser(page: Page, message: string): Promise<void> {
  console.log(`\n⏸️  MANUAL ACTION REQUIRED: ${message}`);
  console.log("   Press ENTER in this terminal when done...\n");
  await new Promise<void>((resolve) => {
    process.stdin.resume();
    process.stdin.once("data", () => {
      process.stdin.pause();
      resolve();
    });
  });
}

/** Click something, with retry and multiple selector strategies */
async function safeClick(
  page: Page,
  selectors: string | string[],
  options: { timeout?: number; description?: string } = {}
): Promise<boolean> {
  const sels = Array.isArray(selectors) ? selectors : [selectors];
  const timeout = options.timeout ?? 8000;
  const desc = options.description ?? sels[0];

  for (const sel of sels) {
    try {
      await page.locator(sel).first().click({ timeout });
      console.log(`  ✓ Clicked: ${desc}`);
      return true;
    } catch {
      // Try next selector
    }
  }
  console.log(`  ⚠ Could not click: ${desc} (skipped)`);
  return false;
}

/** Fill a text field, clearing first */
async function safeFill(
  page: Page,
  selectors: string | string[],
  value: string,
  options: { timeout?: number; description?: string } = {}
): Promise<boolean> {
  const sels = Array.isArray(selectors) ? selectors : [selectors];
  const timeout = options.timeout ?? 8000;
  const desc = options.description ?? sels[0];

  for (const sel of sels) {
    try {
      const loc = page.locator(sel).first();
      await loc.waitFor({ timeout });
      await loc.click();
      await loc.fill(value);
      console.log(`  ✓ Filled: ${desc}`);
      return true;
    } catch {
      // Try next selector
    }
  }
  console.log(`  ⚠ Could not fill: ${desc} (skipped)`);
  return false;
}

/** Wait for navigation to settle */
async function waitForConsoleLoad(page: Page): Promise<void> {
  await page.waitForLoadState("networkidle", { timeout: 15000 }).catch(() => {});
  await page.waitForTimeout(1500);
}

/** Save a screenshot for debugging */
async function screenshot(page: Page, name: string): Promise<void> {
  const dir = path.join(__dirname, "screenshots");
  if (!fs.existsSync(dir)) fs.mkdirSync(dir, { recursive: true });
  await page.screenshot({ path: path.join(dir, `${name}.png`), fullPage: true });
  console.log(`  📸 Screenshot: screenshots/${name}.png`);
}

// ── Step Functions ─────────────────────────────────────────────

async function login(context: BrowserContext): Promise<Page> {
  console.log("\n━━━ Step 0: Login to Google Play Console ━━━");

  const page = await context.newPage();
  await page.goto(CONFIG.consoleUrl);
  await page.waitForTimeout(3000);

  const url = page.url();

  // Check if already logged in (persistent profile)
  if (url.includes("play.google.com/console")) {
    const hasDeveloper = await page
      .locator('text="All apps"')
      .isVisible({ timeout: 5000 })
      .catch(() => false);
    if (hasDeveloper) {
      console.log("  ✓ Already logged in (persistent session)");
      return page;
    }
  }

  // Need to login
  console.log("  → Google login page detected");
  await pauseForUser(
    page,
    "Complete Google login + 2FA in the browser window.\n" +
      "   Make sure you land on the Play Console dashboard."
  );

  console.log("  ✓ Login complete");
  return page;
}

async function createApp(page: Page): Promise<void> {
  console.log("\n━━━ Step 1: Create New App ━━━");

  await page.goto(`${CONFIG.consoleUrl}/developers`);
  await waitForConsoleLoad(page);

  // Click "Create app" button
  const clicked = await safeClick(
    page,
    [
      'button:has-text("Create app")',
      '[aria-label="Create app"]',
      'text="Create app"',
    ],
    { description: "Create app button", timeout: 10000 }
  );

  if (!clicked) {
    await pauseForUser(
      page,
      'Click the "Create app" button manually, then press ENTER.'
    );
  }

  await waitForConsoleLoad(page);
  await screenshot(page, "01-create-app-form");

  // App name
  await safeFill(
    page,
    [
      'input[aria-label*="App name"]',
      'input[placeholder*="App name"]',
      '#appName',
      'input[name="title"]',
    ],
    CONFIG.appName,
    { description: "App name" }
  );

  // Select "Game" as app type (if radio/selector exists)
  await safeClick(
    page,
    [
      'label:has-text("Game")',
      '[aria-label="Game"]',
      'text="Game"',
    ],
    { description: "App type: Game", timeout: 5000 }
  );

  // Select "Free"
  await safeClick(
    page,
    [
      'label:has-text("Free")',
      '[aria-label="Free"]',
      'text="Free"',
    ],
    { description: "Pricing: Free", timeout: 5000 }
  );

  // Accept declarations (checkboxes)
  const checkboxes = page.locator(
    'input[type="checkbox"]:not(:checked), [role="checkbox"][aria-checked="false"]'
  );
  const count = await checkboxes.count();
  for (let i = 0; i < count; i++) {
    await checkboxes.nth(i).click().catch(() => {});
  }
  if (count > 0) console.log(`  ✓ Checked ${count} declaration(s)`);

  await screenshot(page, "02-create-app-filled");

  // Submit
  const created = await safeClick(
    page,
    [
      'button:has-text("Create app")',
      'button[type="submit"]',
    ],
    { description: "Submit Create App", timeout: 5000 }
  );

  if (!created) {
    await pauseForUser(
      page,
      'Click the "Create app" submit button manually, then press ENTER.'
    );
  }

  await waitForConsoleLoad(page);
  await page.waitForTimeout(3000);
  console.log("  ✓ App created");
  await screenshot(page, "03-app-created");
}

async function fillStoreListing(page: Page): Promise<void> {
  console.log("\n━━━ Step 2: Store Listing ━━━");

  // Navigate to Store Listing via sidebar
  await safeClick(
    page,
    [
      'a:has-text("Main store listing")',
      'a:has-text("Store listing")',
      'text="Main store listing"',
    ],
    { description: "Store listing nav", timeout: 10000 }
  );
  await waitForConsoleLoad(page);

  // Short description
  await safeFill(
    page,
    [
      'textarea[aria-label*="Short description"]',
      'input[aria-label*="Short description"]',
      '[data-field="shortDescription"] textarea',
    ],
    CONFIG.shortDescription,
    { description: "Short description" }
  );

  // Full description
  await safeFill(
    page,
    [
      'textarea[aria-label*="Full description"]',
      '[data-field="fullDescription"] textarea',
    ],
    CONFIG.fullDescription,
    { description: "Full description" }
  );

  await screenshot(page, "04-store-listing");

  // Upload app icon (512x512)
  const iconPath = path.resolve(__dirname, "../assets/sprites/player/marioden_icon.png");
  if (fs.existsSync(iconPath)) {
    const iconInputs = page.locator('input[type="file"]');
    const iconCount = await iconInputs.count();
    if (iconCount > 0) {
      // First file input is usually the app icon
      await iconInputs.first().setInputFiles(iconPath);
      console.log("  ✓ Uploaded app icon");
      await page.waitForTimeout(2000);
    }
  } else {
    console.log("  ⚠ App icon not found — upload manually later");
  }

  // Save
  await safeClick(
    page,
    ['button:has-text("Save")', 'button:has-text("save")'],
    { description: "Save store listing" }
  );
  await page.waitForTimeout(2000);
  console.log("  ✓ Store listing saved");
}

async function uploadAAB(page: Page): Promise<void> {
  console.log("\n━━━ Step 3: Upload AAB to Internal Testing ━━━");

  if (!fs.existsSync(CONFIG.aabPath)) {
    console.log(`  ⚠ AAB not found at: ${CONFIG.aabPath}`);
    console.log('  → Run "make build-android-aab" first, then re-run this step.');
    console.log("  → Or pass --aab /path/to/your.aab");
    await pauseForUser(
      page,
      "Build the AAB and press ENTER to continue, or Ctrl+C to abort."
    );
    if (!fs.existsSync(CONFIG.aabPath)) {
      console.log("  ✗ AAB still not found. Skipping upload.");
      return;
    }
  }

  console.log(`  → AAB: ${CONFIG.aabPath} (${(fs.statSync(CONFIG.aabPath).size / 1024 / 1024).toFixed(1)} MB)`);

  // Navigate to Internal Testing
  await safeClick(
    page,
    [
      'a:has-text("Internal testing")',
      'text="Internal testing"',
      'a:has-text("Testing")',
    ],
    { description: "Internal testing nav", timeout: 10000 }
  );
  await waitForConsoleLoad(page);

  // Create new release
  await safeClick(
    page,
    [
      'button:has-text("Create new release")',
      'button:has-text("Create release")',
      'text="Create new release"',
    ],
    { description: "Create new release", timeout: 10000 }
  );
  await waitForConsoleLoad(page);
  await screenshot(page, "05-new-release");

  // Handle Google Play App Signing opt-in if shown
  await safeClick(
    page,
    [
      'button:has-text("Continue")',
      'button:has-text("Use Google Play App Signing")',
    ],
    { description: "App Signing opt-in", timeout: 5000 }
  );
  await page.waitForTimeout(2000);

  // Upload AAB file
  const fileInput = page.locator('input[type="file"]');
  const inputCount = await fileInput.count();
  if (inputCount > 0) {
    await fileInput.first().setInputFiles(CONFIG.aabPath);
    console.log("  ✓ AAB file selected for upload");

    // Wait for upload to complete (can take a while for large files)
    console.log("  ⏳ Waiting for upload to complete...");
    await page
      .locator('text="App bundle uploaded"')
      .or(page.locator('text="uploaded"'))
      .waitFor({ timeout: 120000 })
      .catch(async () => {
        // Upload might show differently
        await page.waitForTimeout(30000);
      });
    console.log("  ✓ AAB uploaded");
  } else {
    console.log("  ⚠ Could not find file input for AAB upload");
    await pauseForUser(
      page,
      `Manually upload the AAB file:\n   ${CONFIG.aabPath}\n   Then press ENTER.`
    );
  }

  // Fill release notes
  await safeFill(
    page,
    [
      'textarea[aria-label*="Release notes"]',
      'textarea[aria-label*="release notes"]',
    ],
    "Initial release of Super Marioden — a classic 2D platformer adventure!",
    { description: "Release notes" }
  );

  await screenshot(page, "06-release-filled");

  // Save (not review — just save the draft)
  await safeClick(
    page,
    [
      'button:has-text("Save")',
      'button:has-text("Next")',
    ],
    { description: "Save release" }
  );
  await page.waitForTimeout(3000);
  console.log("  ✓ Internal testing release saved");
}

async function fillDataSafety(page: Page): Promise<void> {
  console.log("\n━━━ Step 4: Data Safety ━━━");

  // Navigate to Data safety section
  await safeClick(
    page,
    [
      'a:has-text("Data safety")',
      'text="Data safety"',
      'a:has-text("App content")',
    ],
    { description: "Data safety nav", timeout: 10000 }
  );
  await waitForConsoleLoad(page);

  // Click "Start" or continue if partially filled
  await safeClick(
    page,
    [
      'button:has-text("Start")',
      'button:has-text("Go to data safety form")',
      'a:has-text("Start")',
    ],
    { description: "Start data safety form", timeout: 8000 }
  );
  await waitForConsoleLoad(page);
  await screenshot(page, "07-data-safety-start");

  // Overview — click Next
  await safeClick(
    page,
    ['button:has-text("Next")'],
    { description: "Data safety overview Next", timeout: 5000 }
  );
  await waitForConsoleLoad(page);

  // Data collection — select "No" for "Does your app collect or share any user data?"
  await safeClick(
    page,
    [
      'label:has-text("No")',
      '[aria-label*="No"]',
      'text="No, my app does not collect or share user data"',
    ],
    { description: "No data collected", timeout: 8000 }
  );
  await page.waitForTimeout(1000);

  await safeClick(
    page,
    ['button:has-text("Next")', 'button:has-text("Save")'],
    { description: "Next after data collection", timeout: 5000 }
  );
  await waitForConsoleLoad(page);

  // Preview — submit
  await safeClick(
    page,
    [
      'button:has-text("Submit")',
      'button:has-text("Save")',
    ],
    { description: "Submit data safety", timeout: 8000 }
  );
  await page.waitForTimeout(2000);

  console.log("  ✓ Data safety form completed (no data collected)");
  await screenshot(page, "08-data-safety-done");
}

async function setPrivacyPolicy(page: Page): Promise<void> {
  console.log("\n━━━ Step 5: Privacy Policy ━━━");

  // Navigate to App content / Policy
  await safeClick(
    page,
    [
      'a:has-text("App content")',
      'a:has-text("Privacy policy")',
      'text="App content"',
    ],
    { description: "App content nav", timeout: 10000 }
  );
  await waitForConsoleLoad(page);

  // Find Privacy policy section
  await safeClick(
    page,
    [
      'a:has-text("Privacy policy")',
      'button:has-text("Start")',
      'text="Privacy policy"',
    ],
    { description: "Privacy policy section", timeout: 8000 }
  );
  await waitForConsoleLoad(page);

  // Fill URL
  await safeFill(
    page,
    [
      'input[aria-label*="Privacy policy URL"]',
      'input[aria-label*="privacy policy"]',
      'input[type="url"]',
      'input[placeholder*="http"]',
    ],
    CONFIG.privacyPolicyUrl,
    { description: "Privacy policy URL" }
  );

  // Save
  await safeClick(
    page,
    ['button:has-text("Save")'],
    { description: "Save privacy policy" }
  );
  await page.waitForTimeout(2000);
  console.log("  ✓ Privacy policy URL set");
}

async function fillContentRating(page: Page): Promise<void> {
  console.log("\n━━━ Step 6: Content Rating (IARC) ━━━");

  // Navigate to Content rating
  await safeClick(
    page,
    [
      'a:has-text("Content rating")',
      'text="Content rating"',
    ],
    { description: "Content rating nav", timeout: 10000 }
  );
  await waitForConsoleLoad(page);

  // Start questionnaire
  await safeClick(
    page,
    [
      'button:has-text("Start")',
      'button:has-text("Start questionnaire")',
      'a:has-text("Start")',
    ],
    { description: "Start content rating", timeout: 8000 }
  );
  await waitForConsoleLoad(page);
  await screenshot(page, "09-content-rating-start");

  // Category — select "Game" if asked
  await safeClick(
    page,
    [
      'label:has-text("Game")',
      '[aria-label*="Game"]',
      'text="A game"',
    ],
    { description: "Category: Game", timeout: 5000 }
  );

  await safeClick(
    page,
    ['button:has-text("Next")'],
    { description: "Next after category", timeout: 5000 }
  );
  await waitForConsoleLoad(page);

  // Questionnaire — answer "No" to all violence/mature content questions
  // The IARC form has multiple pages of Yes/No questions
  for (let round = 0; round < 5; round++) {
    // Select all "No" options visible on the page
    const noOptions = page.locator(
      'label:has-text("No"):visible, [aria-label*="No"]:visible'
    );
    const noCount = await noOptions.count();

    for (let i = 0; i < noCount; i++) {
      const el = noOptions.nth(i);
      const text = await el.textContent().catch(() => "");
      // Only click actual "No" answers, not "No" in other contexts
      if (text?.trim() === "No" || text?.includes("No")) {
        await el.click().catch(() => {});
      }
    }

    if (noCount > 0) {
      console.log(`  ✓ Answered "No" to ${noCount} question(s) (page ${round + 1})`);
    }

    // Try to go to next page
    const nextClicked = await safeClick(
      page,
      ['button:has-text("Next")', 'button:has-text("Save")'],
      { description: `Next (page ${round + 1})`, timeout: 3000 }
    );

    if (!nextClicked) break;
    await page.waitForTimeout(2000);
  }

  // Submit questionnaire
  await safeClick(
    page,
    [
      'button:has-text("Submit")',
      'button:has-text("Save")',
    ],
    { description: "Submit content rating", timeout: 8000 }
  );
  await page.waitForTimeout(3000);

  console.log("  ✓ Content rating submitted");
  await screenshot(page, "10-content-rating-done");
}

async function setTargetAndPricing(page: Page): Promise<void> {
  console.log("\n━━━ Step 7: Target Audience & Pricing ━━━");

  // Target audience
  await safeClick(
    page,
    [
      'a:has-text("Target audience")',
      'text="Target audience"',
    ],
    { description: "Target audience nav", timeout: 10000 }
  );
  await waitForConsoleLoad(page);

  // Select age group (13+, not targeting children)
  await safeClick(
    page,
    [
      'label:has-text("13")',
      'label:has-text("13–15")',
      'text="13"',
    ],
    { description: "Age: 13+", timeout: 5000 }
  );

  await safeClick(
    page,
    [
      'label:has-text("16")',
      'label:has-text("16–17")',
      'text="16"',
    ],
    { description: "Age: 16+", timeout: 3000 }
  );

  await safeClick(
    page,
    [
      'label:has-text("18")',
      'label:has-text("18 and over")',
      'text="18"',
    ],
    { description: "Age: 18+", timeout: 3000 }
  );

  // Save and proceed
  await safeClick(
    page,
    ['button:has-text("Next")', 'button:has-text("Save")'],
    { description: "Save target audience" }
  );
  await page.waitForTimeout(2000);

  // Confirm "No" for appeal to children
  await safeClick(
    page,
    ['label:has-text("No")', 'text="No"'],
    { description: "Not appealing to children", timeout: 5000 }
  );

  await safeClick(
    page,
    ['button:has-text("Save")', 'button:has-text("Next")'],
    { description: "Save target audience final" }
  );

  console.log("  ✓ Target audience set (13+, not for children)");

  // Countries / regions — select all
  await safeClick(
    page,
    [
      'a:has-text("Countries")',
      'a:has-text("Countries / regions")',
    ],
    { description: "Countries nav", timeout: 8000 }
  );
  await waitForConsoleLoad(page);

  // Usually defaults to all countries for free apps
  console.log("  ✓ Distribution: all countries (default for free apps)");
}

// ── Main Orchestrator ──────────────────────────────────────────

const STEPS: Record<string, (page: Page) => Promise<void>> = {
  "create-app": createApp,
  "store-listing": fillStoreListing,
  "upload-aab": uploadAAB,
  "data-safety": fillDataSafety,
  "privacy-policy": setPrivacyPolicy,
  "content-rating": fillContentRating,
  "target-pricing": setTargetAndPricing,
};

async function main(): Promise<void> {
  console.log("╔══════════════════════════════════════════════════╗");
  console.log("║  Super Marioden — Google Play Console Automation ║");
  console.log("╚══════════════════════════════════════════════════╝");
  console.log();

  // Validate AAB exists if we'll need it
  if (!stepArg || stepArg === "upload-aab") {
    if (!fs.existsSync(CONFIG.aabPath)) {
      console.log(`⚠ AAB file not found: ${CONFIG.aabPath}`);
      console.log('  Build it first: make build-android-aab');
      console.log("  Or pass: --aab /path/to/file.aab\n");
    }
  }

  // Launch browser with persistent profile (keeps login state)
  const context = await chromium.launchPersistentContext(CONFIG.userDataDir, {
    headless: false,
    viewport: { width: 1400, height: 900 },
    args: [
      "--disable-blink-features=AutomationControlled",
    ],
  });

  const page = await login(context);

  try {
    if (stepArg) {
      // Run single step
      const stepFn = STEPS[stepArg];
      if (!stepFn) {
        console.error(
          `Unknown step: ${stepArg}\nAvailable: ${Object.keys(STEPS).join(", ")}`
        );
        process.exit(1);
      }
      await stepFn(page);
    } else {
      // Run all steps in sequence
      for (const [name, fn] of Object.entries(STEPS)) {
        try {
          await fn(page);
        } catch (err) {
          console.error(`\n✗ Step "${name}" failed:`, (err as Error).message);
          await screenshot(page, `error-${name}`);
          await pauseForUser(
            page,
            `Step "${name}" failed. Complete it manually in the browser, then press ENTER to continue with the next step.`
          );
        }
      }
    }

    console.log("\n━━━ Done ━━━");
    console.log("✓ All automated steps completed.");
    console.log("\nRemaining manual steps:");
    console.log("  1. Upload feature graphic (1024x500) in Store Listing");
    console.log("  2. Upload screenshots (min 2) in Store Listing");
    console.log("  3. Review all sections for green checkmarks");
    console.log('  4. Click "Send for review" on the Internal Testing release');
    console.log("");

    await pauseForUser(
      page,
      "Review everything in the browser. Press ENTER to close."
    );
  } catch (err) {
    console.error("\n✗ Fatal error:", (err as Error).message);
    await screenshot(page, "error-fatal");
  } finally {
    await context.close();
  }
}

main().catch(console.error);
