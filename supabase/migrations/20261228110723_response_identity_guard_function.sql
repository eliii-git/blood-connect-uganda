CREATE OR REPLACE FUNCTION public.prevent_response_identity_change()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $function$
BEGIN
  IF NOT (public.has_role(auth.uid(), 'admin'::public.app_role)) AND (
    NEW.request_id IS DISTINCT FROM OLD.request_id
    OR NEW.responder_user_id IS DISTINCT FROM OLD.responder_user_id
    OR NEW.donor_id IS DISTINCT FROM OLD.donor_id
    OR NEW.blood_bank_id IS DISTINCT FROM OLD.blood_bank_id
  ) THEN
    RAISE EXCEPTION 'Response identity and linked records cannot be changed';
  END IF;
  RETURN NEW;
END;
$function$;