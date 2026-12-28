-- ============================================================
-- Crestwaden Holding — Performance Vehicle Concept Showcase
-- Run this in your Supabase SQL Editor
-- ============================================================

-- 1. SEED EARLY INVESTMENT OPPORTUNITIES
INSERT INTO investments (
  id,
  name,
  description,
  category,
  min_amount,
  duration_months,
  target_return,
  risk_level,
  status,
  image_url
) VALUES
  (
    'e0100000-0000-4000-8000-000000000001',
    'Crestwaden Performance Concept Syndicate',
    'Illustrative private syndicate opportunity for the Crestwaden performance vehicle concept. Sample project content only.',
    'Automotive',
    2500.00,
    18,
    28.50,
    'moderate',
    'active',
    '/placeholder.jpg'
  ),
  (
    'e0100000-0000-4000-8000-000000000002',
    'Active Suction Fan & Ground-Effect R&D Fund',
    'High-alpha development fund commercializing proprietary underbody vacuum turbine technology, generating 4,000+ lbs of downforce for unprecedented cornering grip, wall-scaling, and inverted dynamics.',
    'Technology',
    5000.00,
    24,
    34.00,
    'high',
    'active',
    '/placeholder.jpg'
  ),
  (
    'e0100000-0000-4000-8000-000000000003',
    'High-Pressure Cold-Gas Supercharger Network (10k PSI)',
    'Illustrative charging infrastructure project concept supporting high-performance electric vehicles.',
    'Energy',
    1000.00,
    12,
    21.00,
    'low',
    'active',
    '/placeholder.jpg'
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

-- 2. SEED PREMIER ROADSTER SPACEX FOUNDERS AUCTION
INSERT INTO auctions (
  id,
  title,
  subtitle,
  description,
  image_url,
  gallery_urls,
  starting_price,
  reserve_price,
  current_bid,
  min_bid_increment,
  buy_now_price,
  starts_at,
  ends_at,
  status,
  total_bids,
  specs
) VALUES
  (
    'a0100000-0000-4000-8000-000000000001',
    'Crestwaden Performance Concept — Founders Edition #001',
    'Interactive Concept Showcase • Limited Edition • Member Benefits',
    'Illustrative concept vehicle auction listing for the Crestwaden Holding portfolio project. Product details, images, and pricing are sample content and do not represent a production vehicle or an investment offer.',
    '/placeholder.jpg',
    '["/placeholder.jpg"]'::JSONB,
    250000.00,
    300000.00,
    325000.00,
    5000.00,
    500000.00,
    NOW() - INTERVAL '1 day',
    NOW() + INTERVAL '6 days',
    'live',
    14,
    '{
      "0-60 mph": "Concept specification",
      "Top Speed": "Concept specification",
      "Design": "Interactive 3D concept model",
      "Edition": "Founders Edition #001",
      "Availability": "Sample listing"
    }'::JSONB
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

-- 3. SEED PRODUCTION PRODUCT INVENTORY ENTRY
INSERT INTO products (
  id,
  name,
  category,
  description,
  price,
  image_url,
  stock_qty,
  is_available,
  specs
) VALUES
  (
    'd0100000-0000-4000-8000-000000000001',
    'Crestwaden Performance Concept',
    'vehicles',
    'Illustrative electric performance vehicle concept. Sample product content for the Crestwaden Holding portfolio project.',
    250000.00,
    '/placeholder.jpg',
    5,
    true,
    '{
      "acceleration": "0-60 mph < 1.0s",
      "top_speed": "250+ mph",
      "range": "620 miles (Electric Only)",
      "propulsion": "Tri-Motor AWD + 10 Cold-Gas Thrusters",
      "fans": "Dual 25,000 RPM Vacuum Fans",
      "seating": "4 (2+2 Aero Config)"
    }'::JSONB
  )
ON CONFLICT (id) DO UPDATE SET
  name = EXCLUDED.name,
  description = EXCLUDED.description,
  price = EXCLUDED.price,
  image_url = EXCLUDED.image_url,
  specs = EXCLUDED.specs;
