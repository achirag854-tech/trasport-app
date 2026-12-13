-- 0002_rls_and_storage.sql
-- Row Level Security policies, privilege-escalation guards & private storage buckets.

-- Helper functions
CREATE OR REPLACE FUNCTION public.current_user_role()
RETURNS text
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT role FROM public.profiles WHERE user_id = auth.uid() AND status = 'active';
$$;

CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE user_id = auth.uid() AND role = 'admin' AND status = 'active'
  );
$$;

CREATE OR REPLACE FUNCTION public.is_verified_driver()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.profiles p
    JOIN public.drivers d ON d.user_id = p.user_id
    WHERE p.user_id = auth.uid()
      AND p.role = 'driver'
      AND p.status = 'active'
      AND d.verification_status = 'verified'
  );
$$;

-- Guard against client-side privilege escalation on profiles & drivers
CREATE OR REPLACE FUNCTION public.guard_profile_privilege_fields()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NOT public.is_admin() THEN
    IF NEW.role <> OLD.role OR NEW.status <> OLD.status THEN
      RAISE EXCEPTION 'Unauthorized role or status change';
    END IF;
  END IF;
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_guard_profile_privilege_fields ON public.profiles;
CREATE TRIGGER trg_guard_profile_privilege_fields
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.guard_profile_privilege_fields();

CREATE OR REPLACE FUNCTION public.guard_driver_verification_fields()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NOT public.is_admin() THEN
    IF NEW.verification_status <> OLD.verification_status
       OR NEW.verified_by IS DISTINCT FROM OLD.verified_by
       OR NEW.verified_at IS DISTINCT FROM OLD.verified_at THEN
      RAISE EXCEPTION 'Only admin may change driver verification status';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_guard_driver_verification_fields ON public.drivers;
CREATE TRIGGER trg_guard_driver_verification_fields
  BEFORE UPDATE ON public.drivers
  FOR EACH ROW EXECUTE FUNCTION public.guard_driver_verification_fields();

-- Enable RLS on all exposed tables
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.customers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.drivers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.vehicles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.transport_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.goods_details ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.negotiations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.offers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.bookings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.trips ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tracking_locations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.messages ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.commissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.documents ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.invoices ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.reviews ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.complaints ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.audit_logs ENABLE ROW LEVEL SECURITY;

-- Profiles: users can view/update own profile; cannot insert admin role publicly
CREATE POLICY profiles_select ON public.profiles
  FOR SELECT USING (user_id = auth.uid() OR public.is_admin());

CREATE POLICY profiles_insert_self ON public.profiles
  FOR INSERT WITH CHECK (
    user_id = auth.uid() AND role IN ('customer', 'driver') AND status = 'active'
  );

CREATE POLICY profiles_update_self ON public.profiles
  FOR UPDATE USING (user_id = auth.uid() OR public.is_admin());

-- Customers & Drivers
CREATE POLICY customers_access ON public.customers
  FOR ALL USING (user_id = auth.uid() OR public.is_admin())
  WITH CHECK (user_id = auth.uid() OR public.is_admin());

CREATE POLICY drivers_select ON public.drivers
  FOR SELECT USING (
    user_id = auth.uid()
    OR public.is_admin()
    OR EXISTS (
      SELECT 1 FROM public.negotiations n
      JOIN public.transport_requests r ON r.id = n.request_id
      WHERE n.driver_id = drivers.user_id AND r.customer_id = auth.uid()
    )
  );

CREATE POLICY drivers_insert_self ON public.drivers
  FOR INSERT WITH CHECK (user_id = auth.uid() AND verification_status = 'pending');

CREATE POLICY drivers_update_self_or_admin ON public.drivers
  FOR UPDATE USING (user_id = auth.uid() OR public.is_admin());

-- Vehicles
CREATE POLICY vehicles_select ON public.vehicles
  FOR SELECT USING (
    driver_id = auth.uid()
    OR public.is_admin()
    OR EXISTS (
      SELECT 1 FROM public.bookings b
      WHERE b.vehicle_id = vehicles.id AND b.customer_id = auth.uid()
    )
  );

