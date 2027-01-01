// Checks the direction of the dependencies between the packages.
import { readdirSync, readFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const src = resolve(dirname(fileURLToPath(import.meta.url)), "../../src");
// Package -> objects of the AI Bridge it may use besides its own
const allowed = {
  // The core knows neither MCP nor how a destination or an API key is stored
  zaib_agent_core: /^z(if_aib_(invoker|catalog|tx)|c[lx]_aib_(json|utf8))$/,
  // Uses nothing of ZAIB_AGENT_ONPREM, so it stays in ABAP Cloud
  zaib_agent_admin: /^z(if_aib_(catalog|agent_store|llm_factory|llm_transport|transport)|cl_aib_(agent_store|transport)|cx_aib_(llm|message|tool))$/,
  zaib_agent_onprem: /^(?!z.._aib_mcp)/,
};
let errors = 0;
for (const [name, pattern] of Object.entries(allowed)) {
  const files = readdirSync(join(src, name)).filter((file) => file.endsWith(".abap"));
  const own = new Set(files.map((file) => file.split(".")[0]));
  for (const file of files) {
    readFileSync(join(src, name, file), "utf8").split("\n").forEach((line, index) => {
      if (/^\s*["*]/.test(line)) return;
      for (const [object] of line.toLowerCase().matchAll(/\bz(?:cl|if|cx)_aib_\w+/g)) {
        if (own.has(object) || pattern.test(object)) continue;
        console.error(`${name}/${file}:${index + 1} must not use ${object}`);
        errors++;
      }
    });
  }
}
console.log(`layers: ${errors} issue(s) found`);
process.exit(errors ? 1 : 0);
