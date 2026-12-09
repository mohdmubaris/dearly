import { createClient, type SupabaseClient } from "jsr:@supabase/supabase-js@2";

type Row = {
  couple_id?: string;
  id?: string;
  kind?: string;
  author?: string;
  private_to?: string | null;
  deleted?: boolean;
  created_at?: string;
  updated_at?: string;
  data?: Record<string, unknown>;
};

type Payload = { type?: string; record?: Row };

type Prefs = Record<string, unknown>;

type Note = {
  title: string;
  body: string;
  pref: string;
  kind: string;
  channel: string;
  target: string;
  group: string;
  item: string;
  urgent: boolean;
  actions: boolean;
  collapse?: string;
};

type Outcome = "sent" | "gone" | "failed" | "skipped";

type ServiceAccount = {
  client_email: string;
  private_key: string;
  project_id: string;
  token_uri?: string;
};

const STALE_MS = 15 * 60 * 1000;

const TOUCH_LABELS: Record<string, string> = {
  thinking: "Thinking of you",
  heartbeat: "Heartbeat",
  good: "Good news",
  needyou: "I need you",
  callme: "Call me",
};

const MOOD_PHRASES: Record<string, string> = {
  loved: "feels loved",
  happy: "is happy",
  calm: "feels calm",
  excited: "is excited",
  missing: "is missing you",
  tired: "is tired",
  stressed: "is stressed",
  sad: "feels low",
};

const SENT_WHAT: Record<string, string> = {
  voice: "a voice note",
  audio: "a voice note",
  photo: "a photo",
  image: "a photo",
  doodle: "a drawing",
  drawing: "a drawing",
  sticker: "a sticker",
  gif: "a GIF",
};

const encoder = new TextEncoder();

function str(value: unknown): string {
  return typeof value === "string" ? value.trim() : "";
}

function first(name: string): string {
  return name.split(/\s+/)[0] ?? name;
}

function clip(text: string, max = 180): string {
  return text.length <= max ? text : `${text.slice(0, max - 1).trimEnd()}…`;
}

function same(a: string, b: string): boolean {
  const x = encoder.encode(a);
  const y = encoder.encode(b);
  if (x.length !== y.length) return false;
  let diff = 0;
  for (let i = 0; i < x.length; i++) diff |= x[i] ^ y[i];
  return diff === 0;
}

