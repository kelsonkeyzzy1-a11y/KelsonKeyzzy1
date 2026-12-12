// Exemplo para Vite. Definir VITE_SUPABASE_URL e
// VITE_SUPABASE_ANON_KEY no ambiente local/deploy.
// Nunca usar service_role ou chaves secretas no browser.
import { createClient } from "@supabase/supabase-js";

const supabaseUrl = import.meta.env.VITE_SUPABASE_URL;
const supabaseAnonKey = import.meta.env.VITE_SUPABASE_ANON_KEY;

if (!supabaseUrl || !supabaseAnonKey) {
  throw new Error("Configuração pública do Supabase em falta.");
}

export const supabase = createClient(supabaseUrl, supabaseAnonKey, {
  auth: {
    persistSession: true,
    autoRefreshToken: true,
    detectSessionInUrl: true
  }
});
