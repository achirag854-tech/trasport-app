-- 0003_rpc_functions.sql
-- Server-side transactional RPCs for offers, atomic booking confirmation, trip updates, and admin actions.

-- 1. Submit initial accept / counteroffer / accept latest offer
CREATE OR REPLACE FUNCTION public.submit_offer_revision(
  p_request_id uuid,
  p_driver_id uuid,
  p_amount_paise bigint,
  p_action text, -- 'OFFER', 'COUNTER', 'ACCEPT', 'DECLINE'
  p_note text DEFAULT ''
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_role text;
  v_req record;
  v_neg record;
  v_latest record;
  v_next_rev integer;
  v_new_offer_id uuid;
  v_new_status text;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  SELECT role INTO v_role FROM public.profiles WHERE user_id = v_uid AND status = 'active';
  IF v_role NOT IN ('customer', 'driver') THEN
    RAISE EXCEPTION 'Only customer or driver may negotiate';
  END IF;

  SELECT * INTO v_req FROM public.transport_requests WHERE id = p_request_id FOR UPDATE;
  IF NOT FOUND OR v_req.status <> 'OPEN' THEN
    RAISE EXCEPTION 'Request is no longer open';
  END IF;

  IF v_role = 'driver' THEN
    IF v_uid <> p_driver_id OR NOT public.is_verified_driver() THEN
      RAISE EXCEPTION 'Verified driver required';
    END IF;
  ELSIF v_role = 'customer' AND v_req.customer_id <> v_uid THEN
    RAISE EXCEPTION 'Not owner of request';
  END IF;

  SELECT * INTO v_neg
  FROM public.negotiations
  WHERE request_id = p_request_id AND driver_id = p_driver_id
  FOR UPDATE;

  IF NOT FOUND THEN
    IF v_role <> 'driver' OR p_action NOT IN ('OFFER', 'ACCEPT') THEN
      RAISE EXCEPTION 'Driver must initiate negotiation';
    END IF;

    INSERT INTO public.negotiations (
      request_id, driver_id, status, current_amount_paise, last_actor_role
    )
    VALUES (
      p_request_id, p_driver_id, 'PENDING', p_amount_paise, 'driver'
    )
    RETURNING * INTO v_neg;
    v_next_rev := 1;
    v_new_status := 'PENDING';
  ELSE
    IF v_neg.status IN ('DECLINED', 'EXPIRED', 'CLOSED') THEN
      RAISE EXCEPTION 'Negotiation is already closed';
    END IF;

    SELECT * INTO v_latest
    FROM public.offers
    WHERE id = v_neg.latest_offer_id;

    IF p_action = 'ACCEPT' THEN
      -- Only the other party may accept the current pending/countered offer
      IF v_neg.last_actor_role = v_role THEN
        RAISE EXCEPTION 'Stale offer: only the other party may accept';
      END IF;
      v_new_status := 'ACCEPTED';
      p_amount_paise := v_neg.current_amount_paise;
    ELSIF p_action = 'DECLINE' THEN
      v_new_status := 'DECLINED';
      p_amount_paise := v_neg.current_amount_paise;
    ELSE
      v_new_status := 'COUNTERED';
    END IF;

    IF v_latest.id IS NOT NULL AND v_latest.status IN ('PENDING', 'COUNTERED') THEN
      UPDATE public.offers SET status = 'EXPIRED' WHERE id = v_latest.id;
    END IF;

    v_next_rev := COALESCE(v_latest.revision, 0) + 1;
  END IF;

  INSERT INTO public.offers (
    negotiation_id, request_id, driver_id, sender_id, sender_role,
    amount_paise, revision, status, note
  )
  VALUES (
    v_neg.id, p_request_id, p_driver_id, v_uid, v_role,
    p_amount_paise, v_next_rev, v_new_status, COALESCE(p_note, '')
  )
  RETURNING id INTO v_new_offer_id;

  UPDATE public.negotiations
  SET
    status = v_new_status,
    current_amount_paise = p_amount_paise,
    last_actor_role = v_role,
    latest_offer_id = v_new_offer_id,
    updated_at = now()
  WHERE id = v_neg.id;

  RETURN v_new_offer_id;
END;
$$;

-- 2. Atomic single-booking confirmation (row-locked & idempotent)
CREATE OR REPLACE FUNCTION public.confirm_driver_booking(
  p_request_id uuid,
  p_negotiation_id uuid,
  p_vehicle_id uuid,
  p_idempotency_key text
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_existing_booking uuid;
  v_req record;
  v_neg record;
  v_driver record;
  v_vehicle record;
  v_booking_id uuid;
BEGIN
  IF p_idempotency_key IS NOT NULL THEN
    SELECT id INTO v_existing_booking
    FROM public.bookings
    WHERE idempotency_key = p_idempotency_key;
    IF FOUND THEN
      RETURN v_existing_booking;
    END IF;
  END IF;

  SELECT * INTO v_req FROM public.transport_requests WHERE id = p_request_id FOR UPDATE;
  IF NOT FOUND OR v_req.customer_id <> v_uid THEN
    RAISE EXCEPTION 'Unauthorized or missing request';
  END IF;

  IF v_req.status <> 'OPEN' THEN
    SELECT id INTO v_existing_booking FROM public.bookings WHERE request_id = p_request_id;
    IF FOUND THEN
      RETURN v_existing_booking;
    END IF;
    RAISE EXCEPTION 'Request is no longer open for booking';
  END IF;

  SELECT * INTO v_neg
  FROM public.negotiations
  WHERE id = p_negotiation_id AND request_id = p_request_id
  FOR UPDATE;
  IF NOT FOUND OR v_neg.status IN ('DECLINED', 'EXPIRED', 'CLOSED') THEN
    RAISE EXCEPTION 'Negotiation is not valid for booking';
  END IF;

  SELECT * INTO v_driver FROM public.drivers WHERE user_id = v_neg.driver_id;
  IF NOT FOUND OR v_driver.verification_status <> 'verified' THEN
    RAISE EXCEPTION 'Driver is not verified';
  END IF;

  SELECT * INTO v_vehicle
  FROM public.vehicles
  WHERE id = p_vehicle_id AND driver_id = v_neg.driver_id AND verification_status = 'verified';
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Verified vehicle is required';
  END IF;

  INSERT INTO public.bookings (
    request_id, negotiation_id, customer_id, driver_id, vehicle_id,
    agreed_amount_paise, idempotency_key
  )
  VALUES (
    p_request_id, p_negotiation_id, v_req.customer_id, v_neg.driver_id, p_vehicle_id,
    v_neg.current_amount_paise, p_idempotency_key
  )
  RETURNING id INTO v_booking_id;

  INSERT INTO public.trips (booking_id, status) VALUES (v_booking_id, 'BOOKED');

  UPDATE public.transport_requests
  SET status = 'BOOKED', updated_at = now()
  WHERE id = p_request_id;

  UPDATE public.negotiations
  SET status = 'ACCEPTED', updated_at = now()
  WHERE id = p_negotiation_id;

  UPDATE public.negotiations
  SET status = 'CLOSED', updated_at = now()
  WHERE request_id = p_request_id AND id <> p_negotiation_id;

  UPDATE public.offers
  SET status = 'CLOSED'
  WHERE request_id = p_request_id AND negotiation_id <> p_negotiation_id AND status IN ('PENDING', 'COUNTERED');

  INSERT INTO public.audit_logs (actor_id, actor_role, action, target_table, target_id, metadata)
  VALUES (
    v_uid, 'customer', 'CONFIRM_BOOKING', 'bookings', v_booking_id,
    jsonb_build_object('request_id', p_request_id, 'agreed_amount_paise', v_neg.current_amount_paise)
  );

  RETURN v_booking_id;
END;
$$;

-- 3. Validated trip status transitions
CREATE OR REPLACE FUNCTION public.transition_trip_status(
  p_trip_id uuid,
  p_next_status text,
  p_notes text DEFAULT NULL,
  p_proof_photo_path text DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_role text := public.current_user_role();
  v_trip record;
  v_booking record;
BEGIN
  SELECT * INTO v_trip FROM public.trips WHERE id = p_trip_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Trip not found';
  END IF;

  SELECT * INTO v_booking FROM public.bookings WHERE id = v_trip.booking_id;

  IF v_role = 'driver' AND v_booking.driver_id <> v_uid THEN
    RAISE EXCEPTION 'Only assigned driver may update trip';
  ELSIF v_role = 'customer' AND (v_booking.customer_id <> v_uid OR p_next_status <> 'CANCELLED') THEN
    RAISE EXCEPTION 'Customer may only cancel own trip before pickup';
  ELSIF v_role NOT IN ('driver', 'customer', 'admin') THEN
    RAISE EXCEPTION 'Unauthorized';
  END IF;

  IF p_next_status = 'DRIVER_ARRIVING' AND v_trip.status <> 'BOOKED' THEN
    RAISE EXCEPTION 'Invalid transition';
  ELSIF p_next_status = 'PICKED_UP' AND v_trip.status <> 'DRIVER_ARRIVING' THEN
    RAISE EXCEPTION 'Invalid transition';
  ELSIF p_next_status = 'IN_TRANSIT' AND v_trip.status <> 'PICKED_UP' THEN
    RAISE EXCEPTION 'Invalid transition';
  ELSIF p_next_status = 'DELIVERED' AND v_trip.status <> 'IN_TRANSIT' THEN
    RAISE EXCEPTION 'Invalid transition';
  ELSIF p_next_status = 'COMPLETED' AND v_trip.status <> 'DELIVERED' THEN
    RAISE EXCEPTION 'Invalid transition';
  END IF;

  UPDATE public.trips
  SET
    status = p_next_status,
    driver_arriving_at = CASE WHEN p_next_status = 'DRIVER_ARRIVING' THEN now() ELSE driver_arriving_at END,
    picked_up_at = CASE WHEN p_next_status = 'PICKED_UP' THEN now() ELSE picked_up_at END,
    in_transit_at = CASE WHEN p_next_status = 'IN_TRANSIT' THEN now() ELSE in_transit_at END,
    delivered_at = CASE WHEN p_next_status = 'DELIVERED' THEN now() ELSE delivered_at END,
    completed_at = CASE WHEN p_next_status = 'COMPLETED' THEN now() ELSE completed_at END,
    cancelled_at = CASE WHEN p_next_status = 'CANCELLED' THEN now() ELSE cancelled_at END,
    cancellation_reason = CASE WHEN p_next_status = 'CANCELLED' THEN p_notes ELSE cancellation_reason END,
    proof_photo_path = COALESCE(p_proof_photo_path, proof_photo_path),
    proof_notes = COALESCE(p_notes, proof_notes),
    updated_at = now()
  WHERE id = p_trip_id;

  UPDATE public.transport_requests
  SET status = p_next_status, updated_at = now()
  WHERE id = v_booking.request_id;

  INSERT INTO public.audit_logs (actor_id, actor_role, action, target_table, target_id, metadata)
  VALUES (v_uid, v_role, 'TRIP_STATUS_' || p_next_status, 'trips', p_trip_id, jsonb_build_object('notes', p_notes));
END;
$$;
