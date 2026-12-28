DROP POLICY IF EXISTS "approved inventory owner write" ON public.blood_inventory;
CREATE POLICY "approved inventory owner insert"
ON public.blood_inventory FOR INSERT TO authenticated
WITH CHECK (
  public.has_role((select auth.uid()), 'admin'::public.app_role)
  OR EXISTS (
    SELECT 1 FROM public.blood_banks b
    WHERE b.id = blood_bank_id AND b.owner_id = (select auth.uid()) AND b.status = 'approved'
  )
);
CREATE POLICY "approved inventory owner update"
ON public.blood_inventory FOR UPDATE TO authenticated
USING (
  public.has_role((select auth.uid()), 'admin'::public.app_role)
  OR EXISTS (
    SELECT 1 FROM public.blood_banks b
    WHERE b.id = blood_bank_id AND b.owner_id = (select auth.uid()) AND b.status = 'approved'
  )
)
WITH CHECK (
  public.has_role((select auth.uid()), 'admin'::public.app_role)
  OR EXISTS (
    SELECT 1 FROM public.blood_banks b
    WHERE b.id = blood_bank_id AND b.owner_id = (select auth.uid()) AND b.status = 'approved'
  )
);
CREATE POLICY "approved inventory owner delete"
ON public.blood_inventory FOR DELETE TO authenticated
USING (
  public.has_role((select auth.uid()), 'admin'::public.app_role)
  OR EXISTS (
    SELECT 1 FROM public.blood_banks b
    WHERE b.id = blood_bank_id AND b.owner_id = (select auth.uid()) AND b.status = 'approved'
  )
);

DROP POLICY IF EXISTS "ratings write" ON public.ratings;
CREATE POLICY "ratings insert own"
ON public.ratings FOR INSERT TO authenticated
WITH CHECK (user_id = (select auth.uid()));
CREATE POLICY "ratings update own"
ON public.ratings FOR UPDATE TO authenticated
USING (user_id = (select auth.uid()))
WITH CHECK (user_id = (select auth.uid()));
CREATE POLICY "ratings delete own"
ON public.ratings FOR DELETE TO authenticated
USING (user_id = (select auth.uid()));
