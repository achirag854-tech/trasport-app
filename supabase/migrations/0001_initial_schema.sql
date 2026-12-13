-- 0001_initial_schema.sql
-- Truck & Goods Transport Marketplace (PostgreSQL / Supabase)
-- All monetary values are stored as integer paise (bigint), never floating point.

CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- 1. Core user profiles & role tables
CREATE TABLE IF NOT EXISTS public.profiles (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  role text NOT NULL CHECK (role IN ('customer', 'driver', 'admin')),
  status text NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'suspended', 'deleted')),
  full_name text NOT NULL,
  phone text NOT NULL,
  city text NOT NULL DEFAULT '',
  preferred_language text NOT NULL DEFAULT 'en' CHECK (preferred_language IN ('en', 'hi', 'gu')),
  consent_accepted_at timestamptz,
  deletion_requested_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.customers (
  user_id uuid PRIMARY KEY REFERENCES public.profiles(user_id) ON DELETE CASCADE,
  company_name text NOT NULL DEFAULT '',
  gst_number text NOT NULL DEFAULT '',
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.drivers (
  user_id uuid PRIMARY KEY REFERENCES public.profiles(user_id) ON DELETE CASCADE,
  verification_status text NOT NULL DEFAULT 'pending'
    CHECK (verification_status IN ('pending', 'verified', 'rejected', 'suspended')),
  is_online boolean NOT NULL DEFAULT false,
  licence_number text NOT NULL DEFAULT '',
  licence_expiry date,
  rating_avg numeric(3,2) NOT NULL DEFAULT 5.00,
  completed_trips integer NOT NULL DEFAULT 0,
  verified_by uuid REFERENCES public.profiles(user_id),
  verified_at timestamptz,
  rejection_reason text,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.vehicles (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  driver_id uuid NOT NULL REFERENCES public.drivers(user_id) ON DELETE CASCADE,
  registration_number text NOT NULL UNIQUE,
  vehicle_type text NOT NULL,
  capacity_tonnes numeric(8,2) NOT NULL CHECK (capacity_tonnes > 0),
  rc_doc_path text,
  insurance_doc_path text,
  permit_doc_path text,
  verification_status text NOT NULL DEFAULT 'pending'
    CHECK (verification_status IN ('pending', 'verified', 'rejected')),
  verified_by uuid REFERENCES public.profiles(user_id),
  verified_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);

-- 2. Requests & goods details
CREATE TABLE IF NOT EXISTS public.transport_requests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  customer_id uuid NOT NULL REFERENCES public.customers(user_id) ON DELETE RESTRICT,
  pickup_city text NOT NULL,
  delivery_city text NOT NULL,
  pickup_address_private text NOT NULL,
  delivery_address_private text NOT NULL,
  pickup_lat double precision,
  pickup_lng double precision,
  delivery_lat double precision,
  delivery_lng double precision,
  sender_name_private text NOT NULL,
  sender_phone_private text NOT NULL,
  receiver_name_private text NOT NULL,
  receiver_phone_private text NOT NULL,
  pickup_at timestamptz NOT NULL,
  delivery_deadline timestamptz NOT NULL,
  offered_price_paise bigint NOT NULL CHECK (offered_price_paise > 0),
  status text NOT NULL DEFAULT 'OPEN'
    CHECK (status IN (
      'OPEN', 'BOOKED', 'DRIVER_ARRIVING', 'PICKED_UP',
      'IN_TRANSIT', 'DELIVERED', 'COMPLETED', 'CANCELLED'
    )),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CHECK (delivery_deadline >= pickup_at)
);

CREATE TABLE IF NOT EXISTS public.goods_details (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  request_id uuid NOT NULL UNIQUE REFERENCES public.transport_requests(id) ON DELETE CASCADE,
  goods_type text NOT NULL,
  description text NOT NULL DEFAULT '',
  weight_value numeric(10,2) NOT NULL CHECK (weight_value > 0),
  weight_unit text NOT NULL DEFAULT 'tonnes' CHECK (weight_unit IN ('kg', 'tonnes')),
  quantity integer NOT NULL DEFAULT 1 CHECK (quantity > 0),
  dimensions_text text NOT NULL DEFAULT '',
  vehicle_type_required text NOT NULL,
  loading_unloading_needed boolean NOT NULL DEFAULT false,
  handling_instructions text NOT NULL DEFAULT '',
  photo_paths text[] NOT NULL DEFAULT '{}'
);

-- 3. Negotiations & immutable offer revisions
CREATE TABLE IF NOT EXISTS public.negotiations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  request_id uuid NOT NULL REFERENCES public.transport_requests(id) ON DELETE CASCADE,
  driver_id uuid NOT NULL REFERENCES public.drivers(user_id) ON DELETE CASCADE,
  status text NOT NULL DEFAULT 'PENDING'
    CHECK (status IN ('PENDING', 'COUNTERED', 'ACCEPTED', 'DECLINED', 'EXPIRED', 'CLOSED')),
  current_amount_paise bigint NOT NULL CHECK (current_amount_paise > 0),
  last_actor_role text NOT NULL CHECK (last_actor_role IN ('customer', 'driver')),
  latest_offer_id uuid,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (request_id, driver_id)
);

