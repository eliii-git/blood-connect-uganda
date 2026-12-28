REVOKE ALL PRIVILEGES ON ALL TABLES IN SCHEMA public FROM PUBLIC, anon, authenticated;
REVOKE ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public FROM PUBLIC, anon, authenticated;

GRANT SELECT, INSERT, UPDATE, DELETE ON public.profiles TO authenticated;
GRANT SELECT ON public.user_roles TO authenticated;
GRANT INSERT, UPDATE, DELETE ON public.hospitals, public.blood_banks TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.donors TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.blood_inventory TO authenticated;
GRANT SELECT (id, hospital_id, created_by, blood_type, units_needed, units_received,
              urgency, status, needed_by, created_at, updated_at)
ON public.emergency_requests TO authenticated;
GRANT UPDATE (status) ON public.emergency_requests TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.emergency_responses TO authenticated;
GRANT SELECT (id) ON public.appointments TO authenticated;
GRANT INSERT, UPDATE, DELETE ON public.appointments TO authenticated;
GRANT SELECT, UPDATE, DELETE ON public.notifications TO authenticated;
GRANT SELECT ON public.chats, public.chat_participants TO authenticated;
GRANT SELECT, INSERT, UPDATE ON public.messages TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.ratings, public.bookmarks TO authenticated;
GRANT SELECT ON public.audit_logs TO authenticated;

ALTER DEFAULT PRIVILEGES IN SCHEMA public
  REVOKE ALL ON TABLES FROM PUBLIC, anon, authenticated;
ALTER DEFAULT PRIVILEGES IN SCHEMA public
  REVOKE ALL ON SEQUENCES FROM PUBLIC, anon, authenticated;
ALTER DEFAULT PRIVILEGES IN SCHEMA public
  REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC, anon, authenticated;

REVOKE EXECUTE ON ALL FUNCTIONS IN SCHEMA public FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.has_role(uuid, public.app_role) TO authenticated;
GRANT EXECUTE ON FUNCTION public.is_chat_participant(uuid, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_donor_directory() TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_emergency_feed() TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_emergency_private_details(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_dashboard_stats() TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_my_appointments() TO authenticated;
