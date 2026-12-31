-- ============================================================================
-- CRESTWADEN HOLDING — UNIFIED ONE-SHOT DATABASE SETUP SCRIPT
-- ============================================================================
-- Consolidates migrations 001 through 012 + seed.sql into a single,
-- idempotent script safe to run once in the Supabase SQL Editor.
--
-- Includes:
--   1. Extensions & Core Schema (all 27 tables + evolved columns/constraints)
--   2. Indexes
--   3. Helper Functions & Triggers (auto-profile, order/ticket numbers, updated_at)
--   4. Row-Level Security (RLS) Policies (drop-and-recreate, idempotent)
--   5. Storage Buckets & Storage Policies
--   6. Seed Data (VIP tiers, crypto addresses, stocks, investments, products,
--      auctions, giveaways, articles, real estate properties, Crestwaden rebrand)
-- ============================================================================

-- ────────────────────────────────────────────────────────────────────────────
-- 0. EXTENSIONS
-- ────────────────────────────────────────────────────────────────────────────
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- ────────────────────────────────────────────────────────────────────────────
-- 1. TABLES (Dependency-Ordered)
-- ────────────────────────────────────────────────────────────────────────────

-- 1.1 PROFILES (extends auth.users)
CREATE TABLE IF NOT EXISTS profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  email TEXT NOT NULL,
  full_name TEXT,
  avatar_url TEXT,
  role TEXT NOT NULL DEFAULT 'user' CHECK (role IN ('user', 'admin')),
  vip_tier TEXT DEFAULT 'standard',
  vip_expires_at TIMESTAMPTZ,
  kyc_status TEXT DEFAULT 'not_started' CHECK (kyc_status IN ('not_started', 'pending', 'approved', 'rejected')),
  wallet_balance NUMERIC(12,2) DEFAULT 0.00,
  btc_balance NUMERIC(16,8) DEFAULT 0.00000000,
  eth_balance NUMERIC(16,8) DEFAULT 0.00000000,
  usdt_balance NUMERIC(12,2) DEFAULT 0.00,
  realized_pnl NUMERIC(12,2) DEFAULT 0.00,
  unrealized_pnl NUMERIC(12,2) DEFAULT 0.00,
  is_kyc_mandated BOOLEAN DEFAULT false,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Ensure columns & updated VIP tier constraint exist if profiles pre-dated expansion
ALTER TABLE profiles
  ADD COLUMN IF NOT EXISTS wallet_balance NUMERIC(12,2) DEFAULT 0.00,
  ADD COLUMN IF NOT EXISTS btc_balance NUMERIC(16,8) DEFAULT 0.00000000,
  ADD COLUMN IF NOT EXISTS eth_balance NUMERIC(16,8) DEFAULT 0.00000000,
  ADD COLUMN IF NOT EXISTS usdt_balance NUMERIC(12,2) DEFAULT 0.00,
  ADD COLUMN IF NOT EXISTS realized_pnl NUMERIC(12,2) DEFAULT 0.00,
  ADD COLUMN IF NOT EXISTS unrealized_pnl NUMERIC(12,2) DEFAULT 0.00,
  ADD COLUMN IF NOT EXISTS is_kyc_mandated BOOLEAN DEFAULT false,
  ADD COLUMN IF NOT EXISTS vip_expires_at TIMESTAMPTZ;

DO $$
BEGIN
  EXECUTE (
    SELECT 'ALTER TABLE profiles DROP CONSTRAINT ' || quote_ident(conname) || ';'
    FROM pg_constraint
    WHERE conrelid = 'profiles'::regclass
      AND contype = 'c'
      AND pg_get_constraintdef(oid) LIKE '%vip_tier%'
    LIMIT 1
  );
EXCEPTION
  WHEN OTHERS THEN NULL;
END $$;

ALTER TABLE profiles DROP CONSTRAINT IF EXISTS profiles_vip_tier_check;
ALTER TABLE profiles
  ADD CONSTRAINT profiles_vip_tier_check
  CHECK (vip_tier IN ('standard', 'bronze', 'silver', 'gold', 'platinum', 'vip'));

-- 1.2 INVESTMENTS (admin-created funds/opportunities)
CREATE TABLE IF NOT EXISTS investments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  description TEXT,
  category TEXT NOT NULL,
  min_amount NUMERIC(12,2) NOT NULL DEFAULT 1000,
  duration_months INTEGER,
  target_return NUMERIC(5,2),
  risk_level TEXT DEFAULT 'moderate' CHECK (risk_level IN ('low', 'moderate', 'high')),
  status TEXT DEFAULT 'active' CHECK (status IN ('draft', 'active', 'archived')),
  image_url TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 1.3 INVESTMENT HOLDINGS (user positions)