CREATE POLICY vehicles_write_driver ON public.vehicles
  FOR INSERT WITH CHECK (driver_id = auth.uid() AND verification_status = 'pending');

CREATE POLICY vehicles_update_driver_or_admin ON public.vehicles
  FOR UPDATE USING (driver_id = auth.uid() OR public.is_admin());

-- Transport Requests: customers read/write own; assigned driver reads booked; verified drivers use sanitized view/RPC
CREATE POLICY requests_customer_own ON public.transport_requests
  FOR ALL USING (customer_id = auth.uid() OR public.is_admin())
  WITH CHECK (customer_id = auth.uid() OR public.is_admin());

CREATE POLICY requests_assigned_driver_read ON public.transport_requests
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM public.bookings b
      WHERE b.request_id = transport_requests.id AND b.driver_id = auth.uid()
    )
  );

-- Sanitized public load feed for verified drivers (hides private addresses & contact phones)
CREATE OR REPLACE VIEW public.open_loads_sanitized AS
SELECT
  r.id,
  r.pickup_city,
  r.delivery_city,
  r.pickup_at,
  r.delivery_deadline,
  r.offered_price_paise,
  r.status,
  r.created_at,
  g.goods_type,
  g.description,
  g.weight_value,
  g.weight_unit,
  g.quantity,
  g.dimensions_text,
  g.vehicle_type_required,
  g.loading_unloading_needed,
  g.handling_instructions
FROM public.transport_requests r
JOIN public.goods_details g ON g.request_id = r.id
WHERE r.status = 'OPEN';

GRANT SELECT ON public.open_loads_sanitized TO authenticated;

CREATE POLICY goods_access ON public.goods_details
  FOR ALL USING (
    public.is_admin()
    OR EXISTS (
      SELECT 1 FROM public.transport_requests r
      WHERE r.id = goods_details.request_id
        AND (
          r.customer_id = auth.uid()
          OR (r.status = 'OPEN' AND public.is_verified_driver())
          OR EXISTS (
            SELECT 1 FROM public.bookings b
            WHERE b.request_id = r.id AND b.driver_id = auth.uid()
          )
        )
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.transport_requests r
      WHERE r.id = goods_details.request_id AND r.customer_id = auth.uid()
    )
  );

-- Negotiations & Offers: strictly scoped to request owner, participating driver, or admin
CREATE POLICY negotiations_select ON public.negotiations
  FOR SELECT USING (
    driver_id = auth.uid()
    OR public.is_admin()
    OR EXISTS (
      SELECT 1 FROM public.transport_requests r
      WHERE r.id = negotiations.request_id AND r.customer_id = auth.uid()
    )
  );

CREATE POLICY offers_select ON public.offers
  FOR SELECT USING (
    driver_id = auth.uid()
    OR public.is_admin()
    OR EXISTS (
      SELECT 1 FROM public.transport_requests r
      WHERE r.id = offers.request_id AND r.customer_id = auth.uid()
    )
  );

-- Bookings & Trips
CREATE POLICY bookings_select ON public.bookings
  FOR SELECT USING (
    customer_id = auth.uid() OR driver_id = auth.uid() OR public.is_admin()
  );

CREATE POLICY trips_select ON public.trips
  FOR SELECT USING (
    public.is_admin()
    OR EXISTS (
      SELECT 1 FROM public.bookings b
      WHERE b.id = trips.booking_id
        AND (b.customer_id = auth.uid() OR b.driver_id = auth.uid())
    )
  );

CREATE POLICY tracking_select ON public.tracking_locations
  FOR SELECT USING (
    driver_id = auth.uid()
    OR public.is_admin()
    OR EXISTS (
      SELECT 1 FROM public.trips t
      JOIN public.bookings b ON b.id = t.booking_id
      WHERE t.id = tracking_locations.trip_id AND b.customer_id = auth.uid()
    )
  );

