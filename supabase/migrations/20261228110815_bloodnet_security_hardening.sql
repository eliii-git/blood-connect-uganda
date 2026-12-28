-- BloodNet+ security hardening (phase 1)
-- Apply only after reviewing this migration and testing in a non-production Supabase project.

-- Profile and donor self-registration must not allow approval-state assignment.
DROP POLICY IF EXISTS "own profile insert" ON public.profiles;
CREATE POLICY "own pending profile insert"
ON public.profiles FOR INSERT TO authenticated
WITH CHECK (auth.uid() = id AND status = 'pending');

DROP POLICY IF EXISTS "donor self insert" ON public.donors;
CREATE POLICY "donor self pending insert"
ON public.donors FOR INSERT TO authenticated
WITH CHECK (auth.uid() = user_id AND status = 'pending');

-- Facilities: remove anonymous full-row access (including private licence document URLs).
REVOKE SELECT ON public.hospitals, public.blood_banks FROM anon;
GRANT SELECT ON public.hospitals, public.blood_banks TO authenticated;

DROP POLICY IF EXISTS "hospitals public read" ON public.hospitals;
DROP POLICY IF EXISTS "banks public read" ON public.blood_banks;
CREATE POLICY "approved facilities or owner/admin read hospitals"
ON public.hospitals FOR SELECT TO authenticated
USING (
  status = 'approved'
  OR owner_id = auth.uid()
  OR public.has_role(auth.uid(), 'admin'::public.app_role)
);
CREATE POLICY "approved facilities or owner/admin read blood banks"
ON public.blood_banks FOR SELECT TO authenticated
USING (
  status = 'approved'
  OR owner_id = auth.uid()
  OR public.has_role(auth.uid(), 'admin'::public.app_role)
);

DROP POLICY IF EXISTS "hospital owner insert" ON public.hospitals;
CREATE POLICY "verified hospital role creates pending facility"
ON public.hospitals FOR INSERT TO authenticated
WITH CHECK (
  owner_id = auth.uid()
  AND status = 'pending'
  AND public.has_role(auth.uid(), 'hospital'::public.app_role)
);
DROP POLICY IF EXISTS "bank owner insert" ON public.blood_banks;
CREATE POLICY "verified bank role creates pending facility"
ON public.blood_banks FOR INSERT TO authenticated
WITH CHECK (
  owner_id = auth.uid()
  AND status = 'pending'
  AND public.has_role(auth.uid(), 'blood_bank'::public.app_role)
);

-- Donor table: only the donor and administrators can read the full record.
-- Approved facilities use the restricted directory function below.
REVOKE SELECT ON public.donors FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.donors TO authenticated;
DROP POLICY IF EXISTS "donors readable to staff" ON public.donors;
CREATE POLICY "donors read own or admin"
ON public.donors FOR SELECT TO authenticated
USING (
  user_id = auth.uid()
  OR public.has_role(auth.uid(), 'admin'::public.app_role)
);

