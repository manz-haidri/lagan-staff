-- Covers mobile submissions, administrative decisions and direct status updates.
CREATE FUNCTION public.require_business_verification_proof()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NEW.verification_status IN ('pending', 'under_review', 'verified') THEN
    PERFORM 1
    FROM public.business_verification_documents AS proof
    JOIN storage.objects AS object
      ON object.bucket_id = 'business-documents' AND object.name = proof.storage_path
    WHERE proof.business_id = NEW.id
      AND split_part(proof.storage_path, '/', 1) = NEW.id::text
      AND (object.metadata->>'size')::bigint > 0
    LIMIT 1
    FOR SHARE OF proof, object;

    IF NOT FOUND THEN
      RAISE EXCEPTION 'Upload at least one business proof before verification.'
        USING ERRCODE = '23514';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.require_business_verification_proof() FROM PUBLIC;

CREATE TRIGGER require_business_verification_proof
BEFORE INSERT OR UPDATE OF verification_status ON public.businesses
FOR EACH ROW EXECUTE FUNCTION public.require_business_verification_proof();

-- Owners can remove evidence while editing a draft or a rejected application.
CREATE POLICY business_proof_delete_while_editable
ON public.business_verification_documents AS RESTRICTIVE FOR DELETE TO authenticated
USING (EXISTS (
  SELECT 1 FROM public.businesses AS b
  WHERE b.id = business_id AND b.verification_status IN ('draft', 'rejected')
));

CREATE POLICY business_proof_file_delete_while_editable
ON storage.objects AS RESTRICTIVE FOR DELETE TO authenticated
USING (bucket_id <> 'business-documents' OR EXISTS (
  SELECT 1 FROM public.businesses AS b
  WHERE b.id::text = split_part(storage.objects.name, '/', 1) AND b.verification_status IN ('draft', 'rejected')
));
