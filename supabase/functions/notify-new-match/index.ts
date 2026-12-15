import { serve } from "https://deno.land/std@0.224.0/http/server.ts";

type WebhookPayload = {
  type: string;
  table: string;
  schema: string;
  record: {
    id?: string;
    grupo_id?: string;
    local?: string;
    data_hora?: string;
  };
};

const uuidPattern =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const encoder = new TextEncoder();

function jsonResponse(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json" },
  });
}

function encodeBase64Url(value: Uint8Array): string {
  let binary = "";
  for (const byte of value) binary += String.fromCharCode(byte);
  return btoa(binary)
    .replaceAll("+", "-")
    .replaceAll("/", "_")
    .replaceAll("=", "");
}

function encodeJsonBase64Url(value: unknown): string {
  return encodeBase64Url(encoder.encode(JSON.stringify(value)));
}

async function getFirebaseAccessToken(): Promise<string> {
  const clientEmail = Deno.env.get("FIREBASE_CLIENT_EMAIL");
  const privateKey = Deno.env.get("FIREBASE_PRIVATE_KEY");
  if (!clientEmail || !privateKey) {
    throw new Error("Firebase service-account secrets are not configured.");
  }

  const now = Math.floor(Date.now() / 1000);
  const header = encodeJsonBase64Url({ alg: "RS256", typ: "JWT" });
  const claims = encodeJsonBase64Url({
    iss: clientEmail,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600,
  });
  const unsignedToken = `${header}.${claims}`;
  const pem = privateKey
    .replaceAll("\\n", "\n")
    .replace(/-----BEGIN PRIVATE KEY-----|-----END PRIVATE KEY-----|\s/g, "");
  const keyBytes = Uint8Array.from(atob(pem), (character) =>
    character.charCodeAt(0)
  );
  const signingKey = await crypto.subtle.importKey(
    "pkcs8",
    keyBytes,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = new Uint8Array(
    await crypto.subtle.sign(
      "RSASSA-PKCS1-v1_5",
      signingKey,
      encoder.encode(unsignedToken),
    ),
  );
  const assertion = `${unsignedToken}.${encodeBase64Url(signature)}`;

  const response = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "content-type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion,
    }),
  });
  const result = await response.json();
  if (!response.ok || typeof result.access_token !== "string") {
    throw new Error(`Firebase OAuth failed with HTTP ${response.status}.`);
  }
  return result.access_token;
}

async function supabaseRows<T>(
  path: string,
  url: string,
  serviceRoleKey: string,
): Promise<T[]> {
  const response = await fetch(`${url}/rest/v1/${path}`, {
    headers: {
      apikey: serviceRoleKey,
      authorization: `Bearer ${serviceRoleKey}`,
    },
  });
  if (!response.ok) {
    throw new Error(`Supabase query failed with HTTP ${response.status}.`);
  }
  return await response.json() as T[];
}

