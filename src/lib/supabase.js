import { createClient } from "@supabase/supabase-js";

// Supabase publishable key: designed for client-side use.
// Database access is still controlled by Auth, grants and RLS policies.
const url = import.meta.env.VITE_SUPABASE_URL || "https://gpeebriomtqioqptnqku.supabase.co";
const key = import.meta.env.VITE_SUPABASE_ANON_KEY || "sb_publishable_LRcVqsyEN9vGJQdvDf4SVg_-3SP0lb0";

export const isSupabaseConfigured = Boolean(url && key);

export const supabase = isSupabaseConfigured
  ? createClient(url, key, {
      auth: {
        persistSession: true,
        autoRefreshToken: true,
        detectSessionInUrl: true
      },
      realtime: {
        params: { eventsPerSecond: 5 }
      }
    })
  : null;
