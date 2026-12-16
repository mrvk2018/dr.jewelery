import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient, type SupabaseClient } from "npm:@supabase/supabase-js@2";

const corsHeaders: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

/** Официальный REST Toss (Basic Auth + secret key). Документация: https://docs.tosspayments.com */
const TOSS_CONFIRM_URL =
  "https://api.tosspayments.com/v1/payments/confirm";

function tossOrderPaymentsUrl(orderId: string): string {
  return `https://api.tosspayments.com/v1/payments/orders/${encodeURIComponent(orderId)}`;
}

type ConfirmPaymentBody = {
  paymentKey?: string;
  orderId?: string;
  amount?: number;
  /** `reconcile` — проверка оплаты по orderId без paymentKey */
  action?: string;
};

/** Соответствует public.order_drafts (миграция 022). */
type OrderDraftRow = {
  id: string;
  user_id: string;
  product_id: string;
  calculated_amount: number;
  status: string;
  created_at?: string;
  payload?: Record<string, unknown> | null;
};

type TossDiagnosticsInput = {
  toss_payment_status?: string | null;
  toss_fail_code?: string | null;
  toss_fail_message?: string | null;
  markFailed?: boolean;
  draftStatus?: string;
};

type SaleRpcResult = { ok?: boolean; error?: string } | null;

