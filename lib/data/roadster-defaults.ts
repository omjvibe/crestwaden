import type { Investment, Auction, Product } from '@/types'

export const ROADSTER_DISCOUNT_PERCENT = 15 // 15% discount for Premium VIP members ($2k+ / Platinum)

export function applyRoadsterDiscount(price: number): number {
  return Math.round(price * (1 - ROADSTER_DISCOUNT_PERCENT / 100) * 100) / 100
}

/**
 * Checks if a user has Premium VIP status ($2,000+ tier, i.e., Platinum / Premium).
 * Admins are also granted access for testing & management.
 */
export function isPremiumVip(profile: { vip_tier?: string | null; role?: string | null } | null | undefined): boolean {
  if (!profile) return false
  if (profile.role === 'admin') return true
  const tier = (profile.vip_tier || '').toLowerCase().trim()
  return tier === 'platinum' || tier === 'premium' || tier.includes('platinum') || tier.includes('premium')
}

export const ROADSTER_INVESTMENT_IDS = new Set([
  'e0100000-0000-4000-8000-000000000001',
  'e0100000-0000-4000-8000-000000000002',
  'e0100000-0000-4000-8000-000000000003',
])

export function isRoadsterInvestment(id: string, name?: string): boolean {
  if (ROADSTER_INVESTMENT_IDS.has(id)) return true
  if (name && (name.includes('Crestwaden Performance Concept') || name.includes('Propulsion Syndicate') || name.includes('Suction Fan'))) return true
  return false
}

export const ROADSTER_AUCTION_ID = 'a0100000-0000-4000-8000-000000000001'

export function isRoadsterAuction(id: string, title?: string): boolean {
  if (id === ROADSTER_AUCTION_ID) return true
  if (title && title.includes('Crestwaden Performance Concept')) return true
  return false
}

export const ROADSTER_PRODUCT_ID = 'd0100000-0000-4000-8000-000000000001'

export function isRoadsterProduct(id: string, name?: string): boolean {
  if (id === ROADSTER_PRODUCT_ID) return true
  if (name && name.includes('Crestwaden Performance Concept')) return true
  return false
}

export const ROADSTER_INVESTMENTS: Investment[] = [
  {
    id: 'e0100000-0000-4000-8000-000000000001',
    name: 'Crestwaden Performance Concept Syndicate',
    description:
      'Illustrative private syndicate opportunity for the Crestwaden performance vehicle concept. Sample project content only.',
    category: 'Automotive',
    min_amount: applyRoadsterDiscount(2500), // $2,125 with 15% VIP discount (Original: $2,500)
    duration_months: 18,
    target_return: 28.5,
    risk_level: 'moderate',
    status: 'active',
    image_url: '/placeholder.jpg',
    created_at: '2026-10-21T00:00:00Z',
    updated_at: '2026-10-21T00:00:00Z',
  },
  {
    id: 'e0100000-0000-4000-8000-000000000002',
    name: 'Active Suction Fan & Ground-Effect R&D Fund',
    description:
      'High-alpha development fund commercializing proprietary underbody vacuum turbine technology, generating 4,000+ lbs of downforce for unprecedented cornering grip, wall-scaling, and inverted dynamics.',
    category: 'Technology',
    min_amount: applyRoadsterDiscount(5000), // $4,250 with 15% VIP discount (Original: $5,000)
    duration_months: 24,
    target_return: 34.0,
    risk_level: 'high',
    status: 'active',
    image_url: '/placeholder.jpg',
    created_at: '2026-10-21T00:00:00Z',
    updated_at: '2026-10-21T00:00:00Z',
  },
  {
    id: 'e0100000-0000-4000-8000-000000000003',
    name: 'High-Pressure Cold-Gas Supercharger Network (10k PSI)',
    description:
      'Illustrative charging infrastructure project concept supporting high-performance electric vehicles.',
    category: 'Energy',
    min_amount: applyRoadsterDiscount(1000), // $850 with 15% VIP discount (Original: $1,000)
    duration_months: 12,
    target_return: 21.0,
    risk_level: 'low',
    status: 'active',
    image_url: '/placeholder.jpg',
    created_at: '2026-10-21T00:00:00Z',
    updated_at: '2026-10-21T00:00:00Z',
  },
]

export const ROADSTER_AUCTION: Auction = {
  id: ROADSTER_AUCTION_ID,
  product_id: ROADSTER_PRODUCT_ID,
  title: 'Crestwaden Performance Concept — Founders Edition #001',
  subtitle: 'Interactive Concept Showcase • Limited Edition • Member Benefits',
  description:
    'Illustrative concept vehicle auction listing for the Crestwaden Holding portfolio project. Product details, images, and pricing are sample content and do not represent a production vehicle or an investment offer.',
  image_url: '/placeholder.jpg',
  gallery_urls: ['/placeholder.jpg'],
  starting_price: 250000,
  reserve_price: 300000,
  current_bid: 325000,
  min_bid_increment: 5000,
  buy_now_price: applyRoadsterDiscount(500000), // $425,000 with 15% VIP discount (Original: $500,000)
  starts_at: new Date(Date.now() - 86400000).toISOString(),
  ends_at: new Date(Date.now() + 5 * 86400000).toISOString(),
  status: 'live',
  winner_id: null,
  winning_bid: null,
  total_bids: 14,
  anti_snipe_seconds: 120,
  specs: {
    '0-60 mph': 'Concept specification',
    'Top Speed': 'Concept specification',
    'Design': 'Interactive 3D concept model',
    'Edition': 'Founders Edition #001',
    'Availability': 'Sample listing',
    'VIP Privilege': '15% Premium VIP Member Discount Applied',
  },
  created_at: new Date().toISOString(),
  updated_at: new Date().toISOString(),
}

export const ROADSTER_PRODUCT: Product = {
  id: ROADSTER_PRODUCT_ID,
  name: 'Crestwaden Performance Concept',
  category: 'vehicles',
  description:
    'Illustrative electric performance vehicle concept. Sample product content for the Crestwaden Holding portfolio project.',
  price: applyRoadsterDiscount(250000), // $212,500 with 15% VIP discount (Original: $250,000 - save $37,500)
  image_url: '/placeholder.jpg',
  stock_qty: 5,
  is_available: true,
  specs: {
    acceleration: 'Concept specification',
    top_speed: 'Concept specification',
    range: 'Concept specification',
    propulsion: 'Electric performance concept',
    seating: 'Concept specification',
  },
  created_at: new Date().toISOString(),
  updated_at: new Date().toISOString(),
}
