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
const OVERVIEW_PREFIX = `stats/installs/installs_${PACKAGE_SLUG}_`;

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

function yyyyMmFromOverviewObjectName(objectPath: string): string {
  const fileName = objectPath.split("/").pop() ?? objectPath;
  const suffix = "_overview.csv";
  const midPrefix = `installs_${PACKAGE_SLUG}_`;
  if (!fileName.endsWith(suffix) || !fileName.startsWith(midPrefix)) {
    return fileName;
  }
  return fileName.slice(midPrefix.length, fileName.length - suffix.length);
}

function sumInstallEventsFromCsv(bytes: ArrayBuffer): number {
  const text = decodeCsvBytes(bytes);
  const lines = text.split(/\r?\n/).filter((l) => l.trim() !== "");
  if (lines.length < 2) {
    throw new Error("csv_too_short");
  }

  const headersNorm = splitCsvLine(lines[0]!).map(normalizeHeader);
  let pickIdx = headersNorm.findIndex((h) => h === "install events");
  if (pickIdx < 0) {
    pickIdx = headersNorm.findIndex((h) => h === "daily user installs");
  }
  if (pickIdx < 0) {
    throw new Error("csv_column_not_found");
  }

  let total = 0;
  for (let i = 1; i < lines.length; i++) {
    const cols = splitCsvLine(lines[i]!);
    if (cols.every((c) => c === "")) continue;
    const raw = cols[pickIdx]?.replace(/,/g, "").trim();
    if (!raw) continue;
    const n = Number.parseInt(raw, 10);
    if (Number.isFinite(n)) total += n;
  }
  return total;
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

async function listOverviewObjectPaths(
  bucket: string,
  accessToken: string,
): Promise<string[]> {
  const paths: string[] = [];
  let pageToken: string | undefined;

  do {
    const params = new URLSearchParams({
      prefix: OVERVIEW_PREFIX,
      fields: "items(name),nextPageToken",
    });
    if (pageToken) params.set("pageToken", pageToken);

    const url =
      `https://storage.googleapis.com/storage/v1/b/${bucket}/o?${params}`;
    const res = await fetch(url, {
      headers: { Authorization: `Bearer ${accessToken}` },
    });
    if (!res.ok) {
      throw new Error(`gcs_list_http_${res.status}`);
    }

    const json = await res.json() as {
      items?: { name?: string }[];
      nextPageToken?: string;
    };
    for (const item of json.items ?? []) {
      const name = item.name?.trim();
      if (name && name.endsWith("_overview.csv")) {
        paths.push(name);
      }
    }
    pageToken = json.nextPageToken;
  } while (pageToken);

  paths.sort((a, b) =>
    yyyyMmFromOverviewObjectName(a).localeCompare(
      yyyyMmFromOverviewObjectName(b),
    )
  );

  if (paths.length === 0) {
    throw new Error("gcs_no_overview_files");
  }
  return paths;
}

async function resolveTotalInstallCount(
  bucket: string,
  accessToken: string,
): Promise<{ totalCount: number; monthsProcessed: number }> {
  const objectPaths = await listOverviewObjectPaths(bucket, accessToken);
  let totalCount = 0;

  for (const objectPath of objectPaths) {
    const bytes = await downloadGcsObject(bucket, objectPath, accessToken);
    totalCount += sumInstallEventsFromCsv(bytes);
  }

  return { totalCount, monthsProcessed: objectPaths.length };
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
    const { totalCount, monthsProcessed } = await resolveTotalInstallCount(
      bucket,
      accessToken,
    );
    const syncedAt = new Date().toISOString();

    const supabase = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    const { error } = await supabase
      .from("app_settings")
      .update({
        google_play_installs_count: totalCount,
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
      count: totalCount,
      synced_at: syncedAt,
      months_processed: monthsProcessed,
    });
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    console.error("sync-google-play-installs:", message);
    return jsonResponse({ ok: false, error: message }, 500);
  }
});