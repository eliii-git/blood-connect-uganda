import { createServerFn } from "@tanstack/react-start";
import { z } from "zod";

import { requireSupabaseAuth } from "@/integrations/supabase/auth-middleware";

const CreateEmergencyInput = z.object({
  bloodType: z.enum(["A+", "A-", "B+", "B-", "AB+", "AB-", "O+", "O-"]),
  units: z.number().int().min(1).max(50),
  condition: z.string().trim().min(3).max(200),
  urgency: z.enum(["low", "moderate", "high", "critical"]),
  hours: z.number().int().min(1).max(72),
  notes: z.string().trim().max(500).optional().nullable(),
});

export const createEmergencyRequest = createServerFn({ method: "POST" })
  .middleware([requireSupabaseAuth])
  .inputValidator((input: unknown) => CreateEmergencyInput.parse(input))
  .handler(async ({ data, context }) => {
    const { userId, supabase } = context;
    const { data: isHospital, error: roleError } = await supabase.rpc("has_role", {
      _user_id: userId,
      _role: "hospital",
    });
    if (roleError || !isHospital) throw new Error("Only hospital accounts can create requests");

    const { data: hospital, error: hospitalError } = await supabase
      .from("hospitals")
      .select("id, name, status")
      .eq("owner_id", userId)
      .maybeSingle();
    if (hospitalError) throw new Error("Could not verify your hospital");
    if (!hospital || hospital.status !== "approved") {
      throw new Error("Your hospital must be approved before creating an emergency request");
    }

    const { supabaseAdmin } = await import("@/integrations/supabase/client.server");
    const { data: request, error } = await supabaseAdmin
      .from("emergency_requests")
      .insert({
        hospital_id: hospital.id,
        created_by: userId,
        blood_type: data.bloodType,
        units_needed: data.units,
        patient_condition: data.condition,
        urgency: data.urgency,
        notes: data.notes?.trim() || null,
        needed_by: new Date(Date.now() + data.hours * 3600_000).toISOString(),
      })
      .select("id")
      .single();
    if (error) throw new Error(error.message);

    const [{ data: donors }, { data: banks }] = await Promise.all([
      supabaseAdmin
        .from("donors")
        .select("user_id")
        .eq("status", "approved")
        .eq("is_available", true)
        .not("user_id", "is", null),
      supabaseAdmin
        .from("blood_banks")
        .select("owner_id")
        .eq("status", "approved")
        .not("owner_id", "is", null),
    ]);
    const recipientIds = Array.from(new Set([
      ...(donors ?? []).map((row) => row.user_id).filter((id): id is string => !!id),
      ...(banks ?? []).map((row) => row.owner_id).filter((id): id is string => !!id),
    ]));

    let notificationsCreated = recipientIds.length > 0;
    if (recipientIds.length) {
      const { error: notificationError } = await supabaseAdmin.from("notifications").insert(
        recipientIds.map((id) => ({
          user_id: id,
          title: `Urgent: ${data.bloodType} blood needed at ${hospital.name}`,
          body: `${data.units} units are needed within ${data.hours} hours. Contact the hospital for verified details.`,
          kind: "emergency",
          link: "/emergencies",
        })),
      );
      if (notificationError) {
        notificationsCreated = false;
        console.error("[BloodNet+] Emergency notifications could not all be created", notificationError);
      }
    }

    await supabaseAdmin.from("audit_logs").insert({
      actor_id: userId,
      action: "emergency.created",
      entity_type: "emergency_request",
      entity_id: request.id,
      meta: { blood_type: data.bloodType, units_needed: data.units, recipients: recipientIds.length },
    });

    return { id: request.id, recipients: recipientIds.length, notificationsCreated };
  });