CREATE TABLE IF NOT EXISTS public.offers (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  negotiation_id uuid NOT NULL REFERENCES public.negotiations(id) ON DELETE CASCADE,
  request_id uuid NOT NULL REFERENCES public.transport_requests(id) ON DELETE CASCADE,
  driver_id uuid NOT NULL REFERENCES public.drivers(user_id) ON DELETE CASCADE,
  sender_id uuid NOT NULL REFERENCES public.profiles(user_id) ON DELETE RESTRICT,
  sender_role text NOT NULL CHECK (sender_role IN ('customer', 'driver')),
  amount_paise bigint NOT NULL CHECK (amount_paise > 0),
  revision integer NOT NULL CHECK (revision > 0),
  status text NOT NULL DEFAULT 'PENDING'
    CHECK (status IN ('PENDING', 'COUNTERED', 'ACCEPTED', 'DECLINED', 'EXPIRED', 'CLOSED')),
  note text NOT NULL DEFAULT '',
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (negotiation_id, revision)
);

-- 4. Atomic single booking & trip tracking
CREATE TABLE IF NOT EXISTS public.bookings (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  request_id uuid NOT NULL UNIQUE REFERENCES public.transport_requests(id) ON DELETE RESTRICT,
  negotiation_id uuid NOT NULL REFERENCES public.negotiations(id) ON DELETE RESTRICT,
  customer_id uuid NOT NULL REFERENCES public.customers(user_id) ON DELETE RESTRICT,
  driver_id uuid NOT NULL REFERENCES public.drivers(user_id) ON DELETE RESTRICT,
  vehicle_id uuid NOT NULL REFERENCES public.vehicles(id) ON DELETE RESTRICT,
  agreed_amount_paise bigint NOT NULL CHECK (agreed_amount_paise > 0),
  idempotency_key text UNIQUE,
  confirmed_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.trips (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id uuid NOT NULL UNIQUE REFERENCES public.bookings(id) ON DELETE RESTRICT,
  status text NOT NULL DEFAULT 'BOOKED'
    CHECK (status IN (
      'BOOKED', 'DRIVER_ARRIVING', 'PICKED_UP',
      'IN_TRANSIT', 'DELIVERED', 'COMPLETED', 'CANCELLED'
    )),
  driver_arriving_at timestamptz,
  picked_up_at timestamptz,
  in_transit_at timestamptz,
  delivered_at timestamptz,
  completed_at timestamptz,
  cancelled_at timestamptz,
  cancellation_reason text,
  proof_photo_path text,
  proof_otp_verified boolean NOT NULL DEFAULT false,
  proof_notes text,
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.tracking_locations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  trip_id uuid NOT NULL REFERENCES public.trips(id) ON DELETE CASCADE,
  driver_id uuid NOT NULL REFERENCES public.drivers(user_id) ON DELETE CASCADE,
  lat double precision NOT NULL,
  lng double precision NOT NULL,
  accuracy_m double precision,
  recorded_at timestamptz NOT NULL DEFAULT now()
);

-- 5. Messaging & notifications
CREATE TABLE IF NOT EXISTS public.messages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  request_id uuid REFERENCES public.transport_requests(id) ON DELETE CASCADE,
  negotiation_id uuid REFERENCES public.negotiations(id) ON DELETE CASCADE,
  booking_id uuid REFERENCES public.bookings(id) ON DELETE CASCADE,
  sender_id uuid NOT NULL REFERENCES public.profiles(user_id) ON DELETE RESTRICT,
  body text NOT NULL CHECK (char_length(trim(body)) > 0),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.notifications (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES public.profiles(user_id) ON DELETE CASCADE,
  title text NOT NULL,
  body text NOT NULL,
  route_hint text NOT NULL DEFAULT '',
  is_read boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now()
);

-- 6. Payments, commissions, documents & invoices
CREATE TABLE IF NOT EXISTS public.payments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id uuid NOT NULL REFERENCES public.bookings(id) ON DELETE RESTRICT,
  customer_id uuid NOT NULL REFERENCES public.customers(user_id) ON DELETE RESTRICT,
  driver_id uuid NOT NULL REFERENCES public.drivers(user_id) ON DELETE RESTRICT,
  agreed_fare_paise bigint NOT NULL CHECK (agreed_fare_paise > 0),
  paid_amount_paise bigint NOT NULL CHECK (paid_amount_paise >= 0),
  refund_amount_paise bigint NOT NULL DEFAULT 0 CHECK (refund_amount_paise >= 0),
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'paid', 'refunded', 'failed')),
  provider text NOT NULL DEFAULT 'razorpay_pending_approval',
  transaction_reference text UNIQUE,
  paid_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.commissions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  payment_id uuid NOT NULL UNIQUE REFERENCES public.payments(id) ON DELETE RESTRICT,
  booking_id uuid NOT NULL UNIQUE REFERENCES public.bookings(id) ON DELETE RESTRICT,
  rate_bps integer NOT NULL DEFAULT 500 CHECK (rate_bps >= 0 AND rate_bps <= 5000),
  platform_fee_paise bigint NOT NULL CHECK (platform_fee_paise >= 0),
  driver_payout_paise bigint NOT NULL CHECK (driver_payout_paise >= 0),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.documents (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES public.profiles(user_id) ON DELETE CASCADE,
  booking_id uuid REFERENCES public.bookings(id) ON DELETE CASCADE,
  doc_type text NOT NULL CHECK (
    doc_type IN ('identity', 'licence', 'rc', 'insurance', 'permit', 'goods_photo', 'delivery_proof', 'lr_bilty')
  ),
  storage_bucket text NOT NULL,
  storage_path text NOT NULL,
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected')),
  reviewed_by uuid REFERENCES public.profiles(user_id),
  reviewed_at timestamptz,
  rejection_reason text,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.invoices (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id uuid NOT NULL UNIQUE REFERENCES public.bookings(id) ON DELETE RESTRICT,
  payment_id uuid NOT NULL REFERENCES public.payments(id) ON DELETE RESTRICT,
  invoice_number text NOT NULL UNIQUE,
  lr_number text NOT NULL UNIQUE,
  total_paise bigint NOT NULL CHECK (total_paise > 0),
  issued_at timestamptz NOT NULL DEFAULT now()
);

-- 7. Reviews, complaints & immutable audit logs
CREATE TABLE IF NOT EXISTS public.reviews (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id uuid NOT NULL UNIQUE REFERENCES public.bookings(id) ON DELETE RESTRICT,
  author_id uuid NOT NULL REFERENCES public.profiles(user_id) ON DELETE RESTRICT,
  target_user_id uuid NOT NULL REFERENCES public.profiles(user_id) ON DELETE RESTRICT,
  rating integer NOT NULL CHECK (rating BETWEEN 1 AND 5),
  comment text NOT NULL DEFAULT '',
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.complaints (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id uuid REFERENCES public.bookings(id) ON DELETE SET NULL,
  reporter_id uuid NOT NULL REFERENCES public.profiles(user_id) ON DELETE RESTRICT,
  category text NOT NULL,
  description text NOT NULL,
  status text NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'investigating', 'resolved', 'dismissed')),
  resolution_notes text,
  resolved_by uuid REFERENCES public.profiles(user_id),
  resolved_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.audit_logs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  actor_id uuid REFERENCES public.profiles(user_id),
  actor_role text NOT NULL,
  action text NOT NULL,
  target_table text NOT NULL,
  target_id uuid,
  metadata jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now()
);

