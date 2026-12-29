export interface Env {
  GITHUB_TOKEN?: string;
  GITHUB_REPO: string;
  CRASH_LABEL: string;
}

interface CrashReport {
  app: string;
  version?: string;
  kind?: string;
  device?: string;
  android?: string;
  abi?: string;
  message: string;
  trace?: string;
  log_tail?: string;
}

const MAX_BODY_BYTES = 32 * 1024;
const MAX_FIELD_LEN = 12_000;

function scrubText(input: string): string {
  return input
    // Redact user paths & filenames inside shared storage / home folders
    .replace(/\/storage\/emulated\/\d+\/[^\s"':)]+/g, "/storage/emulated/0/<redacted>")
    .replace(/\/sdcard\/[^\s"':)]+/g, "/sdcard/<redacted>")
    .replace(/\/data\/user\/\d+\/[^\s"':)]+/g, "/data/user/0/<redacted>")
    // Redact obvious emails or tokens
    .replace(/[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}/g, "<email>")
    .replace(/\b(ghp|github_pat)_[A-Za-z0-9_]{16,}\b/g, "<token>");
}

function clamp(v: unknown, max = MAX_FIELD_LEN): string {
  if (typeof v !== "string") return "";
  return scrubText(v.slice(0, max)).trim();
}

async function sha256Short(text: string): Promise<string> {
  const buf = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
  return Array.from(new Uint8Array(buf))
    .slice(0, 6)
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

function ghHeaders(token: string): HeadersInit {
  return {
    Authorization: `Bearer ${token}`,
    Accept: "application/vnd.github+json",
    "Content-Type": "application/json",
    "User-Agent": "artcraft-crash-relay/1.0",
    "X-GitHub-Api-Version": "2022-11-28",
  };
}

function jsonResponse(body: Record<string, unknown>, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json",
      "Access-Control-Allow-Origin": "*",
    },
  });
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const url = new URL(request.url);

    if (request.method === "OPTIONS") {
      return new Response(null, {
        status: 204,
        headers: {
          "Access-Control-Allow-Origin": "*",
          "Access-Control-Allow-Methods": "POST, GET, OPTIONS",
          "Access-Control-Allow-Headers": "Content-Type",
        },
      });
    }

    if (request.method === "GET" && (url.pathname === "/" || url.pathname === "/health")) {
      return jsonResponse({
        ok: true,
        repo: env.GITHUB_REPO,
        tokenConfigured: Boolean(env.GITHUB_TOKEN),
      });
    }

    if (request.method !== "POST" || url.pathname !== "/report") {
      return jsonResponse({ error: "Not found" }, 404);
    }

    if (!env.GITHUB_TOKEN) {
      return jsonResponse({ error: "Server GITHUB_TOKEN secret not configured" }, 503);
    }

    const contentLength = Number(request.headers.get("content-length") || "0");
    if (contentLength > MAX_BODY_BYTES) {
      return jsonResponse({ error: "Payload too large" }, 413);
    }

    const rawBody = await request.text();
    if (rawBody.length > MAX_BODY_BYTES) {
      return jsonResponse({ error: "Payload too large" }, 413);
    }

    let parsed: CrashReport;
    try {
      parsed = JSON.parse(rawBody) as CrashReport;
    } catch {
      return jsonResponse({ error: "Invalid JSON" }, 400);
    }

    const app = clamp(parsed.app, 80).replace(/[^A-Za-z0-9._-]/g, "");
    const message = clamp(parsed.message, 2000);
    if (!app || !message) {
      return jsonResponse({ error: "Missing required fields: app, message" }, 400);
    }

    const version = clamp(parsed.version, 64) || "unknown";
    const kind = clamp(parsed.kind, 32) || "crash";
    const device = clamp(parsed.device, 100) || "unknown";
    const android = clamp(parsed.android, 32) || "unknown";
    const abi = clamp(parsed.abi, 32) || "arm64-v8a";
    const trace = clamp(parsed.trace, 10_000);
    const logTail = clamp(parsed.log_tail, 6_000);

    const firstLine = message.split("\n")[0].slice(0, 120);
    const fingerprint = await sha256Short(`${app}|${kind}|${firstLine}`);
    const marker = `<!-- crash-id:${fingerprint} -->`;

    // Deduplicate against open crash-report issues
    const listUrl = `https://api.github.com/repos/${env.GITHUB_REPO}/issues?state=open&labels=${encodeURIComponent(env.CRASH_LABEL)}&per_page=50`;
    const listRes = await fetch(listUrl, { headers: ghHeaders(env.GITHUB_TOKEN) });
    if (listRes.ok) {
      const issues = (await listRes.json()) as Array<{ number: number; body?: string }>;
      const match = issues.find((iss) => (iss.body || "").includes(marker));
      if (match) {
        const commentBody = [
          `New occurrence (${new Date().toISOString()})`,
          `- **Version:** \`${version}\``,
          `- **Device:** \`${device}\` (Android \`${android}\`, \`${abi}\`)`,
          `- **Kind:** \`${kind}\``,
        ].join("\n");
        const cRes = await fetch(
          `https://api.github.com/repos/${env.GITHUB_REPO}/issues/${match.number}/comments`,
          {
            method: "POST",
            headers: ghHeaders(env.GITHUB_TOKEN),
            body: JSON.stringify({ body: commentBody }),
          }
        );
        return jsonResponse({
          ok: cRes.ok,
          deduplicated: true,
          issue: match.number,
          fingerprint,
        }, cRes.ok ? 200 : 502);
      }
    }

    const title = `[crash] ${app} (${version}): ${firstLine.slice(0, 80)}`;
    const sections = [
      marker,
      `Automated crash report from **${app}** \`${version}\``,
      "",
      `- **Kind:** \`${kind}\``,
      `- **Device:** \`${device}\``,
      `- **Android / OS:** \`${android}\` (\`${abi}\`)`,
      `- **Timestamp:** \`${new Date().toISOString()}\``,
      `- **Fingerprint:** \`${fingerprint}\``,
      "",
      "### Error",
      "```text",
      message,
      "```",
    ];
    if (trace) {
      sections.push("", "### Stack / Backtrace", "```text", trace, "```");
    }
    if (logTail) {
      sections.push("", "### Recent Log", "```text", logTail, "```");
    }

    const createRes = await fetch(`https://api.github.com/repos/${env.GITHUB_REPO}/issues`, {
      method: "POST",
      headers: ghHeaders(env.GITHUB_TOKEN),
      body: JSON.stringify({
        title,
        body: sections.join("\n"),
        labels: [env.CRASH_LABEL],
      }),
    });

    if (!createRes.ok) {
      const errText = await createRes.text();
      return jsonResponse({ error: "GitHub API failed", status: createRes.status, detail: errText.slice(0, 300) }, 502);
    }

    const created = (await createRes.json()) as { number: number; html_url: string };
    return jsonResponse({
      ok: true,
      deduplicated: false,
      issue: created.number,
      url: created.html_url,
      fingerprint,
    }, 201);
  },
};
