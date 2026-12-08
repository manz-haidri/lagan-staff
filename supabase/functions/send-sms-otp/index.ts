import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import {
  corsHeaders,
  fetchMessageCentral,
  jsonResponse,
  normalizeIndianPhone,
  signOtpChallenge,
} from "../_shared/message_central.ts";

serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  if (req.method !== "POST") {
    return jsonResponse({ success: false, error: "Method not allowed" }, 405);
  }

  try {
    const body = (await req.json().catch(() => ({}))) as { phone?: string };
    const normalized = normalizeIndianPhone(String(body.phone || ""));
    if (!normalized) {
      return jsonResponse(
        { success: false, error: "Please enter a valid 10-digit Indian mobile number." },
        400
      );
    }

    const sendUrl = new URL("https://cpaas.messagecentral.com/verification/v3/send");
    sendUrl.searchParams.set("countryCode", "91");
    sendUrl.searchParams.set("flowType", "SMS");
    sendUrl.searchParams.set("mobileNumber", normalized.tenDigit);
    sendUrl.searchParams.set("otpLength", "4");

    const { status, json } = await fetchMessageCentral(sendUrl.toString(), {
      method: "POST",
    });

    const data = (json.data || {}) as Record<string, unknown>;
    const responseCode = Number(json.responseCode ?? data.responseCode ?? status);
    const verificationId = data.verificationId ? String(data.verificationId) : "";

    if (status < 200 || status >= 300 || responseCode !== 200 || !verificationId) {
      const errMsg = String(
        json.message || data.errorMessage || "Failed to send OTP via SMS provider."
      );
      console.error("[send-sms-otp] Message Central error:", status, json);

      const isRateLimited =
        status === 429 ||
        responseCode === 506 ||
        errMsg.toLowerCase().includes("limit") ||
        errMsg.toLowerCase().includes("already");
      return jsonResponse(
        {
          success: false,
          error: isRateLimited
            ? "Too many OTP requests. Please wait a minute before trying again."
            : errMsg,
        },
        isRateLimited ? 429 : 502
      );
    }

    const challengeToken = await signOtpChallenge(normalized.e164, verificationId);
    const timeoutSeconds = Number(data.timeout ?? 60) || 60;

    return jsonResponse({
      success: true,
      phone: normalized.e164,
      verificationId,
      challengeToken,
      timeout: timeoutSeconds,
    });
  } catch (err: unknown) {
    const msg = err instanceof Error ? err.message : String(err);
    console.error("[send-sms-otp] Fatal error:", msg);
    return jsonResponse({ success: false, error: msg }, 500);
  }
});
