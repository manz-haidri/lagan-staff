import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.39.0";
import {
  corsHeaders,
  fetchMessageCentral,
  jsonResponse,
  normalizeIndianPhone,
  verifyOtpChallenge,
} from "../_shared/message_central.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL") || "";
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") || "";

serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  if (req.method !== "POST") {
    return jsonResponse({ success: false, error: "Method not allowed" }, 405);
  }

  if (!SUPABASE_URL || !SUPABASE_SERVICE_ROLE_KEY) {
    return jsonResponse({ success: false, error: "Server configuration incomplete." }, 500);
  }

  try {
    const body = (await req.json().catch(() => ({}))) as {
      phone?: string;
      otp?: string;
      verificationId?: string;
      challengeToken?: string;
    };

    const normalized = normalizeIndianPhone(String(body.phone || ""));
    if (!normalized) {
      return jsonResponse({ success: false, error: "Invalid mobile number." }, 400);
    }

    const otp = String(body.otp || "").trim();
    if (!/^\d{4}$/.test(otp)) {
      return jsonResponse({ success: false, error: "Please enter a valid 4-digit OTP." }, 400);
    }

    const verificationId = String(body.verificationId || "").trim();
    const challengeToken = String(body.challengeToken || "").trim();
    if (!verificationId || !challengeToken) {
      return jsonResponse(
        { success: false, error: "OTP session expired. Please request a new OTP." },
        400
      );
    }

    const challengeValid = await verifyOtpChallenge(
      challengeToken,
      normalized.e164,
      verificationId
    );
    if (!challengeValid) {
      return jsonResponse(
        { success: false, error: "OTP session invalid or expired. Please request a new OTP." },
        401
      );
    }

    // 1. Validate OTP with Message Central VerifyNow
    const validateUrl = new URL("https://cpaas.messagecentral.com/verification/v3/validateOtp");
    validateUrl.searchParams.set("verificationId", verificationId);
    validateUrl.searchParams.set("code", otp);

    const { status, json } = await fetchMessageCentral(validateUrl.toString(), {
      method: "GET",
    });

    const data = (json.data || {}) as Record<string, unknown>;
    const responseCode = Number(json.responseCode ?? data.responseCode ?? status);
    const verificationStatus = String(data.verificationStatus || "");
    const returnedMobile = data.mobileNumber ? String(data.mobileNumber).replace(/\D/g, "") : "";

    if (
      status < 200 ||
      status >= 300 ||
      responseCode !== 200 ||
      verificationStatus !== "VERIFICATION_COMPLETED"
    ) {
      const errMsg = String(
        data.errorMessage || json.message || "Invalid or expired OTP."
      );
      const isExpired =
        verificationStatus === "VERIFICATION_EXPIRED" ||
        errMsg.toLowerCase().includes("expired");
      return jsonResponse(
        {
          success: false,
          error: isExpired ? "OTP has expired. Please resend a new OTP." : "Invalid OTP. Please check and try again.",
        },
        401
      );
    }

    if (returnedMobile && !returnedMobile.endsWith(normalized.tenDigit)) {
      return jsonResponse(
        { success: false, error: "Phone number mismatch during verification." },
        401
      );
    }

    // 2. Find or create Supabase Auth user and issue a real session token
    const supabaseAdmin = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, {
      auth: { autoRefreshToken: false, persistSession: false },
    });

    const internalEmail = `${normalized.tenDigit}@phone.laganstaff.internal`;
    let targetEmail = internalEmail;

    const { data: matchedUsers, error: lookupError } = await supabaseAdmin.rpc(
      "find_auth_user_for_phone",
      { p_phone: normalized.e164 }
    );

    if (lookupError) {
      console.error("[verify-sms-otp] User lookup error:", lookupError);
      return jsonResponse({ success: false, error: "Failed to resolve user account." }, 500);
    }

    const existingUser = Array.isArray(matchedUsers) && matchedUsers.length > 0
      ? (matchedUsers[0] as { id: string; phone?: string | null; email?: string | null })
      : null;

    if (existingUser) {
      targetEmail = existingUser.email || internalEmail;
      const needsPhoneSync = existingUser.phone !== normalized.e164;
      const needsEmailSync = !existingUser.email;

      if (needsPhoneSync || needsEmailSync) {
        const { error: updateErr } = await supabaseAdmin.auth.admin.updateUserById(
          existingUser.id,
          {
            phone: normalized.e164,
            phone_confirm: true,
            ...(needsEmailSync ? { email: targetEmail, email_confirm: true } : {}),
          }
        );
        if (updateErr) {
          console.error("[verify-sms-otp] updateUserById error:", updateErr);
          return jsonResponse({ success: false, error: "Failed to synchronize user account." }, 500);
        }
      }
    } else {
      const { data: created, error: createErr } = await supabaseAdmin.auth.admin.createUser({
        phone: normalized.e164,
        phone_confirm: true,
        email: internalEmail,
        email_confirm: true,
        user_metadata: {
          phone: normalized.e164,
          auth_provider: "message_central",
        },
      });

      if (createErr || !created.user) {
        console.error("[verify-sms-otp] createUser error:", createErr);
        return jsonResponse({ success: false, error: "Failed to create user account." }, 500);
      }
      targetEmail = created.user.email || internalEmail;
    }

    // 3. Mint a single-use magiclink token_hash so Flutter establishes a real Supabase session
    const { data: linkData, error: linkErr } = await supabaseAdmin.auth.admin.generateLink({
      type: "magiclink",
      email: targetEmail,
    });

    const hashedToken = linkData?.properties?.hashed_token;
    if (linkErr || !hashedToken) {
      console.error("[verify-sms-otp] generateLink error:", linkErr);
      return jsonResponse({ success: false, error: "Failed to issue login session." }, 500);
    }

    return jsonResponse({
      success: true,
      phone: normalized.e164,
      token_hash: hashedToken,
      verification_type: "magiclink",
    });
  } catch (err: unknown) {
    const msg = err instanceof Error ? err.message : String(err);
    console.error("[verify-sms-otp] Fatal error:", msg);
    return jsonResponse({ success: false, error: msg }, 500);
  }
});
