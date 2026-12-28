GRANT SELECT (
  id, owner_id, name, district, city, address, phone, email,
  latitude, longitude, status, created_at, updated_at
) ON public.hospitals TO authenticated;
GRANT SELECT (
  id, owner_id, name, district, city, address, phone, email,
  latitude, longitude, status, created_at, updated_at
) ON public.blood_banks TO authenticated;
