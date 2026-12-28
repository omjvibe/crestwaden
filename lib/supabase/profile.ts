import type { SupabaseClient, User } from '@supabase/supabase-js'
import { createAdminClient } from './admin'
import type { Profile } from '@/types'

/**
 * Fetches the authenticated user's profile row, auto-creating it if the user
 * signed up before the auth trigger was installed.
 */
export async function getOrCreateProfile(
  supabase: SupabaseClient,
  user: User
): Promise<Profile | null> {
  const { data: existing, error } = await supabase
    .from('profiles')
    .select('*')
    .eq('id', user.id)
    .maybeSingle()

  if (existing) {
    return existing as Profile
  }

  const seedPayload = {
    id: user.id,
    email: user.email || '',
    full_name: (user.user_metadata?.full_name as string | undefined) || '',
  }

  // Try inserting via user session first (allowed by "Users can insert own profile")
  if (!error) {
    const { data: created } = await supabase
      .from('profiles')
      .upsert(seedPayload, { onConflict: 'id' })
      .select('*')
      .maybeSingle()

    if (created) return created as Profile
  }

  // Fallback to service role if configured on the server (bypasses RLS/403 issues)
  if (process.env.SUPABASE_SERVICE_ROLE_KEY && process.env.NEXT_PUBLIC_SUPABASE_URL) {
    try {
      const admin = createAdminClient()
      const { data: adminProfile } = await admin
        .from('profiles')
        .upsert(seedPayload, { onConflict: 'id' })
        .select('*')
        .maybeSingle()

      if (adminProfile) return adminProfile as Profile
    } catch (e) {
      console.warn('[getOrCreateProfile] Admin fallback failed:', e)
    }
  }

  return null
}
