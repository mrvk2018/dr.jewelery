import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const PACKAGE_SLUG = "com.jewelrysunlight.jewelry_sunlight_store";
const GCS_SCOPE = "https://www.googleapis.com/auth/devstorage.read_only";
const TOKEN_URL = "https://oauth2.googleapis.com/token";

type ServiceAccount = {
  client_email: string;
  private_key: string;
  token_uri?: string;
};

function jsonResponse(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

function base64UrlEncode(data: Uint8Array | string): string {
  const bytes = typeof data === "string"
    ? new TextEncoder().encode(data)
    : data;
  let binary = "";
  for (const b of bytes) binary += String.fromCharCode(b);
  return btoa(binary)
    .replace(/\+/g, "-")
    .replace(/\//g, "_")
    .replace(/=+$/g, "");
}

function pemToPkcs8Der(pem: string): ArrayBuffer {
  const b64 = pem
    .replace(/-----BEGIN PRIVATE KEY-----/g, "")
    .replace(/-----END PRIVATE KEY-----/g, "")
    .replace(/\s/g, "");
  const binary = atob(b64);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
  return bytes.buffer;
}

async function importRsaPrivateKey(pem: string): Promise<CryptoKey> {
  return crypto.subtle.importKey(
    "pkcs8",
    pemToPkcs8Der(pem),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
}

async function createSignedJwt(sa: ServiceAccount): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const header = { alg: "RS256", typ: "JWT" };
  const payload = {
    iss: sa.client_email,
    scope: GCS_SCOPE,
    aud: sa.token_uri ?? TOKEN_URL,
    iat: now,
    exp: now + 3600,
  };
  const signingInput =
    `${base64UrlEncode(JSON.stringify(header))}.${base64UrlEncode(JSON.stringify(payload))}`;
  const key = await importRsaPrivateKey(sa.private_key);
  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    key,
    new TextEncoder().encode(signingInput),
  );
  const sig = base64UrlEncode(new Uint8Array(signature));
  return `${signingInput}.${sig}`;
}

async function fetchGoogleAccessToken(sa: ServiceAccount): Promise<string> {
  const assertion = await createSignedJwt(sa);
  const body = new URLSearchParams({
    grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
    assertion,
  });
  const res = await fetch(TOKEN_URL, {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body,
  });
  const json = await res.json() as { access_token?: string; error?: string };
  if (!res.ok || !json.access_token) {
    throw new Error(json.error ?? `token HTTP ${res.status}`);
  }
  return json.access_token;
}

function kstCalendarParts(date = new Date()): { year: number; month: number; day: number } {
  const fmt = new Intl.DateTimeFormat("en-US", {
    timeZone: "Asia/Seoul",
    year: "numeric",
    month: "numeric",
    day: "numeric",
  });
  const parts = fmt.formatToParts(date);
  const get = (type: string) =>
    Number(parts.find((p) => p.type === type)?.value ?? "0");
  return { year: get("year"), month: get("month"), day: get("day") };
}

function yyyyMmFromParts(year: number, month: number): string {
  return `${year}${String(month).padStart(2, "0")}`;
}

function addMonths(year: number, month: number, delta: number): { year: number; month: number } {
  let m = month + delta;
  let y = year;
  while (m < 1) {
    m += 12;
    y -= 1;
  }
  while (m > 12) {
    m -= 12;
    y += 1;
  }
  return { year: y, month: m };
}

function overviewObjectPath(yyyyMm: string): string {
  return `stats/installs/installs_${PACKAGE_SLUG}_${yyyyMm}_overview.csv`;
}

function decodeCsvBytes(buf: ArrayBuffer): string {
  const u8 = new Uint8Array(buf);
  if (u8.length >= 2 && u8[0] === 0xff && u8[1] === 0xfe) {
    return new TextDecoder("utf-16le").decode(u8.subarray(2));
  }
  if (u8.length >= 3 && u8[0] === 0xef && u8[1] === 0xbb && u8[2] === 0xbf) {
    return new TextDecoder("utf-8").decode(u8.subarray(3));
  }
  return new TextDecoder("utf-8").decode(u8);
}

/** Minimal RFC-style CSV row split (handles quoted commas). */
function splitCsvLine(line: string): string[] {
  const out: string[] = [];
  let cur = "";
  let inQuotes = false;
  for (let i = 0; i < line.length; i++) {
    const ch = line[i];
    if (ch === '"') {
      if (inQuotes && line[i + 1] === '"') {
        cur += '"';
        i++;
      } else {
        inQuotes = !inQuotes;
      }
      continue;
    }
    if (ch === "," && !inQuotes) {
      out.push(cur);
      cur = "";
      continue;
    }
    cur += ch;
  }
  out.push(cur);
  return out.map((c) => c.trim());
}

function normalizeHeader(name: string): string {
  return name.replace(/^\uFEFF/, "").trim().toLowerCase();
}

function parseInstallCountFromCsv(text: string): number {
  const lines = text.split(/\r?\n/).filter((l) => l.trim() !== "");
  if (lines.length < 2) {
    throw new Error("csv_too_short");
  }

  const headers = splitCsvLine(lines[0]!).map(normalizeHeader);
  const idxTotalUser = headers.findIndex((h) =>
    h === "total user installs" || h.includes("total user installs")
  );
  const idxActiveDevice = headers.findIndex((h) =>
    h === "active device installs" || h.includes("active device installs")
  );
  const idxDailyUser = headers.findIndex((h) =>
    h === "daily user installs" || h.includes("daily user installs")
  );

  const pickIdx = idxTotalUser >= 0
    ? idxTotalUser
    : idxActiveDevice >= 0
      ? idxActiveDevice
      : idxDailyUser;

  if (pickIdx < 0) {
    throw new Error("csv_column_not_found");
  }

  for (let i = lines.length - 1; i >= 1; i--) {
    const cols = splitCsvLine(lines[i]!);
    if (cols.every((c) => c === "")) continue;
    const raw = cols[pickIdx]?.replace(/,/g, "").trim();
    if (!raw) continue;
    const n = Number.parseInt(raw, 10);
    if (Number.isFinite(n)) return n;
  }

  throw new Error("csv_no_numeric_row");
}

async function downloadGcsObject(
  bucket: string,
  objectPath: string,
  accessToken: string,
): Promise<ArrayBuffer> {
  const encoded = encodeURIComponent(objectPath);
  const url =
    `https://storage.googleapis.com/storage/v1/b/${bucket}/o/${encoded}?alt=media`;
  const res = await fetch(url, {
    headers: { Authorization: `Bearer ${accessToken}` },
  });
  if (!res.ok) {
    const err = new Error(`gcs_http_${res.status}`);
    (err as Error & { status: number }).status = res.status;
    throw err;
  }
  return res.arrayBuffer();
}

async function resolveInstallCount(
  bucket: string,
  accessToken: string,
): Promise<{ count: number; yyyyMm: string }> {
  const kst = kstCalendarParts();
  const currentYyyyMm = yyyyMmFromParts(kst.year, kst.month);
  const prev = addMonths(kst.year, kst.month, -1);
  const prevYyyyMm = yyyyMmFromParts(prev.year, prev.month);

  const tryMonths = kst.day === 1
    ? [currentYyyyMm, prevYyyyMm]
    : [currentYyyyMm, prevYyyyMm];

  let lastError: unknown;
  for (const yyyyMm of tryMonths) {
    try {
      const bytes = await downloadGcsObject(
        bucket,
        overviewObjectPath(yyyyMm),
        accessToken,
      );
      const text = decodeCsvBytes(bytes);
      const count = parseInstallCountFromCsv(text);
      return { count, yyyyMm };
    } catch (e) {
      lastError = e;
      const status = (e as { status?: number }).status;
      if (status === 404) continue;
      if (e instanceof Error && e.message.startsWith("csv_")) continue;
    }
  }
  throw lastError instanceof Error ? lastError : new Error("gcs_fetch_failed");
}

Deno.serve(async (req: Request): Promise<Response> => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  if (req.method !== "POST") {
    return jsonResponse({ ok: false, error: "method_not_allowed" }, 405);
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL")?.trim();
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")?.trim();
  const saJsonRaw = Deno.env.get("GOOGLE_PLAY_SERVICE_ACCOUNT_JSON")?.trim();
  const bucket = Deno.env.get("GOOGLE_PLAY_REPORTS_BUCKET")?.trim();

  if (!supabaseUrl || !serviceRoleKey) {
    return jsonResponse({ ok: false, error: "missing_supabase_env" }, 500);
  }
  if (!saJsonRaw || !bucket) {
    return jsonResponse(
      { ok: false, error: "missing_google_play_secrets" },
      500,
    );
  }

  let sa: ServiceAccount;
  try {
    sa = JSON.parse(saJsonRaw) as ServiceAccount;
    if (!sa.client_email || !sa.private_key) {
      throw new Error("invalid_service_account");
    }
  } catch {
    return jsonResponse({ ok: false, error: "invalid_service_account_json" }, 500);
  }

  try {
    const accessToken = await fetchGoogleAccessToken(sa);
    const { count, yyyyMm } = await resolveInstallCount(bucket, accessToken);
    const syncedAt = new Date().toISOString();

    const supabase = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    const { error } = await supabase
      .from("app_settings")
      .update({
        google_play_installs_count: count,
        google_play_installs_synced_at: syncedAt,
        updated_at: syncedAt,
      })
      .eq("id", 1);

    if (error) {
      console.error("sync-google-play-installs: update failed", error.message);
      return jsonResponse({ ok: false, error: error.message }, 500);
    }

    return jsonResponse({
      ok: true,
      count,
      synced_at: syncedAt,
      source_month: yyyyMm,
    });
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    console.error("sync-google-play-installs:", message);
    return jsonResponse({ ok: false, error: message }, 500);
  }
});