CREATE POLICY tracking_insert_assigned_active ON public.tracking_locations
  FOR INSERT WITH CHECK (
    driver_id = auth.uid()
    AND EXISTS (
      SELECT 1 FROM public.trips t
      JOIN public.bookings b ON b.id = t.booking_id
      WHERE t.id = tracking_locations.trip_id
        AND b.driver_id = auth.uid()
        AND t.status IN ('DRIVER_ARRIVING', 'PICKED_UP', 'IN_TRANSIT')
    )
  );

-- Messages & Notifications
CREATE POLICY messages_access ON public.messages
  FOR ALL USING (
    public.is_admin()
    OR sender_id = auth.uid()
    OR EXISTS (
      SELECT 1 FROM public.negotiations n
      JOIN public.transport_requests r ON r.id = n.request_id
      WHERE n.id = messages.negotiation_id
        AND (n.driver_id = auth.uid() OR r.customer_id = auth.uid())
    )
    OR EXISTS (
      SELECT 1 FROM public.bookings b
      WHERE b.id = messages.booking_id
        AND (b.driver_id = auth.uid() OR b.customer_id = auth.uid())
    )
  )
  WITH CHECK (sender_id = auth.uid());

CREATE POLICY notifications_own ON public.notifications
  FOR ALL USING (user_id = auth.uid() OR public.is_admin())
  WITH CHECK (user_id = auth.uid() OR public.is_admin());

-- Payments, Commissions, Documents, Invoices, Reviews, Complaints, Audit Logs
CREATE POLICY payments_select ON public.payments
  FOR SELECT USING (customer_id = auth.uid() OR driver_id = auth.uid() OR public.is_admin());

CREATE POLICY commissions_select ON public.commissions
  FOR SELECT USING (
    public.is_admin()
    OR EXISTS (
      SELECT 1 FROM public.bookings b
      WHERE b.id = commissions.booking_id
        AND (b.customer_id = auth.uid() OR b.driver_id = auth.uid())
    )
  );

CREATE POLICY documents_access ON public.documents
  FOR ALL USING (owner_id = auth.uid() OR public.is_admin())
  WITH CHECK (owner_id = auth.uid() OR public.is_admin());

CREATE POLICY invoices_select ON public.invoices
  FOR SELECT USING (
    public.is_admin()
    OR EXISTS (
      SELECT 1 FROM public.bookings b
      WHERE b.id = invoices.booking_id
        AND (b.customer_id = auth.uid() OR b.driver_id = auth.uid())
    )
  );

CREATE POLICY reviews_access ON public.reviews
  FOR ALL USING (
    author_id = auth.uid() OR target_user_id = auth.uid() OR public.is_admin()
  )
  WITH CHECK (author_id = auth.uid());

CREATE POLICY complaints_access ON public.complaints
  FOR ALL USING (reporter_id = auth.uid() OR public.is_admin())
  WITH CHECK (reporter_id = auth.uid());

CREATE POLICY audit_logs_admin_only ON public.audit_logs
  FOR SELECT USING (public.is_admin());

-- Private storage buckets (identity documents, goods photos, delivery proof)
INSERT INTO storage.buckets (id, name, public)
VALUES
  ('identity-docs', 'identity-docs', false),
  ('goods-photos', 'goods-photos', false),
  ('delivery-proofs', 'delivery-proofs', false)
ON CONFLICT (id) DO NOTHING;

CREATE POLICY storage_owner_or_admin_read ON storage.objects
  FOR SELECT USING (
    bucket_id IN ('identity-docs', 'goods-photos', 'delivery-proofs')
    AND (auth.uid()::text = (storage.foldername(name))[1] OR public.is_admin())
  );

CREATE POLICY storage_owner_upload ON storage.objects
  FOR INSERT WITH CHECK (
    bucket_id IN ('identity-docs', 'goods-photos', 'delivery-proofs')
    AND auth.uid()::text = (storage.foldername(name))[1]
  );