-- Performance indexes
CREATE INDEX IF NOT EXISTS idx_requests_status_pickup_at ON public.transport_requests(status, pickup_at);
CREATE INDEX IF NOT EXISTS idx_requests_cities ON public.transport_requests(pickup_city, delivery_city);
CREATE INDEX IF NOT EXISTS idx_requests_customer_id ON public.transport_requests(customer_id);
CREATE INDEX IF NOT EXISTS idx_vehicles_driver_id ON public.vehicles(driver_id);
CREATE INDEX IF NOT EXISTS idx_negotiations_request_id ON public.negotiations(request_id);
CREATE INDEX IF NOT EXISTS idx_negotiations_driver_id ON public.negotiations(driver_id);
CREATE INDEX IF NOT EXISTS idx_offers_negotiation_id ON public.offers(negotiation_id, revision DESC);
CREATE INDEX IF NOT EXISTS idx_bookings_driver_id ON public.bookings(driver_id);
CREATE INDEX IF NOT EXISTS idx_bookings_customer_id ON public.bookings(customer_id);
CREATE INDEX IF NOT EXISTS idx_tracking_trip_time ON public.tracking_locations(trip_id, recorded_at DESC);
CREATE INDEX IF NOT EXISTS idx_notifications_user_read ON public.notifications(user_id, is_read, created_at DESC);
