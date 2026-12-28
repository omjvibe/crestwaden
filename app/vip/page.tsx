import { createClient } from '@/lib/supabase/server'
import { getOrCreateProfile } from '@/lib/supabase/profile'
import { redirect } from 'next/navigation'
import { VipClient } from './vip-client'

export default async function VipPage() {
  const supabase = await createClient()
  const { data: { user } } = await supabase.auth.getUser()
  if (!user) redirect('/login')

  const profile = await getOrCreateProfile(supabase, user)
  const { data: tiers } = await supabase.from('vip_tiers').select('*').eq('is_active', true).order('price')

  return <VipClient tiers={tiers || []} profile={profile} />
}
