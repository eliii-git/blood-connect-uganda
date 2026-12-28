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