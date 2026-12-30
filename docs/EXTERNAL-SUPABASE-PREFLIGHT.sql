-- Run only in the owner-selected external project's SQL Editor.
-- Metadata and aggregate counts only. No DDL, DML, personal rows, or credentials.

SELECT version, name
FROM supabase_migrations.schema_migrations
ORDER BY version;

SELECT c.relname AS table_name, c.relrowsecurity AS rls_enabled,
       c.relforcerowsecurity AS rls_forced
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public' AND c.relkind = 'r'
ORDER BY c.relname;

SELECT table_name, column_name, udt_name, is_nullable, column_default
FROM information_schema.columns
WHERE table_schema = 'public'
ORDER BY table_name, ordinal_position;

SELECT t.typname AS enum_name, e.enumlabel AS enum_value
FROM pg_type t
JOIN pg_enum e ON e.enumtypid = t.oid
JOIN pg_namespace n ON n.oid = t.typnamespace
WHERE n.nspname = 'public'
ORDER BY t.typname, e.enumsortorder;

SELECT c.relname AS table_name, k.conname AS constraint_name,
       pg_get_constraintdef(k.oid) AS definition
FROM pg_constraint k
JOIN pg_class c ON c.oid = k.conrelid
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public'
ORDER BY c.relname, k.conname;

SELECT tablename, policyname, roles, cmd, qual, with_check
FROM pg_policies
WHERE schemaname = 'public'
ORDER BY tablename, policyname;

SELECT table_name, grantee, privilege_type
FROM information_schema.table_privileges
WHERE table_schema = 'public'
  AND grantee IN ('anon', 'authenticated', 'service_role', 'PUBLIC')
ORDER BY table_name, grantee, privilege_type;

SELECT table_name, column_name, grantee, privilege_type
FROM information_schema.column_privileges
WHERE table_schema = 'public'
  AND grantee IN ('anon', 'authenticated', 'service_role', 'PUBLIC')
ORDER BY table_name, column_name, grantee, privilege_type;

SELECT p.proname, pg_get_function_identity_arguments(p.oid) AS arguments,
       pg_get_function_result(p.oid) AS result_type,
       p.prosecdef AS security_definer, p.proconfig AS function_settings,
       has_function_privilege('anon', p.oid, 'EXECUTE') AS anon_executes,
       has_function_privilege('authenticated', p.oid, 'EXECUTE') AS authenticated_executes,
       has_function_privilege('service_role', p.oid, 'EXECUTE') AS service_role_executes
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public' AND p.prokind = 'f'
ORDER BY p.proname, arguments;

SELECT n.nspname AS table_schema, c.relname AS table_name,
       t.tgname AS trigger_name, t.tgenabled AS enabled_mode,
       pg_get_triggerdef(t.oid) AS definition
FROM pg_trigger t
JOIN pg_class c ON c.oid = t.tgrelid
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE NOT t.tgisinternal
  AND (n.nspname = 'public' OR (n.nspname = 'auth' AND c.relname = 'users'))
ORDER BY n.nspname, c.relname, t.tgname;

SELECT pubname, schemaname, tablename
FROM pg_publication_tables
WHERE schemaname = 'public'
ORDER BY pubname, tablename;

SELECT 'auth.users' AS entity, count(*) AS record_count FROM auth.users
UNION ALL SELECT 'profiles', count(*) FROM public.profiles
UNION ALL SELECT 'user_roles', count(*) FROM public.user_roles
UNION ALL SELECT 'donors', count(*) FROM public.donors
UNION ALL SELECT 'hospitals', count(*) FROM public.hospitals
UNION ALL SELECT 'blood_banks', count(*) FROM public.blood_banks
UNION ALL SELECT 'blood_inventory', count(*) FROM public.blood_inventory
UNION ALL SELECT 'emergency_requests', count(*) FROM public.emergency_requests
UNION ALL SELECT 'emergency_responses', count(*) FROM public.emergency_responses
UNION ALL SELECT 'appointments', count(*) FROM public.appointments
UNION ALL SELECT 'notifications', count(*) FROM public.notifications
UNION ALL SELECT 'chats', count(*) FROM public.chats
UNION ALL SELECT 'chat_participants', count(*) FROM public.chat_participants
UNION ALL SELECT 'messages', count(*) FROM public.messages
UNION ALL SELECT 'ratings', count(*) FROM public.ratings
UNION ALL SELECT 'bookmarks', count(*) FROM public.bookmarks
UNION ALL SELECT 'audit_logs', count(*) FROM public.audit_logs;