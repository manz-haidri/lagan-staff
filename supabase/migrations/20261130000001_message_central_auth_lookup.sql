-- ==============================================================================
-- LAGANSTAFF MIGRATION: Service-role Auth User Lookup for Message Central OTP
-- Migration: 20261130000001_message_central_auth_lookup.sql
-- Purpose:
--   Allows the `verify-sms-otp` Edge Function (running with service_role) to
--   resolve an existing auth.users row by Indian phone number in O(1) time
--   without listing all users.
-- ==============================================================================

CREATE OR REPLACE FUNCTION public.find_auth_user_for_phone(p_phone TEXT)
RETURNS TABLE (
  id UUID,
  phone TEXT,
  email TEXT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = auth, public, pg_temp
AS $$
DECLARE
  v_digits TEXT;
  v_ten_digit TEXT;
  v_e164 TEXT;
BEGIN
  v_digits := regexp_replace(COALESCE(p_phone, ''), '\D', '', 'g');
  IF length(v_digits) >= 10 THEN
    v_ten_digit := right(v_digits, 10);
  ELSE
    RETURN;
  END IF;
  v_e164 := '+91' || v_ten_digit;

  RETURN QUERY
  SELECT
    u.id,
    u.phone::TEXT,
    u.email::TEXT
  FROM auth.users u
  WHERE u.deleted_at IS NULL
    AND (
      u.phone = v_e164
      OR u.phone = '91' || v_ten_digit
      OR u.phone = v_ten_digit
      OR u.raw_user_meta_data ->> 'phone' = v_e164
      OR u.email = v_ten_digit || '@phone.laganstaff.internal'
      OR u.email = v_ten_digit || '@laganstaff.in'
    )
  ORDER BY
    CASE
      WHEN u.phone = v_e164 THEN 0
      WHEN u.email = v_ten_digit || '@phone.laganstaff.internal' THEN 1
      ELSE 2
    END,
    u.created_at ASC
  LIMIT 1;
END;
$$;

REVOKE ALL ON FUNCTION public.find_auth_user_for_phone(TEXT) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.find_auth_user_for_phone(TEXT) FROM anon;
REVOKE ALL ON FUNCTION public.find_auth_user_for_phone(TEXT) FROM authenticated;
GRANT EXECUTE ON FUNCTION public.find_auth_user_for_phone(TEXT) TO service_role;
