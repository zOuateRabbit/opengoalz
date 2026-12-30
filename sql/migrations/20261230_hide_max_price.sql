-- The max price of a bid moves to its own table: only the manager of the
-- bidding club can read it. Before, everyone could see how high a club goes.
--
-- Run it with psql from this folder. Safe to run several times.

BEGIN;

CREATE TABLE IF NOT EXISTS public.transfers_bids_max_prices (
    id_bid bigint PRIMARY KEY REFERENCES public.transfers_bids(id) ON UPDATE CASCADE ON DELETE CASCADE,
    max_price bigint NOT NULL
);
COMMENT ON TABLE public.transfers_bids_max_prices IS 'Secret max price of the bids: the club outbids the others by itself up to it';

DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'transfers_bids' AND column_name = 'max_price') THEN
        INSERT INTO public.transfers_bids_max_prices (id_bid, max_price)
        SELECT id, max_price FROM public.transfers_bids WHERE max_price IS NOT NULL;
        ALTER TABLE public.transfers_bids DROP COLUMN max_price;
    END IF;
END $$;

ALTER TABLE public.transfers_bids_max_prices ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.transfers_bids_max_prices FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.transfers_bids_max_prices TO authenticated;

DROP POLICY IF EXISTS "Managers read their own max prices" ON public.transfers_bids_max_prices;
CREATE POLICY "Managers read their own max prices" ON public.transfers_bids_max_prices
    FOR SELECT TO authenticated
    USING (EXISTS (
        SELECT 1 FROM public.transfers_bids
        JOIN public.clubs ON clubs.id = transfers_bids.id_club
        WHERE transfers_bids.id = id_bid AND clubs.username = (SELECT public.my_username())));

\ir ../functions/transfers/transfers_handle_new_bid.sql

NOTIFY pgrst, 'reload schema';

COMMIT;
