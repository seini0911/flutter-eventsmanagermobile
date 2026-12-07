// Generates platform token files from design/tokens.json (no dependencies).
//   web/src/app/tokens.css              Tailwind v4 @theme (light) + dark overrides
//   mobile/lib/design/tokens.g.dart     Flutter constants
// CI runs this and fails if the outputs are not committed.
import { readFileSync, writeFileSync, mkdirSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const t = JSON.parse(readFileSync(join(root, "design/tokens.json"), "utf8"));
const header = "GENERATED from design/tokens.json by design/generate.mjs. Do not edit.";
const write = (rel, text) => {
  const p = join(root, rel);
  mkdirSync(dirname(p), { recursive: true });
  writeFileSync(p, text.replace(/\r\n/g, "\n"));
  console.log("wrote", rel);
};
const camel = (s) => s.replace(/-([a-z0-9])/g, (_, c) => c.toUpperCase());
const cap = (s) => s[0].toUpperCase() + s.slice(1);

// ---- web ----
const [x1, y1, x2, y2] = t.motion.ease;
const css = [
  `/* ${header} */`,
  "@theme {",
  ...Object.entries(t.color.light).map(([k, v]) => `  --color-${k}: ${v};`),
  `  --radius-card: ${t.radius.card / 16}rem;`,
  `  --ease-josent: cubic-bezier(${x1}, ${y1}, ${x2}, ${y2});`,
  `  --duration-fast: ${t.motion.fast}ms;`,
  `  --duration-base: ${t.motion.base}ms;`,
  `  --duration-slow: ${t.motion.slow}ms;`,
  "}",
  "",
  "/* Dark palette, opt-in per page with data-theme=\"dark\" until every web page is reviewed in dark. */",
  '[data-theme="dark"] {',
  ...Object.entries(t.color.dark).map(([k, v]) => `  --color-${k}: ${v};`),
  "}",
  "",
].join("\n");
write("web/src/app/tokens.css", css);

// ---- flutter ----
const hex = (v) => `Color(0xFF${v.slice(1).toUpperCase()})`;
const palette = (name, colors) => [
  `  static const ${name} = JosentPalette(`,
  ...Object.entries(colors).map(([k, v]) => `    ${camel(k)}: ${hex(v)},`),
  "  );",
];
const keys = Object.keys(t.color.light);
const dart = [
  `// ${header}`,
  "// ignore_for_file: public_member_api_docs",
  "import 'package:flutter/animation.dart';",
  "",
  "/// Colours for one brightness.",
  "class JosentPalette {",
  "  const JosentPalette({",
  ...keys.map((k) => `    required this.${camel(k)},`),
  "  });",
  ...keys.map((k) => `  final Color ${camel(k)};`),
  "}",
  "",
  "abstract final class JosentTokens {",
  ...palette("light", t.color.light),
  ...palette("dark", t.color.dark),
  "",
  `  static const fontDisplay = '${t.font.display}';`,
  `  static const fontBody = '${t.font.body}';`,
  "",
  ...Object.entries(t.radius).map(([k, v]) => `  static const double radius${cap(camel(k))} = ${v};`),
  ...Object.entries(t.space).map(([k, v]) => `  static const double space${cap(camel(k))} = ${v};`),
  "",
  `  static const durationFast = Duration(milliseconds: ${t.motion.fast});`,
  `  static const durationBase = Duration(milliseconds: ${t.motion.base});`,
  `  static const durationSlow = Duration(milliseconds: ${t.motion.slow});`,
  `  static const ease = Cubic(${t.motion.ease.join(", ")});`,
  `  static const double riseDistance = ${t.motion["rise-distance"]};`,
  "}",
  "",
].join("\n");
write("mobile/lib/design/tokens.g.dart", dart);
