import { createClient } from "npm:@supabase/supabase-js@2";

const url = Deno.env.get("SUPABASE_URL")!;
const options = { auth: { persistSession: false, autoRefreshToken: false } };
const admin = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, options);

Deno.serve(async (request) => {
  const headers = {
    "Access-Control-Allow-Origin": "*",
    "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    "Cache-Control": "no-store",
  };
  const reject = (status: number) => Response.json({ error: "Sign-in failed" }, { status, headers });
  if (request.method === "OPTIONS") return new Response(null, { headers });
  if (request.method !== "POST") return reject(405);

  let body;
  try {
    body = await request.json();
  } catch {
    return reject(400);
  }
  const username = typeof body?.username === "string" ? body.username.trim() : "";
  const password = body?.password;
  if (!username || username.length > 256 || typeof password !== "string" || !password || password.length > 1024) {
    return reject(401);
  }

  const { data: profileByUsername, error: usernameLookupError } = await admin.from("users")
    .select("id,is_suspended").eq("username", username).maybeSingle();
  const { data: profileByEmail, error: emailLookupError } = profileByUsername
    ? { data: null, error: null }
    : await admin.from("users").select("id,is_suspended").eq("email", username).maybeSingle();
  const profile = profileByUsername ?? profileByEmail;
  const lookupError = usernameLookupError ?? emailLookupError;
  if (lookupError) return reject(503);
  if (!profile || profile.is_suspended) return reject(401);

  const { data: { user }, error: userError } = await admin.auth.admin.getUserById(profile.id);
  if (userError || !user) return reject(401);
  const credentials = user.email ? { email: user.email, password } : null;
  if (!credentials) return reject(401);

  const auth = createClient(url, Deno.env.get("SUPABASE_ANON_KEY")!, options);
  const { data, error } = await auth.auth.signInWithPassword(credentials);
  if (error || !data.session) return reject(error?.status === 429 ? 429 : 401);
  return Response.json({ refresh_token: data.session.refresh_token }, { headers });
});