function reply(status: number, result: string): Response {
  return new Response(JSON.stringify({ result }), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

function base64url(bytes: Uint8Array): string {
  let binary = "";
  for (const b of bytes) binary += String.fromCharCode(b);
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

function pemToDer(pem: string): ArrayBuffer {
  const body = pem
    .replace(/\\n/g, "\n")
    .replace(/-----BEGIN [^-]+-----/, "")
    .replace(/-----END [^-]+-----/, "")
    .replace(/\s+/g, "");
  const raw = atob(body);
  const bytes = new Uint8Array(raw.length);
  for (let i = 0; i < raw.length; i++) bytes[i] = raw.charCodeAt(i);
  return bytes.buffer;
}

async function signJwt(
  header: Record<string, unknown>,
  claims: Record<string, unknown>,
  key: CryptoKey,
  algorithm: AlgorithmIdentifier | EcdsaParams,
): Promise<string> {
  const input = `${base64url(encoder.encode(JSON.stringify(header)))}.${
    base64url(encoder.encode(JSON.stringify(claims)))
  }`;
  const signature = new Uint8Array(await crypto.subtle.sign(algorithm, key, encoder.encode(input)));
  return `${input}.${base64url(signature)}`;
}

let googleToken: { value: string; expires: number } | null = null;
let appleToken: { value: string; made: number } | null = null;

function serviceAccount(): ServiceAccount | null {
  const raw = Deno.env.get("FCM_SERVICE_ACCOUNT") ?? "";
  if (!raw) return null;
  try {
    const parsed = JSON.parse(raw) as ServiceAccount;
    return parsed.client_email && parsed.private_key && parsed.project_id ? parsed : null;
  } catch {
    console.error("FCM_SERVICE_ACCOUNT is not valid JSON");
    return null;
  }
}

async function googleAccess(account: ServiceAccount): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  if (googleToken && googleToken.expires - 60 > now) return googleToken.value;
  const key = await crypto.subtle.importKey(
    "pkcs8",
    pemToDer(account.private_key),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const audience = account.token_uri || "https://oauth2.googleapis.com/token";
  const assertion = await signJwt(
    { alg: "RS256", typ: "JWT" },
    {
      iss: account.client_email,
      scope: "https://www.googleapis.com/auth/firebase.messaging",
      aud: audience,
      iat: now,
      exp: now + 3600,
    },
    key,
    { name: "RSASSA-PKCS1-v1_5" },
  );
  const response = await fetch(audience, {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({ grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion }),
  });
  if (!response.ok) throw new Error(`Google sign-in failed with ${response.status}`);
  const json = await response.json();
  googleToken = { value: String(json.access_token), expires: now + Number(json.expires_in ?? 3600) };
  return googleToken.value;
}

async function appleJwt(keyId: string, teamId: string, pem: string): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  if (appleToken && now - appleToken.made < 50 * 60) return appleToken.value;
  const key = await crypto.subtle.importKey(
    "pkcs8",
    pemToDer(pem),
    { name: "ECDSA", namedCurve: "P-256" },
    false,
    ["sign"],
  );
  const value = await signJwt(
    { alg: "ES256", kid: keyId },
    { iss: teamId, iat: now },
    key,
    { name: "ECDSA", hash: "SHA-256" },
  );
  appleToken = { value, made: now };
  return value;
}

function minutes(value: unknown, fallback: number): number {
  const match = /^(\d{2}):(\d{2})$/.exec(str(value));
  if (!match) return fallback;
  const total = Number(match[1]) * 60 + Number(match[2]);
  return total >= 0 && total < 1440 ? total : fallback;
}

function isQuiet(prefs: Prefs): boolean {
  if (prefs.quiet !== true) return false;
  const from = minutes(prefs.quiet_from, 22 * 60);
  const to = minutes(prefs.quiet_to, 8 * 60);
  if (from === to) return false;
  const offset = typeof prefs.offset === "number" && Number.isFinite(prefs.offset) ? prefs.offset : 0;
  const now = new Date();
  const local = (((now.getUTCHours() * 60 + now.getUTCMinutes() + offset) % 1440) + 1440) % 1440;
  return from < to ? local >= from && local < to : local >= from || local < to;
}

function compose(row: Row, name: string): Note | null {
  const data = row.data ?? {};
  const kind = row.kind ?? "";
  const item = row.id ?? "";
  const base = {
    title: "",
    kind,
    item,
    group: item,
    channel: "partner",
    urgent: false,
    actions: false,
  };
  switch (kind) {
    case "message": {
      const type = str(data.type) || "text";
      if (type === "touch" || str(data.via) === "touch") return null;
      if (type === "ping") {
        const what = str(data.ping) === "hug" ? "a hug" : "a heart";
        return { ...base, body: `${name} sent you ${what}`, pref: "love", target: "chat", actions: true };
      }
      const text = clip(str(data.text));
      if (type === "text" && text) {
        return { ...base, title: name, body: text, pref: "messages", target: "chat", actions: true };
      }
      const what = SENT_WHAT[type] ?? "a message";
      return { ...base, body: `${name} sent ${what}`, pref: "messages", target: "chat", actions: true };
    }
    case "ping": {
      const type = str(data.type);
      const body = type === "thinking"
        ? `${name} is thinking of you`
        : `${name} sent you ${type === "hug" ? "a hug" : type === "kiss" ? "a kiss" : "a heart"}`;
      return { ...base, body, pref: "love", target: "love", actions: true };
    }
    case "touch": {
      const pattern = str(data.pattern);
      const answer = str(data.reply);
      const urgent = !answer && (pattern === "needyou" || data.urgent === true);
      const body = answer
        ? (answer === "callme" ? "Calling you now" : "I am okay")
        : (TOUCH_LABELS[pattern] ?? "Sent you a touch");
      const channel = urgent ? "touch_needyou" : TOUCH_LABELS[pattern] ? `touch_${pattern}` : "partner";
      return { ...base, title: name, body, pref: "love", target: "touch", channel, urgent, actions: true };
    }
    case "note": {
      if (data.pinned !== true) return null;
      const openOn = Date.parse(str(data.openOn));
      if (Number.isFinite(openOn) && openOn > Date.now()) return null;
      const text = clip(str(data.text));
      return {
        ...base,
        title: `${name} pinned a note`,
        body: text || "Open Ourly to read it",
        pref: "notes",
        target: "notes",
      };
    }
    case "answer": {
      const day = str(data.day);
      return {
        ...base,
        body: `${name} answered today's question`,
        pref: "question",
        target: "question",
        group: `answer:${day}`,
        collapse: `answer-${day}`.slice(0, 60),
      };
    }
    case "mood": {
      const phrase = MOOD_PHRASES[str(data.mood)] ?? "checked in";
      return { ...base, body: `${name} ${phrase}`, pref: "moods", target: "mood", group: "mood", collapse: "mood" };
    }
    case "listen": {
      if (str(data.status) !== "requested") return null;
      return { ...base, body: `${name} wants to listen together`, pref: "listen", target: "listen" };
    }
    case "care": {
      if (str(data.status) !== "open") return null;
      return { ...base, body: `${name} could use some care`, pref: "care", target: "care" };
    }
    default:
      return null;
  }
}

async function senderName(
  db: SupabaseClient,
  author: string,
  recipientProfile: Record<string, unknown>,
  senderProfile: Record<string, unknown>,
): Promise<string> {
  const nick = str(recipientProfile.nick);
  if (nick) return first(nick);
  const own = str(senderProfile.name);
  if (own) return first(own);
  const { data } = await db.from("profiles").select("display_name").eq("id", author).maybeSingle();
  const display = str(data?.display_name);
  return display ? first(display) : "Your partner";
}

async function sendGoogle(token: string, note: Note, quiet: boolean): Promise<Outcome> {
  const account = serviceAccount();
  if (!account) return "skipped";
  const access = await googleAccess(account);
  const response = await fetch(`https://fcm.googleapis.com/v1/projects/${account.project_id}/messages:send`, {
    method: "POST",
    headers: { Authorization: `Bearer ${access}`, "Content-Type": "application/json" },
    body: JSON.stringify({
      message: {
        token,
        data: {
          title: note.title,
          body: note.body,
          channel: quiet ? "quiet" : note.channel,
          target: note.target,
          kind: note.kind,
          group: note.group,
          item: note.item,
          quiet: quiet ? "1" : "0",
        },
        android: { priority: quiet ? "NORMAL" : "HIGH", ttl: "86400s" },
      },
    }),
  });
  if (response.ok) return "sent";
  const detail = await response.text();
  if (
    response.status === 404 || detail.includes("UNREGISTERED") ||
    (response.status === 400 && detail.includes("registration token"))
  ) {
    return "gone";
  }
  console.warn("FCM refused", response.status, detail.slice(0, 300));
  return "failed";
}

async function postApple(host: string, token: string, jwt: string, note: Note, quiet: boolean) {
  const aps: Record<string, unknown> = {
    alert: note.title ? { title: note.title, body: note.body } : { body: note.body },
    "interruption-level": quiet ? "passive" : note.urgent ? "time-sensitive" : "active",
    "thread-id": note.kind,
  };
  if (!quiet) aps.sound = "default";
  if (note.actions) aps.category = "reply";
  const headers: Record<string, string> = {
    authorization: `bearer ${jwt}`,
    "apns-topic": Deno.env.get("APNS_BUNDLE_ID") || "app.dearly.dearly",
    "apns-push-type": "alert",
    "apns-priority": quiet ? "5" : "10",
    "apns-expiration": String(Math.floor(Date.now() / 1000) + 86400),
  };
  if (note.collapse) headers["apns-collapse-id"] = note.collapse;
  return await fetch(`https://${host}/3/device/${token}`, {
    method: "POST",
    headers,
    body: JSON.stringify({ aps, target: note.target, kind: note.kind, item: note.item }),
  });
}

async function sendApple(token: string, note: Note, quiet: boolean): Promise<Outcome> {
  const keyId = Deno.env.get("APNS_KEY_ID") ?? "";
  const teamId = Deno.env.get("APNS_TEAM_ID") ?? "";
  const pem = Deno.env.get("APNS_KEY") ?? "";
  if (!keyId || !teamId || !pem) return "skipped";
  if (!/^[0-9a-fA-F]{32,200}$/.test(token)) return "gone";
  const jwt = await appleJwt(keyId, teamId, pem);
  const sandbox = Deno.env.get("APNS_SANDBOX") === "true";
  const hosts = sandbox
    ? ["api.sandbox.push.apple.com", "api.push.apple.com"]
    : ["api.push.apple.com", "api.sandbox.push.apple.com"];
  let lastStatus = 0;
  let lastDetail = "";
  for (const host of hosts) {
    const response = await postApple(host, token, jwt, note, quiet);
    if (response.ok) return "sent";
    lastStatus = response.status;
    lastDetail = await response.text();
    if (!lastDetail.includes("BadDeviceToken")) break;
  }
  if (lastStatus === 410 || lastDetail.includes("BadDeviceToken") || lastDetail.includes("Unregistered")) {
    return "gone";
  }
  console.warn("APNs refused", lastStatus, lastDetail.slice(0, 300));
  return "failed";
}

async function deliver(row: Row, type: string): Promise<string> {
  if (row.deleted || row.private_to) return "private or deleted";
  const author = row.author ?? "";
  const stamp = Date.parse((type === "UPDATE" ? row.updated_at : row.created_at) ?? "");
  if (Number.isFinite(stamp) && Date.now() - stamp > STALE_MS) return "stale";

  const db = createClient(Deno.env.get("SUPABASE_URL") ?? "", Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "", {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const { data: members, error } = await db.from("couple_members").select("user_id").eq("couple_id", row.couple_id);
  if (error) throw error;
  const ids = (members ?? []).map((m: { user_id: string }) => m.user_id);
  if (!author || !ids.includes(author)) return "author is not in the couple";
  const recipient = ids.find((id: string) => id !== author);
  if (!recipient) return "no partner yet";

  const { data: profiles } = await db
    .from("items")
    .select("id, data")
    .eq("couple_id", row.couple_id)
    .eq("kind", "profile")
    .in("id", [recipient, author]);
  const find = (id: string) =>
    ((profiles ?? []).find((p: { id: string }) => p.id === id)?.data ?? {}) as Record<string, unknown>;
  const theirs = find(recipient);
  const prefs = (theirs.push && typeof theirs.push === "object" ? theirs.push : {}) as Prefs;

  const name = await senderName(db, author, theirs, find(author));
  const note = compose(row, name);
  if (!note) return "nothing to send";
  if (prefs[note.pref] === false) return "turned off";
  const quiet = isQuiet(prefs) && !(note.urgent && prefs.urgent !== false);

  const { data: tokens, error: tokenError } = await db
    .from("push_tokens")
    .select("token, platform")
    .eq("user_id", recipient);
  if (tokenError) throw tokenError;
  if (!tokens || tokens.length === 0) return "no devices";

  const outcomes = await Promise.all(
    tokens.map(async (t: { token: string; platform: string }): Promise<Outcome> => {
      try {
        return t.platform === "ios" ? await sendApple(t.token, note, quiet) : await sendGoogle(t.token, note, quiet);
      } catch (e) {
        console.error("Push not delivered", e);
        return "failed";
      }
    }),
  );
  const gone = tokens.filter((_: unknown, i: number) => outcomes[i] === "gone").map((t: { token: string }) => t.token);
  if (gone.length > 0) {
    await db.from("push_tokens").delete().eq("user_id", recipient).in("token", gone);
  }
  const sent = outcomes.filter((o) => o === "sent").length;
  return `sent ${sent} of ${tokens.length}`;
}

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return reply(405, "Method not allowed");
  const secret = Deno.env.get("PUSH_WEBHOOK_SECRET") ?? "";
  if (!secret || !same(req.headers.get("x-push-secret") ?? "", secret)) return reply(401, "Unauthorised");
  let payload: Payload;
  try {
    payload = await req.json();
  } catch {
    return reply(400, "Body is not JSON");
  }
  const row = payload.record;
  if (!row || !row.couple_id || !row.kind) return reply(200, "skipped");
  try {
    return reply(200, await deliver(row, payload.type ?? "INSERT"));
  } catch (error) {
    console.error("Push failed", error);
    return reply(500, "failed");
  }
});
