// supabase/functions/send-push/index.ts
//
// Edge Function: Envía notificaciones push via FCM (Firebase Cloud Messaging).
// Recibe un grupo o usuario destino, obtiene sus tokens de push_tokens
// y los despacha a través de la API HTTP v1 de FCM.
//
// Variables de entorno requeridas:
//   FCM_SERVER_KEY  → Clave de servidor FCM (Settings → Cloud Messaging en Firebase)
//   SUPABASE_URL    → URL del proyecto Supabase (auto-inyectada)
//   SUPABASE_SERVICE_ROLE_KEY → Clave de servicio (auto-inyectada)

import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SUPABASE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const FCM_KEY      = Deno.env.get("FCM_SERVER_KEY")!;
const FCM_URL      = "https://fcm.googleapis.com/fcm/send";

interface PushPayload {
  group_id?:   string;
  user_id?:    string;
  type:        string;
  unit_index?: number;
  deadline?:   string;
  title:       string;
  body:        string;
  data?:       Record<string, string>;
}

serve(async (req: Request) => {
  if (req.method !== "POST") {
    return new Response("Method not allowed", { status: 405 });
  }

  try {
    const payload: PushPayload = await req.json();
    const supabase = createClient(SUPABASE_URL, SUPABASE_KEY);

    // ── 1. Obtener user_ids destino ─────────────────────────────────────────
    let userIds: string[] = [];

    if (payload.user_id) {
      userIds = [payload.user_id];
    } else if (payload.group_id) {
      // Todos los alumnos activos del grupo
      const { data: members, error } = await supabase
        .from("group_members")
        .select("student_id")
        .eq("group_id", payload.group_id);

      if (error) throw error;
      userIds = (members ?? []).map((m: any) => m.student_id as string);
    }

    if (userIds.length === 0) {
      return new Response(
        JSON.stringify({ message: "No recipients found" }),
        { status: 200, headers: { "Content-Type": "application/json" } }
      );
    }

    // ── 2. Obtener tokens FCM activos ───────────────────────────────────────
    const { data: tokenRows, error: tokenError } = await supabase
      .from("push_tokens")
      .select("token, user_id")
      .in("user_id", userIds)
      .eq("is_active", true);

    if (tokenError) throw tokenError;

    const tokens = (tokenRows ?? []).map((r: any) => r.token as string);

    if (tokens.length === 0) {
      return new Response(
        JSON.stringify({ message: "No active tokens found" }),
        { status: 200, headers: { "Content-Type": "application/json" } }
      );
    }

    // ── 3. Enviar via FCM (batch, máx. 1000 tokens por request) ────────────
    const batches = chunkArray(tokens, 1000);
    const results: any[] = [];

    for (const batch of batches) {
      const fcmBody = {
        registration_ids: batch,
        notification: {
          title: payload.title,
          body:  payload.body,
          sound: "default",
        },
        data: {
          type:        payload.type,
          unit_index:  payload.unit_index?.toString() ?? "",
          deadline:    payload.deadline ?? "",
          ...(payload.data ?? {}),
        },
        android: { priority: "high" },
        apns: {
          headers: { "apns-priority": "10" },
          payload: { aps: { sound: "default" } },
        },
      };

      const fcmRes = await fetch(FCM_URL, {
        method:  "POST",
        headers: {
          "Content-Type":  "application/json",
          "Authorization": `key=${FCM_KEY}`,
        },
        body: JSON.stringify(fcmBody),
      });

      const fcmJson = await fcmRes.json();
      results.push(fcmJson);

      // Desactivar tokens inválidos reportados por FCM
      if (fcmJson.results) {
        const invalid: string[] = [];
        fcmJson.results.forEach((r: any, i: number) => {
          if (r.error === "NotRegistered" || r.error === "InvalidRegistration") {
            invalid.push(batch[i]);
          }
        });

        if (invalid.length > 0) {
          await supabase
            .from("push_tokens")
            .update({ is_active: false })
            .in("token", invalid);
        }
      }
    }

    // ── 4. Registrar en notification_log ────────────────────────────────────
    const logEntries = userIds.map(uid => ({
      user_id: uid,
      type:    payload.type,
      title:   payload.title,
      body:    payload.body,
      data:    payload.data ?? {},
      status:  "sent",
    }));

    await supabase.from("notification_log").insert(logEntries);

    return new Response(
      JSON.stringify({ sent: tokens.length, batches: results.length }),
      { status: 200, headers: { "Content-Type": "application/json" } }
    );
  } catch (err) {
    console.error("[send-push] Error:", err);
    return new Response(
      JSON.stringify({ error: String(err) }),
      { status: 500, headers: { "Content-Type": "application/json" } }
    );
  }
});

// ── Helper ──────────────────────────────────────────────────────────────────

function chunkArray<T>(arr: T[], size: number): T[][] {
  const chunks: T[][] = [];
  for (let i = 0; i < arr.length; i += size) {
    chunks.push(arr.slice(i, i + size));
  }
  return chunks;
}
