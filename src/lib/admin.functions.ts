import { createServerFn } from "@tanstack/react-start";
import { z } from "zod";

import { requireSupabaseAuth } from "@/integrations/supabase/auth-middleware";

const DonorApprovalInput = z.object({
  donorId: z.string().uuid(),
  status: z.enum(["approved", "rejected"]),
});

/** Change a donor's review status only after verifying the caller is an administrator. */
export const setDonorApprovalStatus = createServerFn({ method: "POST" })
  .middleware([requireSupabaseAuth])
  .inputValidator((input: unknown) => DonorApprovalInput.parse(input))
  .handler(async ({ data, context }) => {
    const { data: isAdmin, error: roleError } = await context.supabase.rpc("has_role", {
      _user_id: context.userId,
      _role: "admin",
    });
    if (roleError || !isAdmin) throw new Error("Only administrators can review donor accounts");

    const { supabaseAdmin } = await import("@/integrations/supabase/client.server");
    const { data: donor, error: donorLookupError } = await supabaseAdmin
      .from("donors")
      .select("id, user_id")
      .eq("id", data.donorId)
      .maybeSingle();

    if (donorLookupError) throw new Error("Could not find the donor record");
    if (!donor?.user_id) throw new Error("Donor record is not linked to an account");

    const [donorUpdate, profileUpdate] = await Promise.all([
      supabaseAdmin.from("donors").update({ status: data.status }).eq("id", donor.id),
      supabaseAdmin.from("profiles").update({ status: data.status }).eq("id", donor.user_id),
    ]);
    if (donorUpdate.error) throw new Error(donorUpdate.error.message);
    if (profileUpdate.error) throw new Error(profileUpdate.error.message);

    const { error: auditError } = await supabaseAdmin.from("audit_logs").insert({
      actor_id: context.userId,
      action: `donor.${data.status}`,
      entity_type: "donor",
      entity_id: donor.id,
      meta: { user_id: donor.user_id },
    });
    if (auditError) console.error("[BloodNet+] Donor approval audit record failed", auditError);

    return { donorId: donor.id, status: data.status };
  });
