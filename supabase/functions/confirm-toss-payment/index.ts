import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

/** Официальный REST Toss (Basic Auth + secret key). Документация: https://docs.tosspayments.com */
const TOSS_CONFIRM_URL =
  "https://api.tosspayments.com/v1/payments/confirm";

type ConfirmPaymentBody = {
  paymentKey?: string;
  orderId?: string;
  amount?: number;
};

/** Соответствует public.order_drafts (миграция 022). */
type OrderDraftRow = {
  id: string;
  user_id: string;
  product_id: string;
  calculated_amount: number;
  status: string;
  payload?: Record<string, unknown> | null;
};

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

async function confirmWithToss(
  secretKey: string,
  paymentKey: string,
  orderId: string,
  amount: number,
): Promise<
  | { ok: true; data: unknown }
  | { ok: false; status: number; body: unknown }
> {
  const response = await fetch(TOSS_CONFIRM_URL, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Authorization: tossAuthorizationHeader(secretKey),
    },
    body: JSON.stringify({ paymentKey, orderId, amount }),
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

async function markDraftFailed(
  supabase: ReturnType<typeof createClient>,
  draftId: string,
) {
  await supabase
    .from("order_drafts")
    .update({ status: "failed" })
    .eq("id", draftId);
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

  const paymentKey = body.paymentKey?.trim();
  const orderId = body.orderId?.trim();
  const paidAmount = parseAmount(body.amount);

  if (!paymentKey || !orderId || paidAmount === null || paidAmount <= 0) {
    return jsonResponse(
      {
        success: false,
        error: "paymentKey, orderId and positive amount are required",
      },
      400,
    );
  }

  const supabase = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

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
      await markDraftFailed(supabase, orderId);
      return jsonResponse(
        {
          success: false,
          error: "Попытка подмены цен!",
          code: "AMOUNT_MISMATCH",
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
      paymentKey,
      orderId,
      paidAmount,
    );

    if (!tossResult.ok) {
      const tossCode = tossErrorCode(tossResult.body);
      if (isAlreadyProcessedTossError(tossCode)) {
        const { data: redraftRow, error: redraftError } = await supabase
          .from("order_drafts")
          .select("id, status")
          .eq("id", orderId)
          .maybeSingle();

        if (!redraftError && redraftRow) {
          const redraftStatus = String(
            (redraftRow as { status?: string }).status ?? "",
          );
          if (isDraftAlreadyConfirmed(redraftStatus)) {
            return jsonResponse({
              success: true,
              alreadyConfirmed: true,
              orderId: (redraftRow as { id: string }).id,
              status: redraftStatus,
            });
          }
        }
      }

      await markDraftFailed(supabase, orderId);
      return jsonResponse(
        {
          success: false,
          error: "Toss payment confirmation failed",
          tossStatus: tossResult.status,
          details: tossResult.body,
        },
        tossResult.status >= 400 && tossResult.status < 600
          ? tossResult.status
          : 502,
      );
    }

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
      console.error("confirm_toss_order_sale failed:", saleError.message);
      await markDraftFailed(supabase, orderId);
      return jsonResponse(
        {
          success: false,
          error: "Payment confirmed but sale persist failed",
          details: saleError.message,
        },
        500,
      );
    }

    const saleResult = saleData as { ok?: boolean; error?: string } | null;
    if (!saleResult || saleResult.ok !== true) {
      await markDraftFailed(supabase, orderId);
      return jsonResponse(
        {
          success: false,
          error: saleResult?.error ?? "confirm_toss_order_sale returned not ok",
          details: saleData,
        },
        500,
      );
    }

    return jsonResponse({ success: true, toss: tossResult.data, sale: saleData });
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    await markDraftFailed(supabase, orderId).catch(() => undefined);
    return jsonResponse({ success: false, error: message }, 500);
  }
});
