#!/usr/bin/env node
// Checks SwiftUI code in ios/App for gesture combinations that drop taps.
// `LongPressGesture.exclusively(before: TapGesture())` gives the long press
// precedence, and the long press only fails on touch-up, after the tap has
// ended, so quick taps never reach the second gesture. Use a Button for tap
// plus `.simultaneousGesture(LongPressGesture(...))` for long press instead.
// Run locally or in CI: `node scripts/check-swift-patterns.mjs`.

import { readdirSync, readFileSync } from "node:fs";
import { dirname, join, relative, resolve, sep } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const appDir = join(root, "ios", "App");
const skipDirs = new Set([".git", "build", "node_modules"]);

function collectSwift(dir, files) {
  for (const entry of readdirSync(dir, { withFileTypes: true })) {
    if (entry.isDirectory()) {
      if (skipDirs.has(entry.name)) continue;
      if (entry.name.endsWith(".xcodeproj")) continue;
      collectSwift(join(dir, entry.name), files);
    } else if (entry.isFile() && entry.name.endsWith(".swift")) {
      files.push(join(dir, entry.name));
    }
  }
  return files;
}

// Blank out full-line comments (including /// doc comments) while preserving
// line numbers, so prose mentioning the banned pattern is not flagged.
function stripCommentLines(source) {
  return source
    .split(/\r?\n/)
    .map((line) => (/^\s*\/\//.test(line) ? "" : line))
    .join("\n");
}

const banned = /\.exclusively\s*\(\s*before\s*:\s*TapGesture\s*\(/g;
const files = collectSwift(appDir, []);
const failures = [];

for (const file of files) {
  const source = stripCommentLines(readFileSync(file, "utf8"));
  for (const match of source.matchAll(banned)) {
    const line = source.slice(0, match.index).split("\n").length;
    failures.push(
      `${relative(root, file).split(sep).join("/")}:${line}: ` +
        "`exclusively(before: TapGesture())` drops quick taps; use a Button " +
        "for tap and `.simultaneousGesture(LongPressGesture(...))` for long press"
    );
  }
}

if (failures.length > 0) {
  console.error(`Found ${failures.length} banned SwiftUI gesture pattern(s):`);
  for (const failure of failures) console.error(`  ${failure}`);
  process.exit(1);
}

console.log(`Checked ${files.length} Swift files: no banned SwiftUI gesture patterns.`);
