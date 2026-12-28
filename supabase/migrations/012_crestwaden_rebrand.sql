-- Align existing sample records with the Crestwaden Holding identity.
-- Public-market securities such as TSLA remain valid market instruments.

BEGIN;

CREATE OR REPLACE FUNCTION generate_order_number()
RETURNS TRIGGER AS $$
DECLARE seq_num INTEGER;
BEGIN
  SELECT COUNT(*) + 1 INTO seq_num FROM orders;
  NEW.order_number := 'CWH-' || LPAD(seq_num::TEXT, 6, '0');
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

UPDATE investments
SET name = 'Crestwaden Growth Fund',
    description = 'Illustrative diversified growth opportunity for portfolio demonstration.'
WHERE name = 'Tesla Growth Fund';

UPDATE investments
SET name = 'Crestwaden Performance Concept Syndicate',
    description = 'Illustrative private syndicate opportunity for the Crestwaden performance vehicle concept. Sample project content only.'
WHERE id = 'e0100000-0000-4000-8000-000000000001';

UPDATE investments
SET description = 'Illustrative charging infrastructure project concept supporting high-performance electric vehicles.'
WHERE id = 'e0100000-0000-4000-8000-000000000003';

UPDATE investments
SET image_url = '/placeholder.jpg'
WHERE id IN (
  'e0100000-0000-4000-8000-000000000001',
  'e0100000-0000-4000-8000-000000000002',
  'e0100000-0000-4000-8000-000000000003'
);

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
    END,
    description = CASE name
      WHEN 'Model S' THEN 'Illustrative premium electric sedan with long-range performance.'
      WHEN 'Model 3' THEN 'Illustrative electric sedan designed for everyday use.'
      WHEN 'Model X' THEN 'Illustrative full-size electric SUV with versatile seating.'
      WHEN 'Model Y' THEN 'Illustrative compact electric SUV with versatile cargo space.'
      WHEN 'Cybertruck' THEN 'Illustrative electric utility pickup designed for durability.'
      WHEN 'Powerwall' THEN 'Illustrative home battery system for backup power.'
      WHEN 'Solar Roof' THEN 'Illustrative integrated solar roofing system.'
      ELSE description
    END
WHERE name IN ('Model S', 'Model 3', 'Model X', 'Model Y', 'Cybertruck', 'Powerwall', 'Solar Roof');

UPDATE products
SET name = 'Crestwaden Performance Concept',
    description = 'Illustrative electric performance vehicle concept. Sample product content for the Crestwaden Holding portfolio project.',
    image_url = '/placeholder.jpg'
WHERE id = 'd0100000-0000-4000-8000-000000000001';

UPDATE auctions
SET title = '2026 Crestwaden Utility EV Founders Edition #001',
    description = 'Illustrative limited-edition electric utility vehicle auction listing. Product details, images, and pricing are sample content for the Crestwaden Holding portfolio project.'
WHERE title = '2026 Cybertruck Cyberbeast Foundation Series #001';

UPDATE auctions
SET title = '2026 Crestwaden Executive Sedan — Apex Track Edition',
    description = 'Illustrative performance sedan auction listing with a track-inspired design package. Product details, images, and pricing are sample content.'
WHERE title = '2026 Model S Plaid — Apex Carbon Track Edition';

UPDATE auctions
SET title = '2008 Crestwaden Electric Roadster Heritage Edition #042',
    description = 'Illustrative heritage electric roadster auction listing. Product details, images, and pricing are sample content for this portfolio project.'
WHERE title = '2008 Tesla Roadster Signature 100 Edition #042';

UPDATE auctions
SET title = 'Crestwaden Performance Concept — Founders Edition #001',
    subtitle = 'Interactive Concept Showcase • Limited Edition • Member Benefits',
    description = 'Illustrative concept vehicle auction listing for the Crestwaden Holding portfolio project. Product details, images, and pricing are sample content and do not represent a production vehicle or an investment offer.',
    image_url = '/placeholder.jpg',
    gallery_urls = '["/placeholder.jpg"]'::JSONB,
    specs = '{"Design": "Interactive 3D concept model", "Edition": "Founders Edition #001", "Availability": "Sample listing"}'::JSONB
WHERE id = 'a0100000-0000-4000-8000-000000000001';

UPDATE giveaways
SET title = 'Performance Sedan Giveaway',
    description = 'Illustrative member giveaway. Prize details are sample content.'
WHERE title = 'Model 3 Performance Giveaway';

UPDATE giveaways
SET title = 'Utility Vehicle Giveaway',
    description = 'Illustrative member giveaway. Prize details are sample content.'
WHERE title = 'Tesla Cybertruck Giveaway';

UPDATE articles
SET excerpt = 'Explore developments in sustainable energy and innovative energy solutions.'
WHERE title = 'The Future of Sustainable Energy';

UPDATE articles
SET title = 'Understanding Public Equities',
    slug = 'understanding-public-equities',
    content = 'Public equities represent ownership interests in listed companies. This introductory guide explains market pricing, volatility, and the risks involved.',
    excerpt = 'An introductory guide to public equity markets and their risks.'
WHERE slug = 'understanding-tesla-stock';

UPDATE articles
SET content = 'Autonomous driving represents the convergence of artificial intelligence, sensor technology, and software engineering. This overview explains the technologies and risks involved.',
    excerpt = 'Explore autonomous vehicle technologies and their impact on transportation.'
WHERE slug = 'ai-future-driving';

UPDATE real_estate_properties
SET title = 'Crestwaden Innovation District Luxury Lofts',
    description = 'Illustrative multi-family residential investment listing in Austin with renewable energy and battery storage amenities. Sample project content only.',
    amenities = '["Rooftop Solar & Battery Microgrid", "EV Charging Hub", "Rooftop Executive Lounge", "Biometric Access Control", "24/7 Security Patrol"]'::JSONB
WHERE id = 'e1a10001-0000-0000-0000-000000000001';

UPDATE vip_tiers
SET benefits = (
  SELECT jsonb_agg(
    CASE
      WHEN benefit = '"Annual Tesla executive retreat invite"'::JSONB
        THEN '"Annual Crestwaden executive retreat invite"'::JSONB
      ELSE benefit
    END
    ORDER BY ordinal
  )
  FROM jsonb_array_elements(benefits) WITH ORDINALITY AS item(benefit, ordinal)
)
WHERE benefits @> '["Annual Tesla executive retreat invite"]'::JSONB;

COMMIT;
