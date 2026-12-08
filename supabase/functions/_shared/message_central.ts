export const corsHeaders: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

export function jsonResponse(body: Record<string, unknown>, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      ...corsHeaders,
      "Content-Type": "application/json",
    },
  });
}

export interface NormalizedIndianPhone {
  tenDigit: string;
  e164: string;
}

/**
 * Normalizes an Indian mobile number (10 digits starting with 6-9, with optional +91/91 prefix).
 */
export function normalizeIndianPhone(rawPhone: string): NormalizedIndianPhone | null {
  let digits = rawPhone.replace(/\D/g, "");
  if (digits.length === 12 && digits.startsWith("91")) {
    digits = digits.slice(2);
  } else if (digits.length === 11 && digits.startsWith("0")) {
    digits = digits.slice(1);
  }

  if (!/^[6-9]\d{9}$/.test(digits)) {
    return null;
  }

  return {
    tenDigit: digits,
    e164: `+91${digits}`,
  };
}

let cachedToken: { value: string; expiresAt: number } | null = null;

function encodeBase64Utf8(value: string): string {
  const bytes = new TextEncoder().encode(value);
  let binary = "";
  bytes.forEach((b) => (binary += String.fromCharCode(b)));
  return btoa(binary);
}

function resolveBase64Key(): string {
  const key = Deno.env.get("MESSAGE_CENTRAL_KEY")?.trim();
  if (key) return key;

  const rawPassword = Deno.env.get("MESSAGE_CENTRAL_PASSWORD")?.trim();
  if (rawPassword) return encodeBase64Utf8(rawPassword);

  return "";
}

/**
 * Returns a Message Central VerifyNow authToken.
 * Prefers refreshing via customerId + key when available; falls back to static MESSAGE_CENTRAL_AUTH_TOKEN.
 */
export async function getMessageCentralAuthToken(forceRefresh = false): Promise<string> {
  const customerId = Deno.env.get("MESSAGE_CENTRAL_CUSTOMER_ID")?.trim() || "";
  const staticToken = Deno.env.get("MESSAGE_CENTRAL_AUTH_TOKEN")?.trim() || "";
  const email = Deno.env.get("MESSAGE_CENTRAL_EMAIL")?.trim() || "";
  const encodedKey = resolveBase64Key();

  if (!forceRefresh && cachedToken && Date.now() < cachedToken.expiresAt) {
    return cachedToken.value;
  }

  if (!forceRefresh && staticToken && !encodedKey) {
    return staticToken;
  }

  if (customerId && encodedKey) {
    const tokenUrl = new URL("https://cpaas.messagecentral.com/auth/v1/authentication/token");
    tokenUrl.searchParams.set("customerId", customerId);
    tokenUrl.searchParams.set("key", encodedKey);
    tokenUrl.searchParams.set("scope", "NEW");
    tokenUrl.searchParams.set("country", "91");
    if (email) tokenUrl.searchParams.set("email", email);

    const res = await fetch(tokenUrl.toString(), { method: "GET" });
    const data = await res.json().catch(() => ({}));

    if (!res.ok || !data?.token) {
      if (staticToken) return staticToken;
      const errDetail = data?.message || data?.error || data?.errorMessage || "Unknown error";
      throw new Error(
        `Message Central token generation failed (${res.status}): ${errDetail}`
      );
    }

    // Cache for 50 minutes (tokens typically live longer, refreshed automatically on 401)
    cachedToken = {
      value: String(data.token),
      expiresAt: Date.now() + 50 * 60 * 1000,
    };
    return cachedToken.value;
  }

  if (staticToken) {
    return staticToken;
  }

  throw new Error(
    "Message Central credentials missing. Set MESSAGE_CENTRAL_CUSTOMER_ID and MESSAGE_CENTRAL_AUTH_TOKEN (or MESSAGE_CENTRAL_KEY)."
  );
}

/**
 * Calls Message Central API with automatic one-time token refresh on HTTP 401.
 */
export async function fetchMessageCentral(
  url: string,
  init: RequestInit
): Promise<{ status: number; json: Record<string, unknown> }> {
  let token = await getMessageCentralAuthToken(false);

  const run = async (authToken: string) => {
    const headers = new Headers(init.headers || {});
    headers.set("authToken", authToken);
    const res = await fetch(url, { ...init, headers });
    const json = (await res.json().catch(() => ({}))) as Record<string, unknown>;
    return { status: res.status, json };
  };

  let result = await run(token);
  if (result.status === 401) {
    cachedToken = null;
    token = await getMessageCentralAuthToken(true);
    result = await run(token);
  }

  return result;
}

function toBase64Url(bytes: Uint8Array): string {
  let binary = "";
  bytes.forEach((b) => (binary += String.fromCharCode(b)));
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

function fromBase64Url(str: string): Uint8Array {
  const padded = str.replace(/-/g, "+").replace(/_/g, "/") + "=".repeat((4 - (str.length % 4)) % 4);
  const binary = atob(padded);
  return Uint8Array.from(binary, (c) => c.charCodeAt(0));
}

async function getHmacKey(): Promise<CryptoKey> {
  const secret =
    Deno.env.get("OTP_CHALLENGE_SECRET")?.trim() ||
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")?.trim() ||
    "";
  if (!secret) {
    throw new Error("Missing signing secret for OTP challenge verification.");
  }
  return crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(secret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign", "verify"]
  );
}

export interface OtpChallengePayload {
  phone: string;
  verificationId: string;
  exp: number;
}

/**
 * Creates a signed, short-lived challenge token binding phone + Message Central verificationId.
 */
export async function signOtpChallenge(
  phone: string,
  verificationId: string,
  ttlSeconds = 600
): Promise<string> {
  const payload: OtpChallengePayload = {
    phone,
    verificationId,
    exp: Date.now() + ttlSeconds * 1000,
  };
  const encodedPayload = toBase64Url(new TextEncoder().encode(JSON.stringify(payload)));
  const key = await getHmacKey();
  const sig = await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(encodedPayload));
  return `${encodedPayload}.${toBase64Url(new Uint8Array(sig))}`;
}

/**
 * Verifies the signed challenge token and checks phone, verificationId, and expiry.
 */
export async function verifyOtpChallenge(
  token: string,
  expectedPhone: string,
  expectedVerificationId: string
): Promise<boolean> {
  const parts = token.split(".");
  if (parts.length !== 2) return false;

  const [encodedPayload, encodedSig] = parts;
  if (!encodedPayload || !encodedSig) return false;

  try {
    const key = await getHmacKey();
    const isValidSig = await crypto.subtle.verify(
      "HMAC",
      key,
      fromBase64Url(encodedSig),
      new TextEncoder().encode(encodedPayload)
    );
    if (!isValidSig) return false;

    const payloadJson = new TextDecoder().decode(fromBase64Url(encodedPayload));
    const payload = JSON.parse(payloadJson) as OtpChallengePayload;

    if (Date.now() > payload.exp) return false;
    if (payload.phone !== expectedPhone) return false;
    if (payload.verificationId !== expectedVerificationId) return false;

    return true;
  } catch {
    return false;
  }
}