CREATE OR REPLACE FUNCTION public.get_donor_directory()
RETURNS TABLE (
  id uuid,
  full_name text,
  blood_type public.blood_type,
  district text,
  city text,
  phone text,
  latitude double precision,
  longitude double precision,
  is_available boolean,
  last_donation_date date,
  total_donations integer
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
BEGIN
  IF auth.uid() IS NULL OR NOT (
    public.has_role(auth.uid(), 'admin'::public.app_role)
    OR EXISTS (
      SELECT 1 FROM public.hospitals h
      WHERE h.owner_id = auth.uid() AND h.status = 'approved'
    )
    OR EXISTS (
      SELECT 1 FROM public.blood_banks b
      WHERE b.owner_id = auth.uid() AND b.status = 'approved'
    )
  ) THEN
    RAISE EXCEPTION 'Only approved facilities may access the donor directory';
  END IF;

  RETURN QUERY
  SELECT d.id, d.full_name, d.blood_type, d.district, d.city, d.phone,
         d.latitude, d.longitude, d.is_available, d.last_donation_date,
         d.total_donations
  FROM public.donors d
  WHERE d.status = 'approved'
  ORDER BY d.total_donations DESC
  LIMIT 300;
END;
$$;
REVOKE ALL ON FUNCTION public.get_donor_directory() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_donor_directory() TO authenticated;

-- Only approved facilities may create or update their own emergency requests.


DROP POLICY IF EXISTS "hospital create emergency" ON public.emergency_requests;
CREATE POLICY "approved hospital creates own emergency"
ON public.emergency_requests FOR INSERT TO authenticated
WITH CHECK (
  created_by = auth.uid()
  AND EXISTS (
    SELECT 1 FROM public.hospitals h
    WHERE h.id = hospital_id
      AND h.owner_id = auth.uid()
      AND h.status = 'approved'
  )
  AND public.has_role(auth.uid(), 'hospital'::public.app_role)
);

DROP POLICY IF EXISTS "hospital update emergency" ON public.emergency_requests;
CREATE POLICY "request owner or admin updates emergency"
ON public.emergency_requests FOR UPDATE TO authenticated
USING (
  created_by = auth.uid()
  OR public.has_role(auth.uid(), 'admin'::public.app_role)
)
WITH CHECK (
  public.has_role(auth.uid(), 'admin'::public.app_role)
  OR (
    created_by = auth.uid()
    AND EXISTS (
      SELECT 1 FROM public.hospitals h
      WHERE h.id = hospital_id
        AND h.owner_id = auth.uid()
        AND h.status = 'approved'
    )
  )
);

DROP POLICY IF EXISTS "hospital delete emergency" ON public.emergency_requests;
CREATE POLICY "request owner or admin deletes emergency"
ON public.emergency_requests FOR DELETE TO authenticated
USING (
  created_by = auth.uid()
  OR public.has_role(auth.uid(), 'admin'::public.app_role)
);

-- Emergency responses must represent the authenticated donor or approved bank.
DROP POLICY IF EXISTS "responses insert" ON public.emergency_responses;
CREATE POLICY "verified responder creates own response"
ON public.emergency_responses FOR INSERT TO authenticated
WITH CHECK (
  responder_user_id = auth.uid()
  AND (
    (
      donor_id IS NOT NULL
      AND blood_bank_id IS NULL
      AND EXISTS (
        SELECT 1 FROM public.donors d
        WHERE d.id = donor_id AND d.user_id = auth.uid() AND d.status = 'approved'
      )
    )
    OR
    (
      blood_bank_id IS NOT NULL
      AND donor_id IS NULL
      AND EXISTS (
        SELECT 1 FROM public.blood_banks b
        WHERE b.id = blood_bank_id AND b.owner_id = auth.uid() AND b.status = 'approved'
      )
    )
  )
  AND EXISTS (
    SELECT 1
    FROM public.emergency_requests er
    JOIN public.hospitals h ON h.id = er.hospital_id
    WHERE er.id = request_id
      AND er.status IN ('open', 'partially_fulfilled')
      AND h.status = 'approved'
  )
);

CREATE OR REPLACE FUNCTION public.prevent_response_identity_change()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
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
$$;
DROP TRIGGER IF EXISTS emergency_response_identity_guard ON public.emergency_responses;
CREATE TRIGGER emergency_response_identity_guard
BEFORE UPDATE ON public.emergency_responses
FOR EACH ROW EXECUTE FUNCTION public.prevent_response_identity_change();
REVOKE ALL ON FUNCTION public.prevent_response_identity_change() FROM PUBLIC, anon, authenticated;

-- Notifications and audit records are written only by trusted server-side code.
DROP POLICY IF EXISTS "notif insert" ON public.notifications;
REVOKE INSERT ON public.notifications FROM PUBLIC, anon, authenticated;
DROP POLICY IF EXISTS "notif update own" ON public.notifications;
CREATE POLICY "notif update own"
ON public.notifications FOR UPDATE TO authenticated
USING (auth.uid() = user_id)
WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "audit insert" ON public.audit_logs;
REVOKE INSERT, UPDATE, DELETE ON public.audit_logs FROM PUBLIC, anon, authenticated;

-- A participant may edit only messages they sent.
DROP POLICY IF EXISTS "msg update" ON public.messages;
CREATE POLICY "sender updates own message"
ON public.messages FOR UPDATE TO authenticated
USING (sender_id = auth.uid() AND public.is_chat_participant(chat_id, auth.uid()))
WITH CHECK (sender_id = auth.uid() AND public.is_chat_participant(chat_id, auth.uid()));

-- Keep this trigger helper inaccessible to API roles.
REVOKE ALL ON FUNCTION public.prevent_response_identity_change() FROM PUBLIC, anon, authenticated;


-- Prevent authenticated users from using the role helper to enumerate other users' roles.
CREATE OR REPLACE FUNCTION public.has_role(_user_id uuid, _role public.app_role)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
  SELECT CASE
    WHEN _user_id IS NULL THEN false
    WHEN _user_id <> auth.uid()
      AND NOT EXISTS (
        SELECT 1 FROM public.user_roles
        WHERE user_id = auth.uid() AND role = 'admin'::public.app_role
      ) THEN false
    ELSE EXISTS (
      SELECT 1 FROM public.user_roles
      WHERE user_id = _user_id AND role = _role
    )
  END;
$$;
REVOKE ALL ON FUNCTION public.has_role(uuid, public.app_role) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.has_role(uuid, public.app_role) TO authenticated, service_role;

-- Chat membership helper must not disclose another user's membership to ordinary users.
CREATE OR REPLACE FUNCTION public.is_chat_participant(_chat_id uuid, _user_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
  SELECT CASE
    WHEN _user_id IS NULL THEN false
    WHEN _user_id <> auth.uid()
      AND NOT EXISTS (
        SELECT 1 FROM public.user_roles
        WHERE user_id = auth.uid() AND role = 'admin'::public.app_role
      ) THEN false
    ELSE EXISTS (
      SELECT 1 FROM public.chat_participants
      WHERE chat_id = _chat_id AND user_id = _user_id
    )
  END;
$$;
REVOKE ALL ON FUNCTION public.is_chat_participant(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_chat_participant(uuid, uuid) TO authenticated, service_role;

-- Remove the original permissive policy before installing the restricted policy.
DROP POLICY IF EXISTS "emergencies readable" ON public.emergency_requests;
-- Non-owner participants see only active requests, not historical/closed requests.
DROP POLICY IF EXISTS "emergencies visible to authorised participants" ON public.emergency_requests;
CREATE POLICY "emergencies visible to authorised participants"
ON public.emergency_requests FOR SELECT TO authenticated
USING (
  created_by = auth.uid()
  OR public.has_role(auth.uid(), 'admin'::public.app_role)
  OR (
    status IN ('open', 'partially_fulfilled')
    AND (
      EXISTS (
        SELECT 1 FROM public.donors d
        WHERE d.user_id = auth.uid() AND d.status = 'approved'
      )
      OR EXISTS (
        SELECT 1 FROM public.hospitals h
        WHERE h.owner_id = auth.uid() AND h.status = 'approved'
      )
      OR EXISTS (
        SELECT 1 FROM public.blood_banks b
        WHERE b.owner_id = auth.uid() AND b.status = 'approved'
      )
    )
    AND EXISTS (
      SELECT 1 FROM public.hospitals h
      WHERE h.id = emergency_requests.hospital_id AND h.status = 'approved'
    )
  )
);

-- Donors and profile owners cannot approve themselves by changing a status field.
CREATE OR REPLACE FUNCTION public.prevent_self_approval()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
BEGIN
  IF auth.uid() IS NOT NULL
     AND NOT public.has_role(auth.uid(), 'admin'::public.app_role)
     AND NEW.status IS DISTINCT FROM OLD.status THEN
    RAISE EXCEPTION 'Only administrators can change account approval status';
  END IF;
  RETURN NEW;
END;
$$;
DROP TRIGGER IF EXISTS profiles_status_admin_only ON public.profiles;
CREATE TRIGGER profiles_status_admin_only
BEFORE UPDATE ON public.profiles
FOR EACH ROW EXECUTE FUNCTION public.prevent_self_approval();
DROP TRIGGER IF EXISTS donors_status_admin_only ON public.donors;
CREATE TRIGGER donors_status_admin_only
BEFORE UPDATE ON public.donors
FOR EACH ROW EXECUTE FUNCTION public.prevent_self_approval();
REVOKE ALL ON FUNCTION public.prevent_self_approval() FROM PUBLIC, anon, authenticated;


-- Emergency feed: expose operational fields only; keep patient-condition details private.
CREATE OR REPLACE FUNCTION public.get_emergency_feed()
RETURNS TABLE (
  id uuid,
  blood_type public.blood_type,
  units_needed integer,
  units_received integer,
  urgency public.urgency_level,
  status public.request_status,
  needed_by timestamptz,
  created_at timestamptz,
  is_mine boolean,
  hospital_name text,
  hospital_district text,
  hospital_phone text
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
BEGIN
  IF auth.uid() IS NULL OR NOT (
    public.has_role(auth.uid(), 'admin'::public.app_role)
    OR EXISTS (
      SELECT 1 FROM public.donors d
      WHERE d.user_id = auth.uid() AND d.status = 'approved'
    )
    OR EXISTS (
      SELECT 1 FROM public.hospitals h
      WHERE h.owner_id = auth.uid() AND h.status = 'approved'
    )
    OR EXISTS (
      SELECT 1 FROM public.blood_banks b
      WHERE b.owner_id = auth.uid() AND b.status = 'approved'
    )
  ) THEN
    RAISE EXCEPTION 'An approved BloodNet+ account is required to view emergency requests';
  END IF;

  RETURN QUERY
  SELECT er.id, er.blood_type, er.units_needed, er.units_received,
         er.urgency, er.status, er.needed_by, er.created_at,
         COALESCE(er.created_by = auth.uid(), false), h.name, h.district, h.phone
  FROM public.emergency_requests er
  LEFT JOIN public.hospitals h ON h.id = er.hospital_id
  WHERE public.has_role(auth.uid(), 'admin'::public.app_role)
     OR (er.status IN ('open', 'partially_fulfilled') AND h.status = 'approved')
     OR er.created_by = auth.uid()
     OR EXISTS (
       SELECT 1 FROM public.emergency_responses resp
       WHERE resp.request_id = er.id AND resp.responder_user_id = auth.uid()
     )
  ORDER BY er.created_at DESC;
END;
$$;
REVOKE ALL ON FUNCTION public.get_emergency_feed() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_emergency_feed() TO authenticated;

CREATE OR REPLACE FUNCTION public.get_emergency_private_details(_request_id uuid)
RETURNS TABLE (patient_condition text, notes text)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
BEGIN
  IF auth.uid() IS NULL OR NOT EXISTS (
    SELECT 1 FROM public.emergency_requests er
    WHERE er.id = _request_id
      AND (
        er.created_by = auth.uid()
        OR public.has_role(auth.uid(), 'admin'::public.app_role)
      )
  ) THEN
    RAISE EXCEPTION 'You are not authorised to view these emergency details';
  END IF;

  RETURN QUERY
  SELECT er.patient_condition, er.notes
  FROM public.emergency_requests er
  WHERE er.id = _request_id;
END;
$$;
REVOKE ALL ON FUNCTION public.get_emergency_private_details(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_emergency_private_details(uuid) TO authenticated;

-- Do not expose patient_condition or notes through direct table reads.
REVOKE SELECT ON public.emergency_requests FROM PUBLIC, anon, authenticated;
GRANT SELECT (
  id, hospital_id, created_by, blood_type, units_needed, units_received,
  urgency, status, needed_by, created_at, updated_at
) ON public.emergency_requests TO authenticated;
REVOKE INSERT, UPDATE, DELETE ON public.emergency_requests FROM authenticated;
GRANT UPDATE (status) ON public.emergency_requests TO authenticated;


-- Aggregated dashboard figures avoid granting broad donor-table read access.
CREATE OR REPLACE FUNCTION public.get_dashboard_stats()
RETURNS TABLE (
  open_emergencies bigint,
  registered_donors bigint,
  blood_banks bigint,
  total_units bigint
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
  SELECT
    (SELECT count(*) FROM public.emergency_requests er WHERE er.status = 'open'),
    (SELECT count(*) FROM public.donors d WHERE d.status = 'approved'),
    (SELECT count(*) FROM public.blood_banks b WHERE b.status = 'approved'),
    (SELECT COALESCE(sum(bi.units), 0)::bigint FROM public.blood_inventory bi);
$$;
REVOKE ALL ON FUNCTION public.get_dashboard_stats() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_dashboard_stats() TO authenticated;


-- Facility licence-document URLs are not part of the general authenticated directory.
REVOKE SELECT ON public.hospitals, public.blood_banks FROM PUBLIC, anon, authenticated;
GRANT SELECT (
  id, owner_id, name, district, city, address, phone, email,
  latitude, longitude, status, created_at, updated_at
) ON public.hospitals TO authenticated;
GRANT SELECT (
  id, owner_id, name, district, city, address, phone, email,
  latitude, longitude, status, created_at, updated_at
) ON public.blood_banks TO authenticated;


-- The client now polls the restricted RPC feed; do not stream full emergency rows
-- (which include private patient fields) through Postgres Changes.
ALTER PUBLICATION supabase_realtime DROP TABLE public.emergency_requests;


-- Preserve appointment visibility after restricting direct donor-record reads.
CREATE OR REPLACE FUNCTION public.get_my_appointments()
RETURNS TABLE (
  id uuid,
  scheduled_at timestamptz,
  status public.appointment_status,
  created_at timestamptz,
  hospital_name text,
  hospital_district text,
  donor_name text,
  donor_blood_type public.blood_type
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication is required';
  END IF;

  RETURN QUERY
  SELECT a.id, a.scheduled_at, a.status, a.created_at,
         h.name, h.district, d.full_name, d.blood_type
  FROM public.appointments a
  LEFT JOIN public.hospitals h ON h.id = a.hospital_id
  LEFT JOIN public.donors d ON d.id = a.donor_id
  LEFT JOIN public.blood_banks b ON b.id = a.blood_bank_id
  WHERE a.donor_user_id = auth.uid()
     OR (h.owner_id = auth.uid() AND h.status = 'approved')
     OR (b.owner_id = auth.uid() AND b.status = 'approved')
     OR public.has_role(auth.uid(), 'admin'::public.app_role)
  ORDER BY a.scheduled_at ASC;
END;
$$;
REVOKE ALL ON FUNCTION public.get_my_appointments() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_my_appointments() TO authenticated;

DROP POLICY IF EXISTS "appointments insert" ON public.appointments;
CREATE POLICY "donor books at approved hospital"
ON public.appointments FOR INSERT TO authenticated
WITH CHECK (
  donor_user_id = auth.uid()
  AND blood_bank_id IS NULL
  AND EXISTS (
    SELECT 1 FROM public.donors d
    WHERE d.id = donor_id AND d.user_id = auth.uid() AND d.status = 'approved'
  )
  AND public.has_role(auth.uid(), 'donor'::public.app_role)
  AND status = 'scheduled'
  AND EXISTS (
    SELECT 1 FROM public.hospitals h
    WHERE h.id = hospital_id AND h.status = 'approved'
  )
);

CREATE OR REPLACE FUNCTION public.guard_appointment_updates()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
DECLARE
  is_admin boolean;
  is_facility_owner boolean;
BEGIN
  IF auth.uid() IS NULL THEN
    RETURN NEW;
  END IF;

  is_admin := public.has_role(auth.uid(), 'admin'::public.app_role);
  IF is_admin THEN
    RETURN NEW;
  END IF;

  IF NEW.donor_id IS DISTINCT FROM OLD.donor_id
     OR NEW.donor_user_id IS DISTINCT FROM OLD.donor_user_id
     OR NEW.hospital_id IS DISTINCT FROM OLD.hospital_id
     OR NEW.blood_bank_id IS DISTINCT FROM OLD.blood_bank_id
     OR NEW.scheduled_at IS DISTINCT FROM OLD.scheduled_at
     OR NEW.notes IS DISTINCT FROM OLD.notes THEN
    RAISE EXCEPTION 'Appointment identity and details cannot be changed directly';
  END IF;

  SELECT EXISTS (
    SELECT 1 FROM public.hospitals h
    WHERE h.id = OLD.hospital_id AND h.owner_id = auth.uid() AND h.status = 'approved'
  ) OR EXISTS (
    SELECT 1 FROM public.blood_banks b
    WHERE b.id = OLD.blood_bank_id AND b.owner_id = auth.uid() AND b.status = 'approved'
  ) INTO is_facility_owner;

  IF OLD.donor_user_id = auth.uid() AND NEW.status = 'cancelled' THEN
    RETURN NEW;
  END IF;

  IF is_facility_owner AND NEW.status IN ('approved', 'rejected', 'rescheduled') THEN
    RETURN NEW;
  END IF;

  RAISE EXCEPTION 'You are not authorised to make this appointment change';
END;
$$;
DROP TRIGGER IF EXISTS appointments_update_guard ON public.appointments;
CREATE TRIGGER appointments_update_guard
BEFORE UPDATE ON public.appointments
FOR EACH ROW EXECUTE FUNCTION public.guard_appointment_updates();
REVOKE ALL ON FUNCTION public.guard_appointment_updates() FROM PUBLIC, anon, authenticated;


DROP POLICY IF EXISTS "appointments read" ON public.appointments;
CREATE POLICY "appointment participants read"
ON public.appointments FOR SELECT TO authenticated
USING (
  donor_user_id = auth.uid()
  OR public.has_role(auth.uid(), 'admin'::public.app_role)
  OR EXISTS (
    SELECT 1 FROM public.hospitals h
    WHERE h.id = hospital_id AND h.owner_id = auth.uid() AND h.status = 'approved'
  )
  OR EXISTS (
    SELECT 1 FROM public.blood_banks b
    WHERE b.id = blood_bank_id AND b.owner_id = auth.uid() AND b.status = 'approved'
  )
);

DROP POLICY IF EXISTS "appointments update" ON public.appointments;
CREATE POLICY "appointment participants update"
ON public.appointments FOR UPDATE TO authenticated
USING (
  donor_user_id = auth.uid()
  OR public.has_role(auth.uid(), 'admin'::public.app_role)
  OR EXISTS (
    SELECT 1 FROM public.hospitals h
    WHERE h.id = hospital_id AND h.owner_id = auth.uid() AND h.status = 'approved'
  )
  OR EXISTS (
    SELECT 1 FROM public.blood_banks b
    WHERE b.id = blood_bank_id AND b.owner_id = auth.uid() AND b.status = 'approved'
  )
)
WITH CHECK (
  donor_user_id = auth.uid()
  OR public.has_role(auth.uid(), 'admin'::public.app_role)
  OR EXISTS (
    SELECT 1 FROM public.hospitals h
    WHERE h.id = hospital_id AND h.owner_id = auth.uid() AND h.status = 'approved'
  )
  OR EXISTS (
    SELECT 1 FROM public.blood_banks b
    WHERE b.id = blood_bank_id AND b.owner_id = auth.uid() AND b.status = 'approved'
  )
);


-- Only approved blood banks may add or change inventory records.
DROP POLICY IF EXISTS "inventory owner write" ON public.blood_inventory;
CREATE POLICY "approved inventory owner write"
ON public.blood_inventory FOR ALL TO authenticated
USING (
  public.has_role(auth.uid(), 'admin'::public.app_role)
  OR EXISTS (
    SELECT 1 FROM public.blood_banks b
    WHERE b.id = blood_bank_id AND b.owner_id = auth.uid() AND b.status = 'approved'
  )
)
WITH CHECK (
  public.has_role(auth.uid(), 'admin'::public.app_role)
  OR EXISTS (
    SELECT 1 FROM public.blood_banks b
    WHERE b.id = blood_bank_id AND b.owner_id = auth.uid() AND b.status = 'approved'
  )
);


-- Appointment notes are not part of the shared appointment feed.
REVOKE SELECT ON public.appointments FROM PUBLIC, anon, authenticated;
GRANT SELECT (id) ON public.appointments TO authenticated;


-- Until chat creation is implemented through a trusted emergency workflow,
-- ordinary clients must not create chats or invite arbitrary accounts.
DROP POLICY IF EXISTS "chats insert" ON public.chats;
DROP POLICY IF EXISTS "cp insert" ON public.chat_participants;