serve(async (request) => {
  if (request.method !== "POST") {
    return jsonResponse({ error: "Method not allowed." }, 405);
  }

  const webhookSecret = Deno.env.get("NOTIFICATION_WEBHOOK_SECRET");
  if (!webhookSecret) {
    return jsonResponse({ error: "Webhook secret is not configured." }, 500);
  }
  if (request.headers.get("x-webhook-secret") !== webhookSecret) {
    return jsonResponse({ error: "Unauthorized." }, 401);
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL")?.replace(/\/$/, "");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const firebaseProjectId = Deno.env.get("FIREBASE_PROJECT_ID");
  if (!supabaseUrl || !serviceRoleKey || !firebaseProjectId) {
    return jsonResponse({ error: "Notification service is not configured." }, 500);
  }

  let payload: WebhookPayload;
  try {
    payload = await request.json() as WebhookPayload;
  } catch {
    return jsonResponse({ error: "Invalid webhook JSON." }, 400);
  }

  const { record } = payload;
  if (
    payload.type !== "INSERT" ||
    payload.schema !== "public" ||
    payload.table !== "partidas" ||
    !record?.id ||
    !record.grupo_id ||
    !uuidPattern.test(record.id) ||
    !uuidPattern.test(record.grupo_id)
  ) {
    return jsonResponse({ error: "Unexpected partida webhook payload." }, 400);
  }

  try {
    const baseUrl = `${supabaseUrl}/rest/v1`;
    const groupId = record.grupo_id;
    const members = await supabaseRows<{ usuario_id: string }>(
      `grupo_membros?select=usuario_id&grupo_id=eq.${groupId}`,
      supabaseUrl,
      serviceRoleKey,
    );
    const memberIds = [...new Set(members.map((member) => member.usuario_id))]
      .filter((id) => uuidPattern.test(id));
    if (memberIds.length === 0) return jsonResponse({ sent: 0 });

    const activeUsers = await supabaseRows<{ id: string }>(
      `users?select=id&ativo=eq.true&id=in.(${memberIds.join(",")})`,
      supabaseUrl,
      serviceRoleKey,
    );
    const userIds = activeUsers.map((user) => user.id);
    if (userIds.length === 0) return jsonResponse({ sent: 0 });

    const tokens = await supabaseRows<{ token: string }>(
      `user_push_tokens?select=token&usuario_id=in.(${userIds.join(",")})`,
      supabaseUrl,
      serviceRoleKey,
    );
    if (tokens.length === 0) return jsonResponse({ sent: 0 });

    const groups = await supabaseRows<{ nome: string }>(
      `grupos?select=nome&id=eq.${groupId}`,
      supabaseUrl,
      serviceRoleKey,
    );
    const groupName = groups[0]?.nome ?? "seu grupo";
    const matchDate = record.data_hora
      ? new Intl.DateTimeFormat("pt-BR", {
        dateStyle: "short",
        timeStyle: "short",
        timeZone: "America/Sao_Paulo",
      }).format(new Date(record.data_hora))
      : "";
    const title = `Nova partida em ${groupName}`;
    const body = [record.local, matchDate].filter(Boolean).join(" • ");
    const accessToken = await getFirebaseAccessToken();
    const sendResults = await Promise.all(tokens.map(async ({ token }) => {
      const response = await fetch(
        `https://fcm.googleapis.com/v1/projects/${firebaseProjectId}/messages:send`,
        {
          method: "POST",
          headers: {
            authorization: `Bearer ${accessToken}`,
            "content-type": "application/json",
          },
          body: JSON.stringify({
            message: {
              token,
              notification: { title, body },
              data: {
                partida_id: record.id!,
                grupo_id: groupId,
              },
              android: { priority: "HIGH" },
              apns: { payload: { aps: { sound: "default" } } },
            },
          }),
        },
      );
      if (response.ok) return true;

      const error = await response.json();
      const errorDetails = error.error?.details;
      const errorCode = Array.isArray(errorDetails) ? errorDetails.find(
        (detail: { errorCode?: string }) => detail.errorCode === "UNREGISTERED",
      )?.errorCode : undefined;
      if (errorCode === "UNREGISTERED") {
        await fetch(
          `${baseUrl}/user_push_tokens?token=eq.${encodeURIComponent(token)}`,
          {
            method: "DELETE",
            headers: {
              apikey: serviceRoleKey,
              authorization: `Bearer ${serviceRoleKey}`,
            },
          },
        );
        return false;
      }

      console.error(`FCM delivery failed with HTTP ${response.status}.`);
      return response.status;
    }));

    const failures = sendResults.filter((result) => typeof result === "number");
    if (failures.length > 0) {
      return jsonResponse(
        { error: "Some push notifications could not be delivered." },
        502,
      );
    }

    const sent = sendResults.filter((result) => result === true).length;
    return jsonResponse({ sent });
  } catch (error) {
    console.error("New-match notification delivery failed:", error);
    return jsonResponse({ error: "Notification delivery failed." }, 500);
  }
});