function jsonResponse(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

function tossAuthorizationHeader(secretKey: string): string {
  const trimmed = secretKey.trim();
  return `Basic ${btoa(`${trimmed}:`)}`;
}

function parseAmount(value: unknown): number | null {
  if (typeof value === "number" && Number.isFinite(value)) {
    return Math.trunc(value);
  }
  if (typeof value === "string" && value.trim() !== "") {
    const parsed = Number(value);
    if (Number.isFinite(parsed)) return Math.trunc(parsed);
  }
  return null;
}

function asPaymentRecord(data: unknown): Record<string, unknown> | null {
  if (!data || typeof data !== "object") return null;
  return data as Record<string, unknown>;
}

function asRecord(data: unknown): Record<string, unknown> | null {
  return asPaymentRecord(data);
}

function tossErrorMessage(body: unknown): string | null {
  if (!body || typeof body !== "object") return null;
  const message = (body as { message?: string }).message;
  if (typeof message !== "string") return null;
  const trimmed = message.trim();
  return trimmed.length > 0 ? trimmed : null;
}

function draftAgeMs(draft: OrderDraftRow): number {
  const raw = draft.created_at?.trim();
  if (!raw) return Number.POSITIVE_INFINITY;
  const created = Date.parse(raw);
  if (!Number.isFinite(created)) return Number.POSITIVE_INFINITY;
  return Math.max(0, Date.now() - created);
}

const RECENT_DRAFT_LOOKUP_GRACE_MS = 90_000;

/** Метка способа оплаты для orders.payment_method / payload.payment_method */
function extractPaymentMethodLabel(data: unknown): string | null {
  const payment = asPaymentRecord(data);
  if (!payment) return null;

  const method = String(payment.method ?? "").trim();
  const easyPay = payment.easyPay as { provider?: string } | undefined;
  const card = payment.card as { issuerCode?: string } | undefined;

  const provider = easyPay?.provider?.trim();
  if (
    method === "간편결제" ||
    method.toUpperCase() === "EASY_PAY" ||
    provider
  ) {
    return provider ? `간편결제 (${provider})` : method || "간편결제";
  }

  if (method === "카드" || method.toUpperCase() === "CARD" || card) {
    const issuer = card?.issuerCode?.trim();
    return issuer ? `카드 (${issuer})` : "카드";
  }

  if (method) return method;
  return null;
}

async function fetchTossJson(
  url: string,
  secretKey: string,
  init?: RequestInit,
): Promise<
  | { ok: true; data: unknown }
  | { ok: false; status: number; body: unknown }
> {
  const response = await fetch(url, {
    ...init,
    headers: {
      "Content-Type": "application/json",
      Authorization: tossAuthorizationHeader(secretKey),
      ...(init?.headers ?? {}),
    },
  });

  let body: unknown = null;
  try {
    body = await response.json();
  } catch {
    body = { raw: await response.text().catch(() => "") };
  }

  if (!response.ok) {
    return { ok: false, status: response.status, body };
  }
  return { ok: true, data: body };
}

async function confirmWithToss(
  secretKey: string,
  paymentKey: string,
  orderId: string,
  amount: number,
): Promise<
  | { ok: true; data: unknown }
  | { ok: false; status: number; body: unknown }
> {
  return fetchTossJson(TOSS_CONFIRM_URL, secretKey, {
    method: "POST",
    body: JSON.stringify({ paymentKey, orderId, amount }),
  });
}

async function fetchTossPaymentByOrderId(
  secretKey: string,
  orderId: string,
): Promise<
  | { ok: true; data: unknown }
  | { ok: false; status: number; body: unknown }
> {
  return fetchTossJson(tossOrderPaymentsUrl(orderId), secretKey, {
    method: "GET",
  });
}

async function markDraftFailed(
  supabase: SupabaseClient,
  draftId: string,
) {
  await supabase
    .from("order_drafts")
    .update({ status: "failed" })
    .eq("id", draftId);
}

async function mergeDraftTossDiagnostics(
  supabase: SupabaseClient,
  draftId: string,
  existingPayload: Record<string, unknown> | null | undefined,
  diagnostics: TossDiagnosticsInput,
): Promise<void> {
  const payload: Record<string, unknown> = { ...(existingPayload ?? {}) };
  const statusVal = diagnostics.toss_payment_status?.trim();
  if (statusVal) {
    payload.toss_payment_status = statusVal;
  }
  const codeVal = diagnostics.toss_fail_code?.trim();
  if (codeVal) {
    payload.toss_fail_code = codeVal;
  }
  const messageVal = diagnostics.toss_fail_message?.trim();
  if (messageVal) {
    payload.toss_fail_message = messageVal;
  }
  if (statusVal || codeVal || messageVal) {
    payload.toss_fail_updated_at = new Date().toISOString();
  }

  const draftStatus = String(diagnostics.draftStatus ?? "").trim().toLowerCase();
  const mayMarkFailed =
    diagnostics.markFailed === true &&
    draftStatus !== "confirmed" &&
    draftStatus !== "fulfilled" &&
    draftStatus !== "paid";

  const update: { payload: Record<string, unknown>; status?: string } = {
    payload,
  };
  if (mayMarkFailed) {
    update.status = "failed";
  }

  const { error } = await supabase
    .from("order_drafts")
    .update(update)
    .eq("id", draftId);
  if (error) {
    console.error("order_drafts toss diagnostics update failed:", error.message);
  }
}

/** RPC confirm_toss_order_sale отклоняет draft со status `failed` (draft_failed). */
async function ensureDraftPendingForSale(
  supabase: SupabaseClient,
  draftId: string,
  currentStatus: string,
): Promise<void> {
  if (String(currentStatus).trim().toLowerCase() !== "failed") return;
  await supabase
    .from("order_drafts")
    .update({ status: "pending" })
    .eq("id", draftId)
    .eq("status", "failed");
}

function isDraftAlreadyConfirmed(status: string): boolean {
  return status === "confirmed" || status === "fulfilled";
}

function tossErrorCode(body: unknown): string | null {
  if (!body || typeof body !== "object") return null;
  const code = (body as { code?: string }).code;
  if (typeof code !== "string") return null;
  const trimmed = code.trim();
  return trimmed.length > 0 ? trimmed : null;
}

function isAlreadyProcessedTossError(code: string | null): boolean {
  if (!code) return false;
  return (
    code === "ALREADY_PROCESSED_PAYMENT" ||
    code === "ALREADY_PROCESSED" ||
    code === "PAYMENT_ALREADY_PROCESSED"
  );
}

async function mergeDraftPayloadPaymentMethod(
  supabase: SupabaseClient,
  draftId: string,
  existingPayload: Record<string, unknown> | null | undefined,
  paymentMethod: string,
): Promise<void> {
  const payload = {
    ...(existingPayload ?? {}),
    payment_method: paymentMethod,
  };
  const { error } = await supabase
    .from("order_drafts")
    .update({ payload })
    .eq("id", draftId);
  if (error) {
    console.error("order_drafts payload payment_method update failed:", error.message);
  }
}

/** RPC: confirm_toss_order_sale(p_order_draft_id uuid, p_payment_key text, p_toss_order_id text, p_amount numeric) */
async function completeSaleViaRpc(
  supabase: SupabaseClient,
  orderId: string,
  paymentKey: string,
  paidAmount: number,
): Promise<
  | { ok: true; saleData: unknown }
  | { ok: false; saleError?: string; saleData?: unknown }
> {
  const { data: saleData, error: saleError } = await supabase.rpc(
    "confirm_toss_order_sale",
    {
      p_order_draft_id: orderId,
      p_payment_key: paymentKey,
      p_toss_order_id: orderId,
      p_amount: paidAmount,
    },
  );

  if (saleError) {
    return { ok: false, saleError: saleError.message, saleData };
  }

  const saleResult = saleData as SaleRpcResult;
  if (!saleResult || saleResult.ok !== true) {
    return {
      ok: false,
      saleError: saleResult?.error ?? "confirm_toss_order_sale returned not ok",
      saleData,
    };
  }

  return { ok: true, saleData };
}

function tossPaymentDoneWithAmount(
  data: unknown,
  expectedAmount: number,
): { done: boolean; paymentKey: string | null; totalAmount: number | null } {
  const payment = asPaymentRecord(data);
  if (!payment) {
    return { done: false, paymentKey: null, totalAmount: null };
  }
  const status = String(payment.status ?? "").trim();
  const totalAmount = parseAmount(payment.totalAmount);
  const paymentKey = String(payment.paymentKey ?? "").trim() || null;
  const done =
    status === "DONE" &&
    totalAmount !== null &&
    totalAmount === expectedAmount &&
    paymentKey !== null;
  return { done, paymentKey, totalAmount };
}

async function tryFinalizeFromTossOrderLookup(
  supabase: SupabaseClient,
  tossSecret: string,
  draft: OrderDraftRow,
  expectedAmount: number,
): Promise<Response | null> {
  const lookup = await fetchTossPaymentByOrderId(tossSecret, draft.id);
  if (!lookup.ok) {
    return null;
  }

  const { done, paymentKey } = tossPaymentDoneWithAmount(
    lookup.data,
    expectedAmount,
  );
  if (!done || !paymentKey) {
    return null;
  }

  const paymentMethod = extractPaymentMethodLabel(lookup.data);
  if (paymentMethod) {
    await mergeDraftPayloadPaymentMethod(
      supabase,
      draft.id,
      draft.payload,
      paymentMethod,
    );
  }

  await ensureDraftPendingForSale(supabase, draft.id, draft.status);

  const sale = await completeSaleViaRpc(
    supabase,
    draft.id,
    paymentKey,
    expectedAmount,
  );
  if (!sale.ok) {
    await markDraftFailed(supabase, draft.id);
    return jsonResponse(
      {
        success: false,
        error: "Toss payment done but sale persist failed",
        details: sale.saleError,
        sale: sale.saleData,
      },
      500,
    );
  }

  return jsonResponse({
    success: true,
    reconciled: true,
    orderId: draft.id,
    paymentMethod: paymentMethod ?? undefined,
    toss: lookup.data,
    sale: sale.saleData,
  });
}

async function reconcileOrder(
  supabase: SupabaseClient,
  tossSecret: string,
  orderId: string,
): Promise<Response> {
  const { data: draftRow, error: draftError } = await supabase
    .from("order_drafts")
    .select("*")
    .eq("id", orderId)
    .maybeSingle();

  if (draftError) {
    return jsonResponse({ success: false, error: draftError.message }, 500);
  }
  if (!draftRow) {
    return jsonResponse({ success: false, error: "Order draft not found" }, 404);
  }

  const draft = draftRow as OrderDraftRow;
  if (isDraftAlreadyConfirmed(draft.status)) {
    return jsonResponse({
      success: true,
      alreadyConfirmed: true,
      orderId: draft.id,
      status: draft.status,
    });
  }

  const expectedAmount = parseAmount(draft.calculated_amount);
  if (expectedAmount === null || expectedAmount <= 0) {
    return jsonResponse(
      { success: false, error: "Draft has invalid calculated_amount" },
      500,
    );
  }

  const lookup = await fetchTossPaymentByOrderId(tossSecret, orderId);
  if (!lookup.ok) {
    const payment = asPaymentRecord(lookup.body);
    const tossStatus = payment
      ? String(payment.status ?? "NOT_FOUND")
      : "NOT_FOUND";
    const failCode = tossErrorCode(lookup.body);
    const failMessage = tossErrorMessage(lookup.body);
    const recent404 =
      lookup.status === 404 &&
      draftAgeMs(draft) < RECENT_DRAFT_LOOKUP_GRACE_MS;
    const markFailed =
      !recent404 &&
      (tossStatus === "EXPIRED" ||
        tossStatus === "ABORTED" ||
        tossStatus === "CANCELED");

    await mergeDraftTossDiagnostics(supabase, draft.id, draft.payload, {
      toss_payment_status: tossStatus,
      toss_fail_code: failCode,
      toss_fail_message: failMessage,
      markFailed,
      draftStatus: draft.status,
    });

    return jsonResponse(
      {
        success: false,
        notPaid: true,
        tossPaymentStatus: tossStatus,
        message: "Payment not found or not completed in Toss",
        failCode: failCode ?? undefined,
        failMessage: failMessage ?? undefined,
        details: lookup.body,
      },
      lookup.status === 404 ? 200 : 409,
    );
  }

  const payment = asPaymentRecord(lookup.data);
  const tossStatus = String(payment?.status ?? "UNKNOWN");
  const { done, paymentKey } = tossPaymentDoneWithAmount(
    lookup.data,
    expectedAmount,
  );

  if (!done || !paymentKey) {
    const failureRecord = asRecord(
      payment?.failure,
    );
    let failCode = failureRecord
      ? String(failureRecord.code ?? "").trim() || null
      : null;
    let failMessage = failureRecord
      ? String(failureRecord.message ?? "").trim() || null
      : null;
    if (!failCode) {
      failCode = tossErrorCode(lookup.data);
    }
    if (!failMessage) {
      failMessage = tossErrorMessage(lookup.data);
    }
    const markFailed =
      tossStatus === "EXPIRED" ||
      tossStatus === "ABORTED" ||
      tossStatus === "CANCELED";

    await mergeDraftTossDiagnostics(supabase, draft.id, draft.payload, {
      toss_payment_status: tossStatus,
      toss_fail_code: failCode,
      toss_fail_message: failMessage,
      markFailed,
      draftStatus: draft.status,
    });

    return jsonResponse(
      {
        success: false,
        notPaid: true,
        tossPaymentStatus: tossStatus,
        message: "Payment is not DONE or amount/paymentKey mismatch",
        failure: failureRecord ?? null,
        failCode: failCode ?? undefined,
        failMessage: failMessage ?? undefined,
      },
      200,
    );
  }

  const paymentMethod = extractPaymentMethodLabel(lookup.data);
  if (paymentMethod) {
    await mergeDraftPayloadPaymentMethod(
      supabase,
      draft.id,
      draft.payload,
      paymentMethod,
    );
  }

  await ensureDraftPendingForSale(supabase, draft.id, draft.status);

  const sale = await completeSaleViaRpc(
    supabase,
    draft.id,
    paymentKey,
    expectedAmount,
  );
  if (!sale.ok) {
    const rpcError =
      sale.saleError?.trim() || "confirm_toss_order_sale returned not ok";
    await mergeDraftTossDiagnostics(supabase, draft.id, draft.payload, {
      toss_payment_status: "RPC_FAILED",
      toss_fail_code: "RPC_FAILED",
      toss_fail_message: rpcError,
      markFailed: true,
      draftStatus: draft.status,
    });
    return jsonResponse(
      {
        success: false,
        error: sale.saleError,
        details: sale.saleData,
        reconciled: false,
        tossPaymentStatus: "RPC_FAILED",
        failCode: "RPC_FAILED",
        failMessage: rpcError,
      },
      500,
    );
  }

  return jsonResponse({
    success: true,
    reconciled: true,
    orderId: draft.id,
    paymentMethod: paymentMethod ?? undefined,
    toss: lookup.data,
    sale: sale.saleData,
  });
}

Deno.serve(async (req: Request): Promise<Response> => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  if (req.method !== "POST") {
    return jsonResponse({ success: false, error: "Method not allowed" }, 405);
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL")?.trim();
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")?.trim();
  const tossSecret =
    Deno.env.get("TOSS_SECRET_KEY")?.trim() ??
    Deno.env.get("TOSS_TEST_SECRET_KEY")?.trim() ??
    "";

  if (!supabaseUrl || !serviceRoleKey || !tossSecret) {
    return jsonResponse(
      { success: false, error: "Server configuration error" },
      500,
    );
  }

  let body: ConfirmPaymentBody;
  try {
    body = (await req.json()) as ConfirmPaymentBody;
  } catch {
    return jsonResponse({ success: false, error: "Invalid JSON body" }, 400);
  }

  const orderId = body.orderId?.trim();
  const paymentKey = body.paymentKey?.trim();
  const action = body.action?.trim().toLowerCase();
  const paidAmount = parseAmount(body.amount);

  if (!orderId) {
    return jsonResponse({ success: false, error: "orderId is required" }, 400);
  }

  const supabase = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const reconcileMode = action === "reconcile" || !paymentKey;

  if (reconcileMode) {
    try {
      return await reconcileOrder(supabase, tossSecret, orderId);
    } catch (error) {
      const message = error instanceof Error ? error.message : String(error);
      return jsonResponse({ success: false, error: message }, 500);
    }
  }

  if (paidAmount === null || paidAmount <= 0) {
    return jsonResponse(
      { success: false, error: "positive amount is required" },
      400,
    );
  }

  try {
    const { data: draftRow, error: draftError } = await supabase
      .from("order_drafts")
      .select("*")
      .eq("id", orderId)
      .maybeSingle();

    if (draftError) {
      console.error("order_drafts select failed:", draftError.message);
      return jsonResponse({ success: false, error: draftError.message }, 500);
    }

    if (!draftRow) {
      return jsonResponse(
        { success: false, error: "Order draft not found" },
        404,
      );
    }

    const draft = draftRow as OrderDraftRow;
    const expectedAmount = parseAmount(draft.calculated_amount);

    if (expectedAmount === null) {
      return jsonResponse(
        { success: false, error: "Draft has invalid calculated_amount" },
        500,
      );
    }

    if (paidAmount !== expectedAmount) {
      await mergeDraftTossDiagnostics(supabase, orderId, draft.payload, {
        toss_payment_status: "AMOUNT_MISMATCH",
        toss_fail_code: "AMOUNT_MISMATCH",
        toss_fail_message: "Попытка подмены цен!",
        markFailed: true,
        draftStatus: draft.status,
      });
      return jsonResponse(
        {
          success: false,
          error: "Попытка подмены цен!",
          code: "AMOUNT_MISMATCH",
          tossPaymentStatus: "AMOUNT_MISMATCH",
          failCode: "AMOUNT_MISMATCH",
          failMessage: "Попытка подмены цен!",
        },
        400,
      );
    }

    if (isDraftAlreadyConfirmed(draft.status)) {
      return jsonResponse({
        success: true,
        alreadyConfirmed: true,
        orderId: draft.id,
        status: draft.status,
      });
    }

    const tossResult = await confirmWithToss(
      tossSecret,
      paymentKey!,
      orderId,
      paidAmount,
    );

    if (!tossResult.ok) {
      const tossCode = tossErrorCode(tossResult.body);
      if (isAlreadyProcessedTossError(tossCode)) {
        const { data: redraftRow, error: redraftError } = await supabase
          .from("order_drafts")
          .select("*")
          .eq("id", orderId)
          .maybeSingle();

        if (!redraftError && redraftRow) {
          const redraft = redraftRow as OrderDraftRow;
          if (isDraftAlreadyConfirmed(redraft.status)) {
            return jsonResponse({
              success: true,
              alreadyConfirmed: true,
              orderId: redraft.id,
              status: redraft.status,
            });
          }

          const recovered = await tryFinalizeFromTossOrderLookup(
            supabase,
            tossSecret,
            redraft,
            expectedAmount,
          );
          if (recovered) return recovered;
        }
      }

      const confirmFailCode = tossErrorCode(tossResult.body);
      const confirmFailMessage = tossErrorMessage(tossResult.body);
      await mergeDraftTossDiagnostics(supabase, orderId, draft.payload, {
        toss_payment_status: "CONFIRM_FAILED",
        toss_fail_code: confirmFailCode,
        toss_fail_message: confirmFailMessage,
        markFailed: true,
        draftStatus: draft.status,
      });
      return jsonResponse(
        {
          success: false,
          error: "Toss payment confirmation failed",
          tossStatus: tossResult.status,
          tossPaymentStatus: "CONFIRM_FAILED",
          failCode: confirmFailCode ?? undefined,
          failMessage: confirmFailMessage ?? undefined,
          details: tossResult.body,
        },
        tossResult.status >= 400 && tossResult.status < 600
          ? tossResult.status
          : 502,
      );
    }

    const paymentMethod = extractPaymentMethodLabel(tossResult.data);
    if (paymentMethod) {
      await mergeDraftPayloadPaymentMethod(
        supabase,
        orderId,
        draft.payload,
        paymentMethod,
      );
    }

    const sale = await completeSaleViaRpc(
      supabase,
      orderId,
      paymentKey!,
      paidAmount,
    );

    if (!sale.ok) {
      console.error("confirm_toss_order_sale failed:", sale.saleError);
      const rpcError =
        sale.saleError?.trim() || "confirm_toss_order_sale returned not ok";
      await mergeDraftTossDiagnostics(supabase, orderId, draft.payload, {
        toss_payment_status: "RPC_FAILED",
        toss_fail_code: "RPC_FAILED",
        toss_fail_message: rpcError,
        markFailed: true,
        draftStatus: draft.status,
      });
      return jsonResponse(
        {
          success: false,
          error: "Payment confirmed but sale persist failed",
          details: sale.saleError,
          sale: sale.saleData,
          tossPaymentStatus: "RPC_FAILED",
          failCode: "RPC_FAILED",
          failMessage: rpcError,
        },
        500,
      );
    }

    return jsonResponse({
      success: true,
      toss: tossResult.data,
      sale: sale.saleData,
      paymentMethod: paymentMethod ?? undefined,
    });
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    await markDraftFailed(supabase, orderId).catch(() => undefined);
    return jsonResponse({ success: false, error: message }, 500);
  }
});