CREATE TABLE IF NOT EXISTS investment_holdings (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  investment_id UUID NOT NULL REFERENCES investments(id),
  amount NUMERIC(12,2) NOT NULL,
  current_value NUMERIC(12,2) NOT NULL,
  status TEXT DEFAULT 'active' CHECK (status IN ('active', 'matured', 'withdrawn')),
  invested_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 1.4 STOCKS (admin-managed market data)
CREATE TABLE IF NOT EXISTS stocks (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  symbol TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL,
  price NUMERIC(10,2) NOT NULL,
  change_percent NUMERIC(6,2) DEFAULT 0,
  market TEXT DEFAULT 'NASDAQ',
  description TEXT,
  icon_url TEXT,
  is_published BOOLEAN DEFAULT true,
  updated_at TIMESTAMPTZ DEFAULT NOW()
);
ALTER TABLE stocks ADD COLUMN IF NOT EXISTS icon_url TEXT;

-- 1.5 WATCHLIST
CREATE TABLE IF NOT EXISTS watchlist (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  stock_id UUID NOT NULL REFERENCES stocks(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(user_id, stock_id)
);

-- 1.6 PORTFOLIO HOLDINGS (stock positions)
CREATE TABLE IF NOT EXISTS portfolio_holdings (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  stock_id UUID NOT NULL REFERENCES stocks(id),
  shares NUMERIC(12,4) NOT NULL,
  avg_cost NUMERIC(10,2) NOT NULL,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 1.7 PRODUCTS / INVENTORY
CREATE TABLE IF NOT EXISTS products (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  category TEXT NOT NULL CHECK (category IN ('vehicles', 'energy', 'accessories')),
  description TEXT,
  price NUMERIC(12,2) NOT NULL,
  image_url TEXT,
  specs JSONB DEFAULT '{}',
  stock_qty INTEGER DEFAULT 0,
  is_available BOOLEAN DEFAULT true,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 1.8 ORDERS
CREATE TABLE IF NOT EXISTS orders (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_number TEXT NOT NULL UNIQUE,
  user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  product_id UUID REFERENCES products(id),
  total NUMERIC(12,2) NOT NULL,
  status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'confirmed', 'processing', 'shipped', 'delivered', 'cancelled')),
  tracking_info TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 1.9 VIP TIERS
CREATE TABLE IF NOT EXISTS vip_tiers (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL UNIQUE,
  price NUMERIC(8,2) NOT NULL DEFAULT 0,
  discount_percent NUMERIC(5,2) DEFAULT 0.00,
  benefits JSONB DEFAULT '[]',
  is_active BOOLEAN DEFAULT true,
  created_at TIMESTAMPTZ DEFAULT NOW()
);
ALTER TABLE vip_tiers ADD COLUMN IF NOT EXISTS discount_percent NUMERIC(5,2) DEFAULT 0.00;

-- 1.10 GIVEAWAYS
CREATE TABLE IF NOT EXISTS giveaways (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  title TEXT NOT NULL,
  description TEXT,
  image_url TEXT,
  starts_at TIMESTAMPTZ NOT NULL,
  ends_at TIMESTAMPTZ NOT NULL,
  status TEXT DEFAULT 'upcoming' CHECK (status IN ('upcoming', 'active', 'ended')),
  winner_id UUID REFERENCES profiles(id) ON DELETE SET NULL,
  entry_fee NUMERIC(10,2) DEFAULT 0,
  max_entries INTEGER,
  eligible_tiers TEXT[],
  prize_value NUMERIC(12,2),
  prize_description TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW()
);
ALTER TABLE giveaways ADD COLUMN IF NOT EXISTS entry_fee NUMERIC(10,2) DEFAULT 0;
ALTER TABLE giveaways ADD COLUMN IF NOT EXISTS max_entries INTEGER;
ALTER TABLE giveaways ADD COLUMN IF NOT EXISTS eligible_tiers TEXT[];
ALTER TABLE giveaways ADD COLUMN IF NOT EXISTS prize_value NUMERIC(12,2);
ALTER TABLE giveaways ADD COLUMN IF NOT EXISTS prize_description TEXT;

-- 1.11 GIVEAWAY ENTRIES
CREATE TABLE IF NOT EXISTS giveaway_entries (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  giveaway_id UUID NOT NULL REFERENCES giveaways(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  is_admin_selected BOOLEAN DEFAULT false,
  paid_amount NUMERIC(10,2) DEFAULT 0,
  notes TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(giveaway_id, user_id)
);
ALTER TABLE giveaway_entries ADD COLUMN IF NOT EXISTS is_admin_selected BOOLEAN DEFAULT false;
ALTER TABLE giveaway_entries ADD COLUMN IF NOT EXISTS paid_amount NUMERIC(10,2) DEFAULT 0;
ALTER TABLE giveaway_entries ADD COLUMN IF NOT EXISTS notes TEXT;

-- 1.12 KYC DOCUMENTS
CREATE TABLE IF NOT EXISTS kyc_documents (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  doc_type TEXT NOT NULL CHECK (doc_type IN ('government_id', 'passport', 'proof_of_address')),
  file_url TEXT NOT NULL,
  status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected')),
  admin_notes TEXT,
  reviewed_by UUID REFERENCES profiles(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  reviewed_at TIMESTAMPTZ
);

-- 1.13 SUPPORT TICKETS
CREATE TABLE IF NOT EXISTS support_tickets (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  ticket_number TEXT NOT NULL UNIQUE,
  user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  subject TEXT NOT NULL,
  category TEXT NOT NULL,
  status TEXT DEFAULT 'open' CHECK (status IN ('open', 'in_progress', 'waiting', 'resolved')),
  priority TEXT DEFAULT 'normal' CHECK (priority IN ('low', 'normal', 'high', 'urgent')),
  assigned_admin UUID REFERENCES profiles(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 1.14 SUPPORT MESSAGES
CREATE TABLE IF NOT EXISTS support_messages (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  ticket_id UUID NOT NULL REFERENCES support_tickets(id) ON DELETE CASCADE,
  sender_id UUID REFERENCES profiles(id) ON DELETE SET NULL,
  message TEXT NOT NULL,
  is_internal BOOLEAN DEFAULT false,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 1.15 NOTIFICATIONS
CREATE TABLE IF NOT EXISTS notifications (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  message TEXT NOT NULL,
  type TEXT NOT NULL,
  is_read BOOLEAN DEFAULT false,
  link TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 1.16 ADMIN ACTIVITY LOGS
CREATE TABLE IF NOT EXISTS admin_activity_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  admin_id UUID REFERENCES profiles(id) ON DELETE SET NULL,
  action TEXT NOT NULL,
  entity_type TEXT NOT NULL,
  entity_id UUID,
  metadata JSONB DEFAULT '{}',
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 1.17 ARTICLES (Learn page)
CREATE TABLE IF NOT EXISTS articles (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  title TEXT NOT NULL,
  slug TEXT NOT NULL UNIQUE,
  content TEXT NOT NULL,
  excerpt TEXT,
  category TEXT NOT NULL,
  cover_image TEXT,
  author TEXT DEFAULT 'Crestwaden Holding',
  reading_time INTEGER DEFAULT 5,
  is_published BOOLEAN DEFAULT true,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 1.18 TRANSACTIONS (unified financial ledger)
CREATE TABLE IF NOT EXISTS transactions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  type TEXT NOT NULL,
  amount NUMERIC(12,2) NOT NULL,
  description TEXT,
  reference_id TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Ensure reference_id supports both UUID strings and text references (e.g. CWH-DEP-...)
DO $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'transactions'
      AND column_name = 'reference_id'
      AND data_type = 'uuid'
  ) THEN
    ALTER TABLE transactions ALTER COLUMN reference_id TYPE TEXT USING reference_id::TEXT;
  END IF;
END $$;

ALTER TABLE transactions DROP CONSTRAINT IF EXISTS transactions_type_check;
ALTER TABLE transactions ADD CONSTRAINT transactions_type_check
  CHECK (type IN ('deposit', 'withdrawal', 'investment', 'order', 'vip_payment', 'reward', 'stock_buy', 'stock_sell', 'real_estate'));

-- 1.19 CRYPTO DEPOSIT ADDRESSES
CREATE TABLE IF NOT EXISTS crypto_addresses (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  currency TEXT NOT NULL UNIQUE,
  network TEXT NOT NULL,
  address TEXT NOT NULL,
  qr_code_url TEXT,
  is_active BOOLEAN DEFAULT true,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 1.20 DEPOSIT REQUESTS
CREATE TABLE IF NOT EXISTS deposit_requests (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  amount NUMERIC(12,2) NOT NULL,
  currency TEXT NOT NULL DEFAULT 'USD',
  tx_hash TEXT,
  proof_url TEXT,
  status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected')),
  admin_notes TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  reviewed_at TIMESTAMPTZ
);

-- 1.21 WITHDRAWAL REQUESTS
CREATE TABLE IF NOT EXISTS withdrawal_requests (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  amount NUMERIC(12,2) NOT NULL,
  currency TEXT NOT NULL DEFAULT 'USD',
  destination_address TEXT NOT NULL,
  status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected')),
  admin_notes TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  reviewed_at TIMESTAMPTZ
);

-- 1.22 RESEND EMAILS (Inbound & Outbound)
CREATE TABLE IF NOT EXISTS resend_emails (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  resend_id TEXT,
  direction TEXT NOT NULL CHECK (direction IN ('inbound', 'outbound')),
  from_email TEXT NOT NULL,
  to_email TEXT NOT NULL,
  subject TEXT NOT NULL,
  body_text TEXT,
  body_html TEXT,
  status TEXT DEFAULT 'sent',
  metadata JSONB DEFAULT '{}',
  in_reply_to TEXT,
  thread_id UUID,
  is_read BOOLEAN DEFAULT false,
  attachments JSONB DEFAULT '[]'::JSONB,
  created_at TIMESTAMPTZ DEFAULT NOW()
);
ALTER TABLE resend_emails ADD COLUMN IF NOT EXISTS in_reply_to TEXT;
ALTER TABLE resend_emails ADD COLUMN IF NOT EXISTS thread_id UUID;
ALTER TABLE resend_emails ADD COLUMN IF NOT EXISTS is_read BOOLEAN DEFAULT false;
ALTER TABLE resend_emails ADD COLUMN IF NOT EXISTS attachments JSONB DEFAULT '[]'::JSONB;

-- 1.23 EMAIL LOGS (Backward compatibility)
CREATE TABLE IF NOT EXISTS email_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  resend_id TEXT,
  direction TEXT DEFAULT 'outbound',
  from_email TEXT DEFAULT 'support@crestwaden.com',
  to_email TEXT,
  recipient TEXT,
  subject TEXT NOT NULL,
  body_text TEXT,
  body_html TEXT,
  template TEXT,
  status TEXT DEFAULT 'sent',
  metadata JSONB DEFAULT '{}',
  in_reply_to TEXT,
  thread_id UUID,
  is_read BOOLEAN DEFAULT false,
  attachments JSONB DEFAULT '[]'::JSONB,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 1.24 AUCTIONS
CREATE TABLE IF NOT EXISTS auctions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  product_id UUID REFERENCES products(id) ON DELETE SET NULL,
  title TEXT NOT NULL,
  subtitle TEXT,
  description TEXT,
  image_url TEXT,
  gallery_urls JSONB DEFAULT '[]'::JSONB,
  starting_price NUMERIC(12,2) NOT NULL,
  reserve_price NUMERIC(12,2) NOT NULL DEFAULT 0.00,
  current_bid NUMERIC(12,2) NOT NULL DEFAULT 0.00,
  min_bid_increment NUMERIC(12,2) NOT NULL DEFAULT 500.00,
  buy_now_price NUMERIC(12,2),
  starts_at TIMESTAMPTZ NOT NULL,
  ends_at TIMESTAMPTZ NOT NULL,
  status TEXT NOT NULL DEFAULT 'live' CHECK (status IN ('draft', 'upcoming', 'live', 'ended', 'cancelled')),
  winner_id UUID REFERENCES profiles(id) ON DELETE SET NULL,
  winning_bid NUMERIC(12,2),
  total_bids INTEGER DEFAULT 0,
  anti_snipe_seconds INTEGER DEFAULT 120,
  specs JSONB DEFAULT '{}'::JSONB,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 1.25 AUCTION BIDS
CREATE TABLE IF NOT EXISTS auction_bids (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  auction_id UUID NOT NULL REFERENCES auctions(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  amount NUMERIC(12,2) NOT NULL,
  status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'outbid', 'won', 'retracted')),
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 1.26 REAL ESTATE PROPERTIES
CREATE TABLE IF NOT EXISTS real_estate_properties (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  title TEXT NOT NULL,
  description TEXT,
  property_type TEXT NOT NULL DEFAULT 'residential' CHECK (property_type IN ('residential', 'commercial', 'land', 'industrial')),
  location TEXT NOT NULL,
  city TEXT NOT NULL,
  country TEXT NOT NULL DEFAULT 'USA',
  total_value NUMERIC(14,2) NOT NULL,
  min_investment NUMERIC(12,2) NOT NULL DEFAULT 500.00,
  total_shares INTEGER NOT NULL DEFAULT 1000,
  available_shares INTEGER NOT NULL DEFAULT 1000,
  price_per_share NUMERIC(10,2) NOT NULL,
  projected_annual_return NUMERIC(5,2) DEFAULT 12.00,
  rental_yield NUMERIC(5,2) DEFAULT 8.50,
  occupancy_rate NUMERIC(5,2) DEFAULT 100.00,
  size_sqft INTEGER,
  bedrooms INTEGER,
  bathrooms INTEGER,
  image_url TEXT,
  gallery_urls JSONB DEFAULT '[]'::JSONB,
  amenities JSONB DEFAULT '[]'::JSONB,
  status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('draft', 'active', 'funded', 'archived')),
  risk_level TEXT NOT NULL DEFAULT 'moderate' CHECK (risk_level IN ('low', 'moderate', 'high')),
  holding_period_months INTEGER DEFAULT 24,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 1.27 REAL ESTATE INVESTMENTS (Fractional Holdings)
CREATE TABLE IF NOT EXISTS real_estate_investments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  property_id UUID NOT NULL REFERENCES real_estate_properties(id) ON DELETE CASCADE,
  shares INTEGER NOT NULL CHECK (shares > 0),
  amount_invested NUMERIC(12,2) NOT NULL CHECK (amount_invested > 0),
  current_value NUMERIC(12,2) NOT NULL,
  status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'exited')),
  invested_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- ────────────────────────────────────────────────────────────────────────────
-- 2. INDEXES
-- ────────────────────────────────────────────────────────────────────────────
CREATE INDEX IF NOT EXISTS idx_investment_holdings_user ON investment_holdings(user_id);
CREATE INDEX IF NOT EXISTS idx_portfolio_holdings_user ON portfolio_holdings(user_id);
CREATE INDEX IF NOT EXISTS idx_orders_user ON orders(user_id);
CREATE INDEX IF NOT EXISTS idx_orders_status ON orders(status);
CREATE INDEX IF NOT EXISTS idx_giveaway_entries_giveaway ON giveaway_entries(giveaway_id);
CREATE INDEX IF NOT EXISTS idx_giveaway_entries_giveaway_user ON giveaway_entries(giveaway_id, user_id);
CREATE INDEX IF NOT EXISTS idx_giveaways_status ON giveaways(status, ends_at);
CREATE INDEX IF NOT EXISTS idx_kyc_documents_user ON kyc_documents(user_id);
CREATE INDEX IF NOT EXISTS idx_support_tickets_user ON support_tickets(user_id);
CREATE INDEX IF NOT EXISTS idx_support_tickets_status ON support_tickets(status);
CREATE INDEX IF NOT EXISTS idx_support_messages_ticket ON support_messages(ticket_id);
CREATE INDEX IF NOT EXISTS idx_notifications_user ON notifications(user_id);
CREATE INDEX IF NOT EXISTS idx_notifications_unread ON notifications(user_id) WHERE is_read = false;
CREATE INDEX IF NOT EXISTS idx_transactions_user ON transactions(user_id);
CREATE INDEX IF NOT EXISTS idx_articles_slug ON articles(slug);
CREATE INDEX IF NOT EXISTS idx_admin_logs_admin ON admin_activity_logs(admin_id);
CREATE INDEX IF NOT EXISTS idx_auctions_status_ends ON auctions(status, ends_at);
CREATE INDEX IF NOT EXISTS idx_auction_bids_auction ON auction_bids(auction_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_resend_emails_direction ON resend_emails(direction, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_re_investments_user ON real_estate_investments(user_id);
CREATE INDEX IF NOT EXISTS idx_re_investments_property ON real_estate_investments(property_id);
CREATE INDEX IF NOT EXISTS idx_re_properties_status ON real_estate_properties(status);
CREATE INDEX IF NOT EXISTS idx_re_properties_type ON real_estate_properties(property_type);

-- ────────────────────────────────────────────────────────────────────────────
-- 3. HELPER FUNCTIONS & TRIGGERS
-- ────────────────────────────────────────────────────────────────────────────

CREATE OR REPLACE FUNCTION is_admin()
RETURNS BOOLEAN AS $$
  SELECT EXISTS (
    SELECT 1 FROM profiles WHERE id = auth.uid() AND role = 'admin'
  );
$$ LANGUAGE sql SECURITY DEFINER STABLE;

CREATE OR REPLACE FUNCTION handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO public.profiles (id, email, full_name)
  VALUES (NEW.id, NEW.email, COALESCE(NEW.raw_user_meta_data->>'full_name', ''))
  ON CONFLICT (id) DO NOTHING;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION handle_new_user();

CREATE OR REPLACE FUNCTION generate_order_number()
RETURNS TRIGGER AS $$
DECLARE seq_num INTEGER;
BEGIN
  SELECT COUNT(*) + 1 INTO seq_num FROM orders;
  NEW.order_number := 'CWH-' || LPAD(seq_num::TEXT, 6, '0');
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS set_order_number ON orders;
CREATE TRIGGER set_order_number
  BEFORE INSERT ON orders
  FOR EACH ROW WHEN (NEW.order_number IS NULL OR NEW.order_number = '')
  EXECUTE FUNCTION generate_order_number();

CREATE OR REPLACE FUNCTION generate_ticket_number()
RETURNS TRIGGER AS $$
DECLARE seq_num INTEGER;
BEGIN
  SELECT COUNT(*) + 1 INTO seq_num FROM support_tickets;
  NEW.ticket_number := 'SUP-' || LPAD(seq_num::TEXT, 4, '0');
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS set_ticket_number ON support_tickets;
CREATE TRIGGER set_ticket_number
  BEFORE INSERT ON support_tickets
  FOR EACH ROW WHEN (NEW.ticket_number IS NULL OR NEW.ticket_number = '')
  EXECUTE FUNCTION generate_ticket_number();

CREATE OR REPLACE FUNCTION update_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DO $$
DECLARE tbl TEXT;
BEGIN
  FOR tbl IN
    SELECT table_name FROM information_schema.columns
    WHERE table_schema = 'public' AND column_name = 'updated_at'
  LOOP
    EXECUTE format(
      'DROP TRIGGER IF EXISTS update_%I_updated_at ON %I; CREATE TRIGGER update_%I_updated_at BEFORE UPDATE ON %I FOR EACH ROW EXECUTE FUNCTION update_updated_at();',
      tbl, tbl, tbl, tbl
    );
  END LOOP;
END;
$$;

-- ────────────────────────────────────────────────────────────────────────────
-- 4. ROW-LEVEL SECURITY (RLS) POLICIES
-- ────────────────────────────────────────────────────────────────────────────

-- PROFILES
ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can view own profile" ON profiles;
CREATE POLICY "Users can view own profile" ON profiles FOR SELECT USING (auth.uid() = id);
DROP POLICY IF EXISTS "Users can update own profile" ON profiles;
CREATE POLICY "Users can update own profile" ON profiles FOR UPDATE USING (auth.uid() = id) WITH CHECK (auth.uid() = id);
DROP POLICY IF EXISTS "Admin can view all profiles" ON profiles;
CREATE POLICY "Admin can view all profiles" ON profiles FOR SELECT USING (is_admin());
DROP POLICY IF EXISTS "Admin can update all profiles" ON profiles;
CREATE POLICY "Admin can update all profiles" ON profiles FOR UPDATE USING (is_admin());
DROP POLICY IF EXISTS "Admin can delete profiles" ON profiles;
CREATE POLICY "Admin can delete profiles" ON profiles FOR DELETE USING (is_admin());
DROP POLICY IF EXISTS "Service role can insert profiles" ON profiles;
CREATE POLICY "Service role can insert profiles" ON profiles FOR INSERT WITH CHECK (true);
DROP POLICY IF EXISTS "Users can insert own profile" ON profiles;
CREATE POLICY "Users can insert own profile" ON profiles FOR INSERT WITH CHECK (auth.uid() = id);

-- INVESTMENTS
ALTER TABLE investments ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Anyone can view active investments" ON investments;
CREATE POLICY "Anyone can view active investments" ON investments FOR SELECT USING (status = 'active' OR is_admin());
DROP POLICY IF EXISTS "Admin can manage investments" ON investments;
CREATE POLICY "Admin can manage investments" ON investments FOR ALL USING (is_admin());

-- INVESTMENT HOLDINGS
ALTER TABLE investment_holdings ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can view own holdings" ON investment_holdings;
CREATE POLICY "Users can view own holdings" ON investment_holdings FOR SELECT USING (auth.uid() = user_id);
DROP POLICY IF EXISTS "Users can create own holdings" ON investment_holdings;
CREATE POLICY "Users can create own holdings" ON investment_holdings FOR INSERT WITH CHECK (auth.uid() = user_id);
DROP POLICY IF EXISTS "Admin can manage all holdings" ON investment_holdings;
CREATE POLICY "Admin can manage all holdings" ON investment_holdings FOR ALL USING (is_admin());

-- STOCKS
ALTER TABLE stocks ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Anyone can view published stocks" ON stocks;
CREATE POLICY "Anyone can view published stocks" ON stocks FOR SELECT USING (is_published = true OR is_admin());
DROP POLICY IF EXISTS "Admin can manage stocks" ON stocks;
CREATE POLICY "Admin can manage stocks" ON stocks FOR ALL USING (is_admin());

-- WATCHLIST
ALTER TABLE watchlist ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can manage own watchlist" ON watchlist;
CREATE POLICY "Users can manage own watchlist" ON watchlist FOR ALL USING (auth.uid() = user_id);

-- PORTFOLIO HOLDINGS
ALTER TABLE portfolio_holdings ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can view own portfolio" ON portfolio_holdings;
CREATE POLICY "Users can view own portfolio" ON portfolio_holdings FOR SELECT USING (auth.uid() = user_id);
DROP POLICY IF EXISTS "Users can manage own portfolio" ON portfolio_holdings;
CREATE POLICY "Users can manage own portfolio" ON portfolio_holdings FOR INSERT WITH CHECK (auth.uid() = user_id);
DROP POLICY IF EXISTS "Users can update own portfolio" ON portfolio_holdings;
CREATE POLICY "Users can update own portfolio" ON portfolio_holdings FOR UPDATE USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);
DROP POLICY IF EXISTS "Admin can manage all portfolios" ON portfolio_holdings;
CREATE POLICY "Admin can manage all portfolios" ON portfolio_holdings FOR ALL USING (is_admin());

-- PRODUCTS
ALTER TABLE products ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Anyone can view available products" ON products;
CREATE POLICY "Anyone can view available products" ON products FOR SELECT USING (is_available = true OR is_admin());
DROP POLICY IF EXISTS "Admin can manage products" ON products;
CREATE POLICY "Admin can manage products" ON products FOR ALL USING (is_admin());

-- ORDERS
ALTER TABLE orders ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can view own orders" ON orders;
CREATE POLICY "Users can view own orders" ON orders FOR SELECT USING (auth.uid() = user_id);
DROP POLICY IF EXISTS "Users can create own orders" ON orders;
CREATE POLICY "Users can create own orders" ON orders FOR INSERT WITH CHECK (auth.uid() = user_id);
DROP POLICY IF EXISTS "Admin can manage all orders" ON orders;
CREATE POLICY "Admin can manage all orders" ON orders FOR ALL USING (is_admin());

-- VIP TIERS
ALTER TABLE vip_tiers ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Anyone can view active tiers" ON vip_tiers;
CREATE POLICY "Anyone can view active tiers" ON vip_tiers FOR SELECT USING (is_active = true OR is_admin());
DROP POLICY IF EXISTS "Admin can manage tiers" ON vip_tiers;
CREATE POLICY "Admin can manage tiers" ON vip_tiers FOR ALL USING (is_admin());

-- GIVEAWAYS
ALTER TABLE giveaways ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Anyone can view active giveaways" ON giveaways;
CREATE POLICY "Anyone can view active giveaways" ON giveaways FOR SELECT USING (status IN ('active', 'ended') OR is_admin());
DROP POLICY IF EXISTS "Admin can manage giveaways" ON giveaways;
CREATE POLICY "Admin can manage giveaways" ON giveaways FOR ALL USING (is_admin());

-- GIVEAWAY ENTRIES
ALTER TABLE giveaway_entries ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can create own entries" ON giveaway_entries;
DROP POLICY IF EXISTS "Admin can view all entries" ON giveaway_entries;
DROP POLICY IF EXISTS "Users can enter giveaways" ON giveaway_entries;
CREATE POLICY "Users can enter giveaways" ON giveaway_entries FOR INSERT WITH CHECK (auth.uid() = user_id);
DROP POLICY IF EXISTS "Users can view own entries" ON giveaway_entries;
CREATE POLICY "Users can view own entries" ON giveaway_entries FOR SELECT USING (auth.uid() = user_id);
DROP POLICY IF EXISTS "Admin can manage giveaway entries" ON giveaway_entries;
CREATE POLICY "Admin can manage giveaway entries" ON giveaway_entries FOR ALL USING (is_admin());

-- KYC DOCUMENTS
ALTER TABLE kyc_documents ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can view own documents" ON kyc_documents;
CREATE POLICY "Users can view own documents" ON kyc_documents FOR SELECT USING (auth.uid() = user_id);
DROP POLICY IF EXISTS "Users can upload own documents" ON kyc_documents;
CREATE POLICY "Users can upload own documents" ON kyc_documents FOR INSERT WITH CHECK (auth.uid() = user_id);
DROP POLICY IF EXISTS "Admin can manage all KYC" ON kyc_documents;
CREATE POLICY "Admin can manage all KYC" ON kyc_documents FOR ALL USING (is_admin());

-- SUPPORT TICKETS
ALTER TABLE support_tickets ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can view own tickets" ON support_tickets;
CREATE POLICY "Users can view own tickets" ON support_tickets FOR SELECT USING (auth.uid() = user_id);
DROP POLICY IF EXISTS "Users can create own tickets" ON support_tickets;
CREATE POLICY "Users can create own tickets" ON support_tickets FOR INSERT WITH CHECK (auth.uid() = user_id);
DROP POLICY IF EXISTS "Users can update own tickets" ON support_tickets;
CREATE POLICY "Users can update own tickets" ON support_tickets FOR UPDATE USING (auth.uid() = user_id);
DROP POLICY IF EXISTS "Admin can manage all tickets" ON support_tickets;
CREATE POLICY "Admin can manage all tickets" ON support_tickets FOR ALL USING (is_admin());

-- SUPPORT MESSAGES
ALTER TABLE support_messages ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can view messages on own tickets" ON support_messages;
CREATE POLICY "Users can view messages on own tickets"
  ON support_messages FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM support_tickets
      WHERE support_tickets.id = support_messages.ticket_id
        AND support_tickets.user_id = auth.uid()
    )
    AND is_internal = false
  );
DROP POLICY IF EXISTS "Users can send messages on own tickets" ON support_messages;
CREATE POLICY "Users can send messages on own tickets"
  ON support_messages FOR INSERT
  WITH CHECK (
    auth.uid() = sender_id
    AND EXISTS (
      SELECT 1 FROM support_tickets
      WHERE support_tickets.id = support_messages.ticket_id
        AND support_tickets.user_id = auth.uid()
    )
  );
DROP POLICY IF EXISTS "Admin can manage all messages" ON support_messages;
CREATE POLICY "Admin can manage all messages" ON support_messages FOR ALL USING (is_admin());

-- NOTIFICATIONS
ALTER TABLE notifications ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can view own notifications" ON notifications;
CREATE POLICY "Users can view own notifications" ON notifications FOR SELECT USING (auth.uid() = user_id);
DROP POLICY IF EXISTS "Users can update own notifications" ON notifications;
CREATE POLICY "Users can update own notifications" ON notifications FOR UPDATE USING (auth.uid() = user_id);
DROP POLICY IF EXISTS "Admin can manage notifications" ON notifications;
CREATE POLICY "Admin can manage notifications" ON notifications FOR ALL USING (is_admin());

-- ADMIN ACTIVITY LOGS
ALTER TABLE admin_activity_logs ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Admin can manage activity logs" ON admin_activity_logs;
CREATE POLICY "Admin can manage activity logs" ON admin_activity_logs FOR ALL USING (is_admin());

-- ARTICLES
ALTER TABLE articles ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Anyone can view published articles" ON articles;
CREATE POLICY "Anyone can view published articles" ON articles FOR SELECT USING (is_published = true OR is_admin());
DROP POLICY IF EXISTS "Admin can manage articles" ON articles;
CREATE POLICY "Admin can manage articles" ON articles FOR ALL USING (is_admin());

-- TRANSACTIONS
ALTER TABLE transactions ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can view own transactions" ON transactions;
CREATE POLICY "Users can view own transactions" ON transactions FOR SELECT USING (auth.uid() = user_id);
DROP POLICY IF EXISTS "Users can create own transactions" ON transactions;
CREATE POLICY "Users can create own transactions" ON transactions FOR INSERT WITH CHECK (auth.uid() = user_id);
DROP POLICY IF EXISTS "Admin can manage all transactions" ON transactions;
CREATE POLICY "Admin can manage all transactions" ON transactions FOR ALL USING (is_admin());

-- CRYPTO ADDRESSES
ALTER TABLE crypto_addresses ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Anyone can view active crypto addresses" ON crypto_addresses;
CREATE POLICY "Anyone can view active crypto addresses" ON crypto_addresses FOR SELECT USING (is_active = true OR is_admin());
DROP POLICY IF EXISTS "Admin can manage crypto addresses" ON crypto_addresses;
CREATE POLICY "Admin can manage crypto addresses" ON crypto_addresses FOR ALL USING (is_admin());

-- DEPOSIT REQUESTS
ALTER TABLE deposit_requests ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can view own deposit requests" ON deposit_requests;
CREATE POLICY "Users can view own deposit requests" ON deposit_requests FOR SELECT USING (auth.uid() = user_id);
DROP POLICY IF EXISTS "Users can create own deposit requests" ON deposit_requests;
CREATE POLICY "Users can create own deposit requests" ON deposit_requests FOR INSERT WITH CHECK (auth.uid() = user_id);
DROP POLICY IF EXISTS "Admin can manage all deposit requests" ON deposit_requests;
CREATE POLICY "Admin can manage all deposit requests" ON deposit_requests FOR ALL USING (is_admin());

-- WITHDRAWAL REQUESTS
ALTER TABLE withdrawal_requests ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can view own withdrawal requests" ON withdrawal_requests;
CREATE POLICY "Users can view own withdrawal requests" ON withdrawal_requests FOR SELECT USING (auth.uid() = user_id);
DROP POLICY IF EXISTS "Users can create own withdrawal requests" ON withdrawal_requests;
CREATE POLICY "Users can create own withdrawal requests" ON withdrawal_requests FOR INSERT WITH CHECK (auth.uid() = user_id);
DROP POLICY IF EXISTS "Admin can manage all withdrawal requests" ON withdrawal_requests;
CREATE POLICY "Admin can manage all withdrawal requests" ON withdrawal_requests FOR ALL USING (is_admin());

-- RESEND EMAILS & EMAIL LOGS
ALTER TABLE resend_emails ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Admin can manage resend emails" ON resend_emails;
CREATE POLICY "Admin can manage resend emails" ON resend_emails FOR ALL USING (is_admin());

ALTER TABLE email_logs ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Admin can manage email logs" ON email_logs;
CREATE POLICY "Admin can manage email logs" ON email_logs FOR ALL USING (is_admin());

-- AUCTIONS
ALTER TABLE auctions ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Anyone can view auctions" ON auctions;
CREATE POLICY "Anyone can view auctions" ON auctions FOR SELECT USING (status IN ('live', 'upcoming', 'ended') OR is_admin());
DROP POLICY IF EXISTS "Admin can manage auctions" ON auctions;
CREATE POLICY "Admin can manage auctions" ON auctions FOR ALL USING (is_admin());

-- AUCTION BIDS
ALTER TABLE auction_bids ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Anyone can view auction bids" ON auction_bids;
CREATE POLICY "Anyone can view auction bids" ON auction_bids FOR SELECT USING (true);
DROP POLICY IF EXISTS "Authenticated users can place bids" ON auction_bids;
CREATE POLICY "Authenticated users can place bids" ON auction_bids FOR INSERT WITH CHECK (auth.uid() = user_id);
DROP POLICY IF EXISTS "Admin can manage all auction bids" ON auction_bids;
CREATE POLICY "Admin can manage all auction bids" ON auction_bids FOR ALL USING (is_admin());

-- REAL ESTATE PROPERTIES
ALTER TABLE real_estate_properties ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Anyone can view active real estate properties" ON real_estate_properties;
CREATE POLICY "Anyone can view active real estate properties" ON real_estate_properties FOR SELECT USING (status = 'active' OR is_admin());
DROP POLICY IF EXISTS "Admin can manage real estate properties" ON real_estate_properties;
CREATE POLICY "Admin can manage real estate properties" ON real_estate_properties FOR ALL USING (is_admin());

-- REAL ESTATE INVESTMENTS
ALTER TABLE real_estate_investments ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can view own real estate investments" ON real_estate_investments;
CREATE POLICY "Users can view own real estate investments" ON real_estate_investments FOR SELECT USING (auth.uid() = user_id OR is_admin());
DROP POLICY IF EXISTS "Users can create own real estate investments" ON real_estate_investments;
CREATE POLICY "Users can create own real estate investments" ON real_estate_investments FOR INSERT WITH CHECK (auth.uid() = user_id);
DROP POLICY IF EXISTS "Admin can manage all real estate investments" ON real_estate_investments;
CREATE POLICY "Admin can manage all real estate investments" ON real_estate_investments FOR ALL USING (is_admin());

-- ────────────────────────────────────────────────────────────────────────────
-- 5. STORAGE BUCKETS & POLICIES
-- ────────────────────────────────────────────────────────────────────────────

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES
  ('kyc-documents', 'kyc-documents', true, 10485760, ARRAY['image/jpeg', 'image/png', 'image/webp', 'image/gif', 'application/pdf']),
  ('product-images', 'product-images', true, 10485760, ARRAY['image/jpeg', 'image/png', 'image/webp', 'image/gif']),
  ('avatars', 'avatars', true, 5242880, ARRAY['image/jpeg', 'image/png', 'image/webp']),
  ('giveaway-images', 'giveaway-images', true, 10485760, ARRAY['image/jpeg', 'image/png', 'image/webp']),
  ('article-images', 'article-images', true, 10485760, ARRAY['image/jpeg', 'image/png', 'image/webp', 'image/gif']),
  ('support-attachments', 'support-attachments', true, 10485760, NULL)
ON CONFLICT (id) DO UPDATE SET
  public = EXCLUDED.public,
  file_size_limit = EXCLUDED.file_size_limit,
  allowed_mime_types = EXCLUDED.allowed_mime_types;

-- Avatars
DROP POLICY IF EXISTS "Users can upload own avatar" ON storage.objects;
CREATE POLICY "Users can upload own avatar" ON storage.objects
  FOR INSERT WITH CHECK (bucket_id = 'avatars' AND (storage.foldername(name))[1] = auth.uid()::TEXT);
DROP POLICY IF EXISTS "Users can update own avatar" ON storage.objects;
CREATE POLICY "Users can update own avatar" ON storage.objects
  FOR UPDATE USING (bucket_id = 'avatars' AND (storage.foldername(name))[1] = auth.uid()::TEXT);
DROP POLICY IF EXISTS "Anyone can view avatars" ON storage.objects;
CREATE POLICY "Anyone can view avatars" ON storage.objects
  FOR SELECT USING (bucket_id = 'avatars');

-- Product images
DROP POLICY IF EXISTS "Anyone can view product images" ON storage.objects;
CREATE POLICY "Anyone can view product images" ON storage.objects
  FOR SELECT USING (bucket_id = 'product-images');
DROP POLICY IF EXISTS "Admin can manage product images" ON storage.objects;
CREATE POLICY "Admin can manage product images" ON storage.objects
  FOR ALL USING (bucket_id = 'product-images' AND EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND role = 'admin'));

-- KYC documents
DROP POLICY IF EXISTS "Users can upload KYC docs" ON storage.objects;
DROP POLICY IF EXISTS "Users can view own KYC docs" ON storage.objects;
DROP POLICY IF EXISTS "Admin can view all KYC docs" ON storage.objects;
DROP POLICY IF EXISTS "Public can view kyc docs" ON storage.objects;
DROP POLICY IF EXISTS "Authenticated users can upload kyc docs" ON storage.objects;
DROP POLICY IF EXISTS "Admin can manage all kyc docs" ON storage.objects;

CREATE POLICY "Public can view kyc docs" ON storage.objects
  FOR SELECT USING (bucket_id = 'kyc-documents');
CREATE POLICY "Authenticated users can upload kyc docs" ON storage.objects
  FOR INSERT WITH CHECK (bucket_id = 'kyc-documents' AND auth.role() = 'authenticated');
CREATE POLICY "Admin can manage all kyc docs" ON storage.objects
  FOR ALL USING (bucket_id = 'kyc-documents' AND EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND role = 'admin'));

-- Article images
DROP POLICY IF EXISTS "Anyone can view article images" ON storage.objects;
CREATE POLICY "Anyone can view article images" ON storage.objects
  FOR SELECT USING (bucket_id = 'article-images');
DROP POLICY IF EXISTS "Admin can manage article images" ON storage.objects;
CREATE POLICY "Admin can manage article images" ON storage.objects
  FOR ALL USING (bucket_id = 'article-images' AND EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND role = 'admin'));

-- Giveaway images
DROP POLICY IF EXISTS "Anyone can view giveaway images" ON storage.objects;
CREATE POLICY "Anyone can view giveaway images" ON storage.objects
  FOR SELECT USING (bucket_id = 'giveaway-images');
DROP POLICY IF EXISTS "Admin can manage giveaway images" ON storage.objects;
CREATE POLICY "Admin can manage giveaway images" ON storage.objects
  FOR ALL USING (bucket_id = 'giveaway-images' AND EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND role = 'admin'));

-- Support attachments
DROP POLICY IF EXISTS "Authenticated users can upload support attachments" ON storage.objects;
CREATE POLICY "Authenticated users can upload support attachments" ON storage.objects
  FOR INSERT WITH CHECK (bucket_id = 'support-attachments' AND auth.role() = 'authenticated');
DROP POLICY IF EXISTS "Public can view support attachments" ON storage.objects;
CREATE POLICY "Public can view support attachments" ON storage.objects
  FOR SELECT USING (bucket_id = 'support-attachments');

-- ────────────────────────────────────────────────────────────────────────────
-- 5.5 SCHEMA GRANTS & AUTH BACKFILL (Prevents PostgREST 403 Permission Errors)
-- ────────────────────────────────────────────────────────────────────────────
GRANT USAGE ON SCHEMA public TO anon, authenticated, service_role;
GRANT SELECT ON ALL TABLES IN SCHEMA public TO anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO authenticated, service_role;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO anon, authenticated, service_role;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA public TO anon, authenticated, service_role;

ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT ON TABLES TO anon;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO authenticated, service_role;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT USAGE, SELECT ON SEQUENCES TO anon, authenticated, service_role;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT EXECUTE ON FUNCTIONS TO anon, authenticated, service_role;

-- Backfill profiles for any auth.users created before triggers were installed
INSERT INTO public.profiles (id, email, full_name)
SELECT id, COALESCE(email, ''), COALESCE(raw_user_meta_data->>'full_name', '')
FROM auth.users
ON CONFLICT (id) DO NOTHING;

-- ────────────────────────────────────────────────────────────────────────────
-- 6. SEED DATA (Idempotent, Crestwaden Holding Branded)
-- ────────────────────────────────────────────────────────────────────────────

-- 6.1 5-Tier VIP System
INSERT INTO vip_tiers (name, price, discount_percent, benefits, is_active) VALUES
  ('Standard', 0.00, 0.00, '["Standard access to public markets", "Basic portfolio tracking", "Community support"]'::JSONB, true),
  ('Bronze', 122.00, 5.00, '["5% off all investments & inventory", "Priority trade execution", "Monthly market digest"]'::JSONB, true),
  ('Silver', 499.00, 10.00, '["10% off all investments & inventory", "Direct analyst chat", "Early giveaway entries"]'::JSONB, true),
  ('Gold', 1499.00, 18.00, '["18% off all investments & inventory", "Exclusive private deal flow", "Dedicated wealth manager"]'::JSONB, true),
  ('Platinum', 5000.00, 25.00, '["25% off all investments & inventory", "0% trading fee surcharge", "Annual Crestwaden executive retreat invite", "24/7 Apex support"]'::JSONB, true)
ON CONFLICT (name) DO UPDATE SET
  price = EXCLUDED.price,
  discount_percent = EXCLUDED.discount_percent,
  benefits = EXCLUDED.benefits,
  is_active = EXCLUDED.is_active;

-- 6.2 Crypto Deposit Addresses
INSERT INTO crypto_addresses (currency, network, address) VALUES
  ('BTC', 'Bitcoin Network', 'bc1qxy2kgdygjrsqtzq2n0yrf2493p83kkfjhx0wlh'),
  ('ETH', 'Ethereum (ERC20)', '0x71C7656EC7ab88b098defB751B7401B5f6d8976F'),
  ('USDT', 'Tron (TRC20)', 'TXk28cK9xP9N4mF6VzW9g1aBc3dE5f6G7H'),
  ('SOL', 'Solana Network', '7xKXtg2CW87d97TXJSDyf1p5EdTMN32n5F2')
ON CONFLICT (currency) DO NOTHING;

-- 6.3 Stocks
INSERT INTO stocks (symbol, name, price, change_percent, market, description) VALUES
  ('TSLA', 'Tesla, Inc.', 248.42, 2.15, 'NASDAQ', 'Electric vehicles, energy storage, and solar panel manufacturing.'),
  ('NVDA', 'NVIDIA Corporation', 875.23, 3.25, 'NASDAQ', 'Graphics processing units and AI computing platforms.'),
  ('AAPL', 'Apple Inc.', 228.40, 0.82, 'NASDAQ', 'Consumer electronics, software, and services.'),
  ('GOOGL', 'Alphabet Inc.', 178.35, 1.45, 'NASDAQ', 'Internet services, cloud computing, and AI research.'),
  ('AMZN', 'Amazon.com Inc.', 192.80, 1.92, 'NASDAQ', 'E-commerce, cloud computing, and digital streaming.'),
  ('MSFT', 'Microsoft Corp.', 428.50, 0.65, 'NASDAQ', 'Software, cloud services, and enterprise solutions.')
ON CONFLICT (symbol) DO NOTHING;

-- 6.4 Investments (Fixed-UUID concept opportunities + core funds)
INSERT INTO investments (id, name, description, category, min_amount, duration_months, target_return, risk_level, status, image_url) VALUES
  (
    'e0100000-0000-4000-8000-000000000001',
    'Crestwaden Performance Concept Syndicate',
    'Illustrative private syndicate opportunity for the Crestwaden performance vehicle concept. Sample project content only.',
    'Automotive', 2500.00, 18, 28.50, 'moderate', 'active', '/placeholder.jpg'
  ),
  (
    'e0100000-0000-4000-8000-000000000002',
    'Active Suction Fan & Ground-Effect R&D Fund',
    'High-alpha development fund commercializing proprietary underbody vacuum turbine technology, generating 4,000+ lbs of downforce for unprecedented cornering grip, wall-scaling, and inverted dynamics.',
    'Technology', 5000.00, 24, 34.00, 'high', 'active', '/placeholder.jpg'
  ),
  (
    'e0100000-0000-4000-8000-000000000003',
    'High-Pressure Cold-Gas Supercharger Network (10k PSI)',
    'Illustrative charging infrastructure project concept supporting high-performance electric vehicles.',
    'Energy', 1000.00, 12, 21.00, 'low', 'active', '/placeholder.jpg'
  )
ON CONFLICT (id) DO UPDATE SET
  name = EXCLUDED.name,
  description = EXCLUDED.description,
  category = EXCLUDED.category,
  min_amount = EXCLUDED.min_amount,
  duration_months = EXCLUDED.duration_months,
  target_return = EXCLUDED.target_return,
  risk_level = EXCLUDED.risk_level,
  status = EXCLUDED.status,
  image_url = EXCLUDED.image_url;

INSERT INTO investments (name, description, category, min_amount, duration_months, target_return, risk_level, status)
SELECT v.name, v.description, v.category, v.min_amount, v.duration_months, v.target_return, v.risk_level, v.status
FROM (VALUES
  ('Crestwaden Growth Fund', 'Illustrative diversified growth opportunity for portfolio demonstration.', 'technology', 5000.00, 24, 18.50, 'moderate', 'active'),
  ('Clean Energy Portfolio', 'Diversified portfolio of renewable energy and sustainability-focused assets.', 'energy', 2500.00, 12, 12.00, 'low', 'active'),
  ('AI & Autonomous Tech', 'Concentrated exposure to artificial intelligence and autonomous driving technology leaders.', 'technology', 10000.00, 36, 25.00, 'high', 'active'),
  ('EV Infrastructure', 'Investment in charging networks, battery technology, and EV infrastructure buildout.', 'automotive', 3000.00, 18, 15.00, 'moderate', 'active'),
  ('Sustainable Future Fund', 'Broad market fund investing in companies meeting strict ESG criteria.', 'sustainability', 1000.00, 12, 10.00, 'low', 'active')
) AS v(name, description, category, min_amount, duration_months, target_return, risk_level, status)
WHERE NOT EXISTS (SELECT 1 FROM investments i WHERE i.name = v.name);

-- 6.5 Products (Vehicles & Energy)
INSERT INTO products (id, name, category, description, price, image_url, stock_qty, is_available, specs) VALUES
  (
    'd0100000-0000-4000-8000-000000000001',
    'Crestwaden Performance Concept',
    'vehicles',
    'Illustrative electric performance vehicle concept. Sample product content for the Crestwaden Holding portfolio project.',
    250000.00, '/placeholder.jpg', 5, true,
    '{"acceleration": "0-60 mph < 1.0s", "top_speed": "250+ mph", "range": "620 miles (Electric Only)", "propulsion": "Tri-Motor AWD + 10 Cold-Gas Thrusters", "fans": "Dual 25,000 RPM Vacuum Fans", "seating": "4 (2+2 Aero Config)"}'::JSONB
  )
ON CONFLICT (id) DO UPDATE SET
  name = EXCLUDED.name,
  description = EXCLUDED.description,
  price = EXCLUDED.price,
  image_url = EXCLUDED.image_url,
  specs = EXCLUDED.specs;

INSERT INTO products (name, category, description, price, stock_qty, is_available, specs)
SELECT v.name, v.category, v.description, v.price, v.stock_qty, v.is_available, v.specs
FROM (VALUES
  ('Executive Electric Sedan', 'vehicles', 'Illustrative premium electric sedan with long-range performance.', 79990.00, 15, true, '{"range": "405 mi", "acceleration": "1.99s 0-60", "top_speed": "200 mph", "drive": "AWD", "seating": "5"}'::JSONB),
  ('Performance Electric Sedan', 'vehicles', 'Illustrative electric sedan designed for everyday use.', 49990.00, 42, true, '{"range": "358 mi", "acceleration": "3.1s 0-60", "top_speed": "162 mph", "drive": "AWD", "seating": "5"}'::JSONB),
  ('Executive Electric SUV', 'vehicles', 'Illustrative full-size electric SUV with versatile seating.', 119990.00, 8, true, '{"range": "348 mi", "acceleration": "2.5s 0-60", "top_speed": "163 mph", "drive": "AWD", "seating": "7"}'::JSONB),
  ('Compact Electric SUV', 'vehicles', 'Illustrative compact electric SUV with versatile cargo space.', 54990.00, 35, true, '{"range": "310 mi", "acceleration": "3.5s 0-60", "top_speed": "155 mph", "drive": "AWD", "seating": "7"}'::JSONB),
  ('Utility Electric Pickup', 'vehicles', 'Illustrative electric utility pickup designed for durability.', 99990.00, 5, true, '{"range": "340 mi", "acceleration": "2.6s 0-60", "top_speed": "130 mph", "drive": "AWD", "payload": "2,500 lbs"}'::JSONB),
  ('Home Battery System', 'energy', 'Illustrative home battery system for backup power.', 11500.00, 100, true, '{"capacity": "13.5 kWh", "power": "5 kW continuous", "warranty": "10 years"}'::JSONB),
  ('Integrated Solar Roofing', 'energy', 'Illustrative integrated solar roofing system.', 35000.00, 25, true, '{"warranty": "25 years", "power": "8 kW", "type": "Integrated tiles"}'::JSONB)
) AS v(name, category, description, price, stock_qty, is_available, specs)
WHERE NOT EXISTS (SELECT 1 FROM products p WHERE p.name = v.name);

-- 6.6 Auctions
INSERT INTO auctions (
  id, title, subtitle, description, image_url, gallery_urls,
  starting_price, reserve_price, current_bid, min_bid_increment, buy_now_price,
  starts_at, ends_at, status, total_bids, specs
) VALUES
  (
    'a0100000-0000-4000-8000-000000000001',
    'Crestwaden Performance Concept — Founders Edition #001',
    'Interactive Concept Showcase • Limited Edition • Member Benefits',
    'Illustrative concept vehicle auction listing for the Crestwaden Holding portfolio project. Product details, images, and pricing are sample content and do not represent a production vehicle or an investment offer.',
    '/placeholder.jpg', '["/placeholder.jpg"]'::JSONB,
    250000.00, 300000.00, 325000.00, 5000.00, 500000.00,
    NOW() - INTERVAL '1 day', NOW() + INTERVAL '6 days', 'live', 14,
    '{"Design": "Interactive 3D concept model", "Edition": "Founders Edition #001", "Availability": "Sample listing"}'::JSONB
  )
ON CONFLICT (id) DO UPDATE SET
  title = EXCLUDED.title,
  subtitle = EXCLUDED.subtitle,
  description = EXCLUDED.description,
  image_url = EXCLUDED.image_url,
  gallery_urls = EXCLUDED.gallery_urls,
  current_bid = EXCLUDED.current_bid,
  status = EXCLUDED.status,
  specs = EXCLUDED.specs;

INSERT INTO auctions (
  title, subtitle, description, image_url, gallery_urls,
  starting_price, reserve_price, current_bid, min_bid_increment, buy_now_price,
  starts_at, ends_at, status, total_bids, specs
)
SELECT v.title, v.subtitle, v.description, v.image_url, v.gallery_urls,
       v.starting_price, v.reserve_price, v.current_bid, v.min_bid_increment, v.buy_now_price,
       v.starts_at, v.ends_at, v.status, v.total_bids, v.specs
FROM (VALUES
  (
    '2026 Crestwaden Utility EV Founders Edition #001',
    'Tri-Motor AWD &bull; Laser Etched VIN 00001 &bull; 845 HP',
    'Illustrative limited-edition electric utility vehicle auction listing. Product details, images, and pricing are sample content for the Crestwaden Holding portfolio project.',
    'https://images.unsplash.com/photo-1563720223185-11003d516935?w=1200&auto=format&fit=crop&q=80',
    '["https://images.unsplash.com/photo-1563720223185-11003d516935?w=1200&auto=format&fit=crop&q=80", "https://images.unsplash.com/photo-1617788138017-80ad40651399?w=1200&auto=format&fit=crop&q=80"]'::JSONB,
    95000.00, 115000.00, 118500.00, 1000.00, 145000.00,
    NOW() - INTERVAL '2 days', NOW() + INTERVAL '3 days', 'live', 7,
    '{"0-60 mph": "2.6s (Beast Mode)", "Top Speed": "130 mph", "Range": "320 mi est.", "Peak Power": "845 hp", "Towing Capacity": "11,000 lbs", "VIN": "7G2CEBEA8RA000001", "Odometer": "12 miles"}'::JSONB
  ),
  (
    '2026 Crestwaden Executive Sedan — Apex Track Edition',
    'Tri-Motor 1,020 HP &bull; Carbon-Ceramic Brakes &bull; Ultra Red',
    'Illustrative performance sedan auction listing with a track-inspired design package. Product details, images, and pricing are sample content.',
    'https://images.unsplash.com/photo-1617788138017-80ad40651399?w=1200&auto=format&fit=crop&q=80',
    '["https://images.unsplash.com/photo-1617788138017-80ad40651399?w=1200&auto=format&fit=crop&q=80"]'::JSONB,
    89000.00, 105000.00, 106500.00, 1000.00, 130000.00,
    NOW() - INTERVAL '1 day', NOW() + INTERVAL '4 days', 'live', 4,
    '{"0-60 mph": "1.99s", "Top Speed": "200 mph", "Range": "359 mi", "Peak Power": "1,020 hp", "Brakes": "Carbon Ceramic 410mm", "VIN": "5YJSA1E68RF928192", "Odometer": "45 miles"}'::JSONB
  ),
  (
    '2008 Crestwaden Electric Roadster Heritage Edition #042',
    'Historic Collector Slot &bull; Radiance Red Metallic &bull; Collector Grade',
    'Illustrative heritage electric roadster auction listing. Product details, images, and pricing are sample content for this portfolio project.',
    'https://images.unsplash.com/photo-1542282088-72c9c27ed0cd?w=1200&auto=format&fit=crop&q=80',
    '["https://images.unsplash.com/photo-1542282088-72c9c27ed0cd?w=1200&auto=format&fit=crop&q=80"]'::JSONB,
    120000.00, 140000.00, 142000.00, 2500.00, 180000.00,
    NOW() - INTERVAL '3 days', NOW() + INTERVAL '2 days', 'live', 9,
    '{"0-60 mph": "3.9s", "Top Speed": "125 mph", "Range": "244 mi", "Transmission": "Single-Speed BorgWarner", "VIN": "SFZRE21B88A000042", "Odometer": "8,420 miles"}'::JSONB
  )
) AS v(title, subtitle, description, image_url, gallery_urls, starting_price, reserve_price, current_bid, min_bid_increment, buy_now_price, starts_at, ends_at, status, total_bids, specs)
WHERE NOT EXISTS (SELECT 1 FROM auctions a WHERE a.title = v.title);

-- 6.7 Giveaways
INSERT INTO giveaways (title, description, starts_at, ends_at, status)
SELECT v.title, v.description, v.starts_at, v.ends_at, v.status
FROM (VALUES
  ('Performance Sedan Giveaway', 'Illustrative member giveaway. Prize details are sample content.', NOW(), NOW() + INTERVAL '30 days', 'active'),
  ('Utility Vehicle Giveaway', 'Illustrative member giveaway. Prize details are sample content.', NOW() + INTERVAL '15 days', NOW() + INTERVAL '60 days', 'upcoming')
) AS v(title, description, starts_at, ends_at, status)
WHERE NOT EXISTS (SELECT 1 FROM giveaways g WHERE g.title = v.title);

-- 6.8 Articles
INSERT INTO articles (title, slug, content, excerpt, category, reading_time, is_published) VALUES
  ('The Future of Sustainable Energy', 'future-sustainable-energy',
   'Sustainable energy is no longer a distant dream — it is an economic imperative. Solar, wind, and battery storage technologies have reached cost parity with fossil fuels in most markets worldwide. This shift represents one of the largest investment opportunities of the century.',
   'Explore developments in sustainable energy and innovative energy solutions.',
   'energy', 8, true),
  ('Understanding Public Equities', 'understanding-public-equities',
   'Public equities represent ownership interests in listed companies. This introductory guide explains market pricing, volatility, and the risks involved in equity investing.',
   'An introductory guide to public equity markets and their risks.',
   'investing', 12, true),
  ('AI and the Future of Driving', 'ai-future-driving',
   'Autonomous driving represents the convergence of artificial intelligence, sensor technology, and software engineering. This overview explains the technologies and risks involved.',
   'Explore autonomous vehicle technologies and their impact on transportation.',
   'technology', 10, true),
  ('How EV Markets Work', 'how-ev-markets-work',
   'The electric vehicle market is experiencing exponential growth globally. Understanding the dynamics of this market — from battery supply chains to charging infrastructure — is essential for any modern investor.',
   'A comprehensive overview of electric vehicle market dynamics and investment implications.',
   'markets', 7, true),
  ('Energy Storage Explained', 'energy-storage-explained',
   'Energy storage is the missing piece in the renewable energy puzzle. Battery technology, particularly lithium-ion and emerging solid-state batteries, is enabling a world where clean energy can be stored and dispatched on demand.',
   'Understanding battery technology and its role in the energy transition.',
   'sustainability', 6, true)
ON CONFLICT (slug) DO NOTHING;

-- 6.9 Real Estate Properties
INSERT INTO real_estate_properties (
  id, title, description, property_type, location, city, country,
  total_value, min_investment, total_shares, available_shares, price_per_share,
  projected_annual_return, rental_yield, occupancy_rate, size_sqft, bedrooms, bathrooms,
  image_url, gallery_urls, amenities, status, risk_level, holding_period_months
) VALUES
(
  'e1a10001-0000-0000-0000-000000000001',
  'Crestwaden Innovation District Luxury Lofts',
  'Illustrative multi-family residential investment listing in Austin with renewable energy and battery storage amenities. Sample project content only.',
  'residential', '13101 Harold Green Rd', 'Austin, TX', 'USA',
  3500000.00, 500.00, 7000, 4950, 500.00,
  14.20, 9.40, 98.50, 42000, 24, 28,
  'https://images.unsplash.com/photo-1545324418-cc1a3fa10c00?auto=format&fit=crop&w=1200&q=80',
  '["https://images.unsplash.com/photo-1512917774080-9991f1c4c750?auto=format&fit=crop&w=1200&q=80","https://images.unsplash.com/photo-1600585154340-be6161a56a0c?auto=format&fit=crop&w=1200&q=80"]'::JSONB,
  '["Rooftop Solar & Battery Microgrid", "EV Charging Hub", "Rooftop Executive Lounge", "Biometric Access Control", "24/7 Security Patrol"]'::JSONB,
  'active', 'low', 36
),
(
  'e1a10001-0000-0000-0000-000000000002',
  'Fremont Advanced Mobility Tech Center',
  'Class-A commercial research campus leased by tier-1 EV suppliers, autonomous sensor labs, and robotics innovators in Silicon Valley East Bay.',
  'commercial', '45500 Fremont Blvd', 'Fremont, CA', 'USA',
  8200000.00, 1000.00, 8200, 6120, 1000.00,
  16.80, 10.20, 100.00, 95000, NULL, NULL,
  'https://images.unsplash.com/photo-1486406146926-c627a92ad1ab?auto=format&fit=crop&w=1200&q=80',
  '["https://images.unsplash.com/photo-1497366216548-37526070297c?auto=format&fit=crop&w=1200&q=80","https://images.unsplash.com/photo-1497215728101-856f4ea42174?auto=format&fit=crop&w=1200&q=80"]'::JSONB,
  '["Triple-Net (NNN) Corporate Lease", "Heavy Industrial 3-Phase Power", "High-Bay Cleanrooms", "Megapack Energy Backup", "Fiber Backbone"]'::JSONB,
  'active', 'low', 48
),
(
  'e1a10001-0000-0000-0000-000000000003',
  'Nevada Gigawatt Solar & Lithium Reserve',
  'Strategic 1,200-acre renewable energy and mineral parcel in Storey County, Nevada. Master-zoned for utility-scale solar generation, lithium brine storage, and battery recycling logistics.',
  'land', 'USA Parkway Corridor', 'Reno / Tahoe, NV', 'USA',
  4800000.00, 750.00, 6400, 5100, 750.00,
  18.50, 7.80, 100.00, 52272000, NULL, NULL,
  'https://images.unsplash.com/photo-1509391365360-2e959784a276?auto=format&fit=crop&w=1200&q=80',
  '["https://images.unsplash.com/photo-1473341304170-971dccb5ac1e?auto=format&fit=crop&w=1200&q=80"]'::JSONB,
  '["Master Utility Zoned", "Substation Interconnection Rights", "Federal Clean Energy Grant Eligibility", "Long-term Land Lease Backing"]'::JSONB,
  'active', 'moderate', 60
),
(
  'e1a10001-0000-0000-0000-000000000004',
  'Berlin Brandenburg Automated Logistics Park',
  'High-throughput robotic fulfillment and containerized distribution hub situated along the Trans-European freight corridor supporting Giga Berlin supply chains.',
  'industrial', 'Grünheide Logistics Blvd', 'Berlin', 'Germany',
  6500000.00, 500.00, 13000, 9800, 500.00,
  13.90, 8.90, 97.00, 110000, NULL, NULL,
  'https://images.unsplash.com/photo-1586528116311-ad8dd3c8310d?auto=format&fit=crop&w=1200&q=80',
  '["https://images.unsplash.com/photo-1587293852726-70cdb56c2866?auto=format&fit=crop&w=1200&q=80"]'::JSONB,
  '["Fully Automated Rail Spur", "Cross-Dock Configuration", "Solar Canopy Rooftop", "EU Green Building Certified", "Tier-1 10-year Leases"]'::JSONB,
  'active', 'low', 36
)
ON CONFLICT (id) DO NOTHING;

-- 6.10 Legacy Rebrand Alignment (for upgrades from pre-rebrand databases)
UPDATE investments
SET name = 'Crestwaden Growth Fund',
    description = 'Illustrative diversified growth opportunity for portfolio demonstration.'
WHERE name = 'Tesla Growth Fund';

UPDATE products
SET name = CASE name
      WHEN 'Model S' THEN 'Executive Electric Sedan'
      WHEN 'Model 3' THEN 'Performance Electric Sedan'
      WHEN 'Model X' THEN 'Executive Electric SUV'
      WHEN 'Model Y' THEN 'Compact Electric SUV'
      WHEN 'Cybertruck' THEN 'Utility Electric Pickup'
      WHEN 'Powerwall' THEN 'Home Battery System'
      WHEN 'Solar Roof' THEN 'Integrated Solar Roofing'
      ELSE name
    END
WHERE name IN ('Model S', 'Model 3', 'Model X', 'Model Y', 'Cybertruck', 'Powerwall', 'Solar Roof');

UPDATE auctions
SET title = '2026 Crestwaden Utility EV Founders Edition #001'
WHERE title = '2026 Cybertruck Cyberbeast Foundation Series #001';

UPDATE auctions
SET title = '2026 Crestwaden Executive Sedan — Apex Track Edition'
WHERE title = '2026 Model S Plaid — Apex Carbon Track Edition';

UPDATE auctions
SET title = '2008 Crestwaden Electric Roadster Heritage Edition #042'
WHERE title = '2008 Tesla Roadster Signature 100 Edition #042';

UPDATE giveaways
SET title = 'Performance Sedan Giveaway'
WHERE title = 'Model 3 Performance Giveaway';

UPDATE giveaways
SET title = 'Utility Vehicle Giveaway'
WHERE title = 'Tesla Cybertruck Giveaway';

UPDATE articles
SET title = 'Understanding Public Equities',
    slug = 'understanding-public-equities',
    content = 'Public equities represent ownership interests in listed companies. This introductory guide explains market pricing, volatility, and the risks involved.',
    excerpt = 'An introductory guide to public equity markets and their risks.'
WHERE slug = 'understanding-tesla-stock'
  AND NOT EXISTS (SELECT 1 FROM articles WHERE slug = 'understanding-public-equities');
