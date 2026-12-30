export interface Env {
  ARTCRAFT_CRASHES: KVNamespace;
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

interface StoredCrash {
  fingerprint: string;
  app: string;
  version: string;
  kind: string;
  device: string;
  android: string;
  abi: string;
  message: string;
  trace: string;
  log_tail: string;
  count: number;
  first_seen: string;
  last_seen: string;
  github_issue?: number;
}

const MAX_BODY_BYTES = 32 * 1024;
const MAX_FIELD_LEN = 12_000;
const KEY_PREFIX = "crash:";
const TTL_SECONDS = 60 * 60 * 24 * 30; // 30 days

function scrubText(input: string): string {
  return input
    .replace(/\/storage\/emulated\/\d+\/[^\s"':)]+/g, "/storage/emulated/0/<redacted>")
    .replace(/\/sdcard\/[^\s"':)]+/g, "/sdcard/<redacted>")
    .replace(/\/data\/user\/\d+\/[^\s"':)]+/g, "/data/user/0/<redacted>")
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

function jsonResponse(body: Record<string, unknown>, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json",
      "Access-Control-Allow-Origin": "*",
    },
  });
}

function ghHeaders(token: string): HeadersInit {
  return {
    Authorization: `Bearer ${token}`,
    Accept: "application/vnd.github+json",
    "Content-Type": "application/json",
    "User-Agent": "artcraft-crash-relay/2.0",
    "X-GitHub-Api-Version": "2022-11-28",
  };
}

async function maybeSyncToGitHub(env: Env, report: StoredCrash): Promise<number | undefined> {
  if (!env.GITHUB_TOKEN) return undefined;
  const marker = `<!-- crash-id:${report.fingerprint} -->`;
  const listUrl = `https://api.github.com/repos/${env.GITHUB_REPO}/issues?state=open&labels=${encodeURIComponent(env.CRASH_LABEL)}&per_page=50`;
  const listRes = await fetch(listUrl, { headers: ghHeaders(env.GITHUB_TOKEN) });
  if (listRes.ok) {
    const issues = (await listRes.json()) as Array<{ number: number; body?: string }>;
    const match = issues.find((iss) => (iss.body || "").includes(marker));
    if (match) {
      await fetch(`https://api.github.com/repos/${env.GITHUB_REPO}/issues/${match.number}/comments`, {
        method: "POST",
        headers: ghHeaders(env.GITHUB_TOKEN),
        body: JSON.stringify({
          body: `Occurrence #${report.count} (${report.last_seen})\n- **Version:** \`${report.version}\`\n- **Device:** \`${report.device}\` (\`${report.android}\`, \`${report.abi}\`)`,
        }),
      });
      return match.number;
    }
  }
  const firstLine = report.message.split("\n")[0].slice(0, 80);
  const body = [
    marker,
    `Automated crash report from **${report.app}** \`${report.version}\``,
    "",
    `- **Kind:** \`${report.kind}\``,
    `- **Device:** \`${report.device}\` (\`${report.android}\`, \`${report.abi}\`)`,
    `- **Count:** ${report.count}`,
    `- **Fingerprint:** \`${report.fingerprint}\``,
    "",
    "### Error",
    "```text",
    report.message,
    "```",
    ...(report.trace ? ["", "### Stack / Backtrace", "```text", report.trace, "```"] : []),
    ...(report.log_tail ? ["", "### Recent Log", "```text", report.log_tail, "```"] : []),
  ].join("\n");
  const createRes = await fetch(`https://api.github.com/repos/${env.GITHUB_REPO}/issues`, {
    method: "POST",
    headers: ghHeaders(env.GITHUB_TOKEN),
    body: JSON.stringify({
      title: `[crash] ${report.app} (${report.version}): ${firstLine}`,
      body,
      labels: [env.CRASH_LABEL],
    }),
  });
  if (!createRes.ok) return undefined;
  const created = (await createRes.json()) as { number: number };
  return created.number;
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const url = new URL(request.url);

    if (request.method === "OPTIONS") {
      return new Response(null, {
        status: 204,
        headers: {
          "Access-Control-Allow-Origin": "*",
          "Access-Control-Allow-Methods": "POST, GET, DELETE, OPTIONS",
          "Access-Control-Allow-Headers": "Content-Type",
        },
      });
    }

    if (request.method === "GET" && (url.pathname === "/" || url.pathname === "/health")) {
      const list = await env.ARTCRAFT_CRASHES.list({ prefix: KEY_PREFIX });
      return jsonResponse({
        ok: true,
        repo: env.GITHUB_REPO,
        storage: "kv",
        storedReports: list.keys.length,
        githubSync: Boolean(env.GITHUB_TOKEN),
      });
    }

    if (request.method === "GET" && url.pathname === "/reports") {
      const list = await env.ARTCRAFT_CRASHES.list({ prefix: KEY_PREFIX, limit: 100 });
      const reports: StoredCrash[] = [];
      for (const k of list.keys) {
        const item = await env.ARTCRAFT_CRASHES.get<StoredCrash>(k.name, "json");
        if (item) reports.push(item);
      }
      reports.sort((a, b) => b.last_seen.localeCompare(a.last_seen));
      return jsonResponse({ ok: true, count: reports.length, reports });
    }

    if (request.method === "DELETE" && url.pathname.startsWith("/reports/")) {
      const fp = url.pathname.slice("/reports/".length).replace(/[^a-f0-9]/gi, "");
      if (!fp) return jsonResponse({ error: "Invalid fingerprint" }, 400);
      await env.ARTCRAFT_CRASHES.delete(KEY_PREFIX + fp);
      return jsonResponse({ ok: true, deleted: fp });
    }

    if (request.method !== "POST" || url.pathname !== "/report") {
      return jsonResponse({ error: "Not found" }, 404);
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

    const now = new Date().toISOString();
    const version = clamp(parsed.version, 64) || "unknown";
    const kind = clamp(parsed.kind, 32) || "crash";
    const device = clamp(parsed.device, 100) || "unknown";
    const android = clamp(parsed.android, 32) || "unknown";
    const abi = clamp(parsed.abi, 32) || "arm64-v8a";
    const trace = clamp(parsed.trace, 10_000);
    const log_tail = clamp(parsed.log_tail, 6_000);

    const firstLine = message.split("\n")[0].slice(0, 120);
    const fingerprint = await sha256Short(`${app}|${kind}|${firstLine}`);
    const kvKey = KEY_PREFIX + fingerprint;

    const existing = await env.ARTCRAFT_CRASHES.get<StoredCrash>(kvKey, "json");
    const record: StoredCrash = existing
      ? {
          ...existing,
          version,
          device,
          android,
          abi,
          trace: trace || existing.trace,
          log_tail: log_tail || existing.log_tail,
          count: existing.count + 1,
          last_seen: now,
        }
      : {
          fingerprint,
          app,
          version,
          kind,
          device,
          android,
          abi,
          message,
          trace,
          log_tail,
          count: 1,
          first_seen: now,
          last_seen: now,
        };

    const ghIssue = await maybeSyncToGitHub(env, record).catch(() => undefined);
    if (ghIssue) record.github_issue = ghIssue;

    await env.ARTCRAFT_CRASHES.put(kvKey, JSON.stringify(record), { expirationTtl: TTL_SECONDS });

    return jsonResponse(
      {
        ok: true,
        deduplicated: Boolean(existing),
        count: record.count,
        fingerprint,
        github_issue: record.github_issue ?? null,
      },
      existing ? 200 : 201
    );
  },
};
